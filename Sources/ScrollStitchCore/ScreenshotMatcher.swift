import Foundation

/// A grayscale copy of a screenshot: full height, reduced width. Used only for matching.
public struct GrayImage: Sendable {
    public let width: Int
    public let height: Int
    public let pixels: [UInt8]

    public init(width: Int, height: Int, pixels: [UInt8]) {
        precondition(pixels.count == width * height)
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    /// Box-averages blocks of `fx` x `fy` pixels.
    func downsampled(fx: Int, fy: Int) -> GrayImage {
        let w = width / fx, h = height / fy
        var out = [UInt8](repeating: 0, count: w * h)
        let area = fx * fy
        pixels.withUnsafeBufferPointer { src in
            for y in 0..<h {
                for x in 0..<w {
                    var sum = 0
                    for dy in 0..<fy {
                        let row = (y * fy + dy) * width + x * fx
                        for dx in 0..<fx { sum += Int(src[row + dx]) }
                    }
                    out[y * w + x] = UInt8(sum / area)
                }
            }
        }
        return GrayImage(width: w, height: h, pixels: out)
    }
}

/// How the next screenshot lines up with the previous one.
public struct ScreenshotPairMatch: Equatable, Sendable {
    /// How far the page scrolled between the two screenshots, in pixels.
    /// Row `y` of the next screenshot shows the same content as row `y + offset` of the previous one.
    public let offset: Int
    /// First row of the next screenshot to use. Rows above it (status bar, browser bars) are dropped.
    public let seamRow: Int
    /// Rows at the bottom of the previous screenshot that did not match (its toolbar).
    public let previousFooter: Int
    /// Mean difference of the matched rows (0 = identical).
    public let score: Double
    /// The two screenshots show the same thing; the second adds nothing.
    public var isDuplicate: Bool { offset == 0 }
}

/// Finds how overlapping screenshots of a scrolled page line up, ignoring parts of the screen that
/// stay put (status bar, browser toolbars, sticky headers).
public struct ScreenshotMatcher: Sendable {
    /// A row matches when its mean difference is at most this.
    public var rowMatchThreshold: Double = 10
    /// Fewest content rows (full resolution) the overlap must have.
    public var minimumMatchedRows: Int = 32

    public init() {}

    /// Rows at the top and bottom that are the same in most consecutive screenshots.
    public func fixedBands(_ images: [GrayImage]) -> (header: Int, footer: Int) {
        guard images.count >= 2,
              let first = images.first,
              images.allSatisfy({ $0.width == first.width && $0.height == first.height }) else {
            return (0, 0)
        }
        let w = first.width, h = first.height
        let pairs = images.count - 1
        let needed = pairs / 2 + 1
        var fixedCount = [Int](repeating: 0, count: h)
        for i in 0..<pairs {
            images[i].pixels.withUnsafeBufferPointer { a in
                images[i + 1].pixels.withUnsafeBufferPointer { b in
                    for y in 0..<h {
                        var differing = 0
                        let row = y * w
                        for x in 0..<w where abs(Int(a[row + x]) - Int(b[row + x])) > 24 {
                            differing += 1
                        }
                        if differing * 100 <= w * 12 { fixedCount[y] += 1 }
                    }
                }
            }
        }
        let fixed = fixedCount.map { $0 >= needed }
        let cap = h * 3 / 10
        func run(_ rows: [Int]) -> Int {
            var length = 0, gap = 0
            for (n, y) in rows.enumerated() {
                if fixed[y] {
                    length = n + 1
                    gap = 0
                } else {
                    gap += 1
                    if gap > 3 { break }
                }
                if n + 1 >= cap { break }
            }
            return length
        }
        return (run(Array(0..<h)), run(Array((0..<h).reversed())))
    }

    /// Matches `next` against `previous`. Returns nil when they don't overlap.
    public func match(_ previous: GrayImage, _ next: GrayImage, header: Int, footer: Int) -> ScreenshotPairMatch? {
        guard previous.width == next.width else { return nil }

        // Coarse search on a 4x-shorter, 2x-narrower copy.
        let fy = 4, fx = 2
        let a4 = previous.downsampled(fx: fx, fy: fy)
        let b4 = next.downsampled(fx: fx, fy: fy)
        let minRowsCoarse = max(4, minimumMatchedRows / fy)
        let informative4 = informativeRows(b4)
        var best: (d: Int, score: Double)?
        for d in 0..<a4.height {
            guard let s = offsetScore(a4, b4, d: d, header: header / fy, footer: footer / fy,
                                      informative: informative4, minRows: minRowsCoarse) else { continue }
            if best == nil || s < best!.score { best = (d, s) }
        }
        guard let coarse = best else { return nil }

        // Refine at full resolution: fewest mismatching rows wins, then lowest mean difference.
        let informative = informativeRows(next)
        var fine: (d: Int, misses: Int, score: Double)?
        let window = 3 * fy
        for d in max(0, coarse.d * fy - window)...min(previous.height - 1, coarse.d * fy + window) {
            guard let (misses, s) = exactScore(previous, next, d: d, header: header, footer: footer,
                                               informative: informative) else { continue }
            if fine == nil || misses < fine!.misses || (misses == fine!.misses && s < fine!.score) {
                fine = (d, misses, s)
            }
        }
        guard let found = fine else { return nil }

        // Seam: the longest run of matching rows in the overlap.
        let d = found.d
        let overlap = min(next.height, previous.height - d)
        var runStart = 0, runLength = 0
        var currentStart = 0, currentLength = 0
        for y in 0..<overlap {
            if rowDifference(previous, d + y, next, y) <= rowMatchThreshold {
                if currentLength == 0 { currentStart = y }
                currentLength = y - currentStart + 1
            } else {
                currentLength = 0
            }
            if currentLength > runLength { runStart = currentStart; runLength = currentLength }
        }
        // Accept only if the run holds enough detailed rows: plain rows match anything.
        guard runLength >= min(minimumMatchedRows, overlap),
              informative[runStart..<(runStart + runLength)].filter({ $0 }).count >= minimumMatchedRows / 2
        else { return nil }
        // The middle of the run is farthest from the bars above and below it.
        let seamRow = runStart + runLength / 2
        let previousFooter = max(0, overlap - (runStart + runLength))
        return ScreenshotPairMatch(offset: d, seamRow: seamRow, previousFooter: previousFooter, score: found.score)
    }

    // MARK: - Scoring

    /// Mean difference of the best-matching 80% of informative rows, or nil when there are too few.
    private func offsetScore(_ a: GrayImage, _ b: GrayImage, d: Int, header: Int, footer: Int,
                             informative: [Bool], minRows: Int) -> Double? {
        let start = header
        let end = min(b.height, a.height - d - footer)
        guard end - start >= minRows else { return nil }
        var diffs: [Double] = []
        diffs.reserveCapacity(end - start)
        for y in start..<end where informative[y] {
            diffs.append(rowDifference(a, d + y, b, y))
        }
        guard diffs.count >= minRows else { return nil }
        diffs.sort()
        let keep = max(minRows, diffs.count * 8 / 10)
        var sum = 0.0
        for i in 0..<keep { sum += diffs[i] }
        return sum / Double(keep)
    }

    /// Informative rows in the overlap that don't match, and the mean difference of all of them.
    private func exactScore(_ a: GrayImage, _ b: GrayImage, d: Int, header: Int, footer: Int,
                            informative: [Bool]) -> (Int, Double)? {
        let end = min(b.height, a.height - d - footer)
        guard end - header >= minimumMatchedRows else { return nil }
        var misses = 0, count = 0, sum = 0.0
        for y in header..<end where informative[y] {
            let diff = rowDifference(a, d + y, b, y)
            if diff > rowMatchThreshold { misses += 1 }
            sum += diff
            count += 1
        }
        guard count >= minimumMatchedRows else { return nil }
        return (misses, sum / Double(count))
    }

    /// Rows with visible detail. Plain rows match anything, so they don't count.
    private func informativeRows(_ image: GrayImage) -> [Bool] {
        let w = image.width
        return image.pixels.withUnsafeBufferPointer { p in
            (0..<image.height).map { y in
                var lo = 255, hi = 0, edges = 0
                let row = y * w
                for x in 0..<w {
                    let v = Int(p[row + x])
                    lo = min(lo, v); hi = max(hi, v)
                    if x > 0, abs(v - Int(p[row + x - 1])) > 16 { edges += 1 }
                }
                return hi - lo > 24 && edges >= 2
            }
        }
    }

    private func rowDifference(_ a: GrayImage, _ ya: Int, _ b: GrayImage, _ yb: Int) -> Double {
        let w = a.width
        return a.pixels.withUnsafeBufferPointer { pa in
            b.pixels.withUnsafeBufferPointer { pb in
                var sum = 0
                let ra = ya * w, rb = yb * w
                for x in 0..<w { sum += abs(Int(pa[ra + x]) - Int(pb[rb + x])) }
                return Double(sum) / Double(w)
            }
        }
    }
}

# Manual Testing Checklist

## Recording Flow

- Record a long webpage with iOS Screen Recording.
- Import the recording from the Record tab.
- Generate a long screenshot.
- Open Review.
- Adjust top and bottom crop.
- Nudge one seam.
- Save PNG to Photos.
- Share PDF through the system share sheet.
- Repeat with a recording longer than 30 seconds and confirm the final visible row from the recording appears in the stitched result.

## Simulator

- App launches full-screen on iPhone 17 Pro Max simulator.
- Record tab appears by default in Simplified Chinese with recording guidance and a Choose Recording button.
- Settings can switch the interface to English and back to Chinese.
- Generate Long Screenshot is disabled before a recording is selected.
- Manual tab opens the screenshot stitching fallback.
- Settings tab shows stitching and recording frame controls.

## Device

- App installs on iPhone 17 Pro Max with a personal Apple Developer team.
- A scrolling screen recording can be selected from Photos and processed.
- A longer recording remains responsive while processing and includes the end of the recording in the output.
- Review opens after generation and shows the long-image preview.
- Photo permission prompt appears when saving.
- Two or more overlapping screenshots stitch into one long image.
- Share sheet exports a PNG.
- Share sheet exports a PDF.

## Demo Media

Run:

```bash
python3 Scripts/make_demo_media.py
```

Then AirDrop or otherwise copy the generated PNG files to the device Photos library and import them in order.

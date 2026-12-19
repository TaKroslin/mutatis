# Screenshots

These images were captured on 2026-12-19 from the actual running **MUTATIS 1.3.0** build (`out/Mutatis.app`, later installed as `/Applications/Mutatis.app`) on macOS 27, dark appearance, Apple Silicon display at 2×.

| File | What it shows | How it was produced |
|---|---|---|
| `main-window.png` | The native main window in its empty state, with drag-and-drop guidance and the main toolbar. | Window capture (`screencapture -l <window-id>`). |
| `conversion-result.png` | Two synthetic sample files (`sample-photo.png` → PDF and `sample-notes.md` → PDF) completed in the queue, with output names and the bottom status / target bar. | Real ImageIO + CoreText PDF conversions run by the app through its self-test autorun hook; window capture of the resulting 760×560 window. |
| `radial-categories.png` | First level of the shake ring: five categories (图片 / 文档 / 编辑 / 复制 / 暂存架) around the PNG hub, each a separate Liquid Glass bead. | Real app with its demo hook open at a fixed screen position over a plain matte-green test backdrop; cursor moved to a category by the app's own debug pointer sequence. Screen region captured and cropped around the 500×520 pt panel. |
| `radial-formats.png` | Second level for "图片": the category ring has contracted; eleven target beads (PSD, JPEG, TIFF, HEIC, BMP, GIF, AVIF, JPEG 2000, WebP, JPEG XL, ICO) are shown, JPEG hovered. | Same session setup, demo pointer sequence `270,95;286,180` (`图片` then `JPEG`). |
| `shelf.png` | The Shelf "inbox tray" holding `sample-photo.png`, `sample-notes.md`, `sample-clip.mp4`. | Real app with `MUTATIS_SHELF_DEMO` containing the three synthetic files, positioned over the same test backdrop; screen region captured and cropped around the 340×365 pt panel. |

Notes:

- All filenames and documents visible are synthetic and created for these captures. No personal documents, usernames, hostnames, Desktop content or unrelated windows appear.
- The matte green backdrop behind the ring and Shelf is a plain gradient window placed behind the floating MUTATIS panels so that the glass has a controlled background; the MUTATIS UI itself is unaltered and rendered live. It is not a mockup.
- These are documentation captures, not a claim about the user's default desktop wallpaper.

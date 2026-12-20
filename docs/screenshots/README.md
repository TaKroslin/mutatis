# Screenshots & Screen Recordings

These images and the animated GIF were captured on 2026-12-19 / 2026-12-20 from the actual running **MUTATIS 1.3.0** build (`out/Mutatis.app`, installed as `/Applications/Mutatis.app`) on macOS 27, **dark appearance**, Apple Silicon display at 2×.

| File | What it shows | How it was produced |
|---|---|---|
| `main-window.png` | The native main window in its empty state, with drag-and-drop guidance and the main toolbar. | Window capture (`screencapture -l <window-id>`). |
| `conversion-result.png` | Two synthetic sample files (`sample-photo.png` → PDF and `sample-notes.md` → PDF) completed in the queue, with output names and the bottom status / target bar. | Real ImageIO + CoreText PDF conversions run by the app through its self-test autorun hook; window capture of the resulting 760×560 window. |
| `radial-demo.gif` | The live shake-ring transition: category ring (图片 / 文档 / 编辑 / 复制 / 暂存架) → 图片 contracts into the Hub → eleven target beads spring out → JPEG hovered → returning to the Hub bounces the category ring back. Loops (seamlessly; first and last frames differ by < 0.5% RMSE). | **Screen recording** of the real app (`screencapture -v`, 1120×1160 px source at 60 fps) with `MUTATIS_APPEARANCE=dark` and its built-in demo pointer sequence driving the actual hover state machine. A tiny helper mirrors the same polar pointer path with the visible system cursor so the gesture reads naturally; a plain matte-green test backdrop window sits behind the floating ring. Source trimmed to 2.75–6.95 s and encoded with ffmpeg at 30 fps, 800×829 px, 256-colour palette, infinite loop (~3.4 MB). |
| `shelf.png` | The Shelf "inbox tray" holding `sample-photo.png`, `sample-notes.md`, `sample-clip.mp4`. | Real app with `MUTATIS_SHELF_DEMO` containing the three synthetic files, positioned over the same test backdrop; screen region captured and cropped around the 340×365 pt panel. |

Notes:

- All filenames and documents visible are synthetic and created for these captures. No personal documents, usernames, hostnames, Desktop content or unrelated windows appear.
- The matte green backdrop behind the ring and Shelf is a plain gradient window placed behind the floating MUTATIS panels so that the glass has a controlled background; the MUTATIS UI itself is unaltered and rendered live. It is not a mockup.
- `radial-demo.gif` is a real screen recording of the running app (no frame-by-frame mockup or AI-generated imagery); the pointer is driven by MUTATIS's own demo hook plus a cursor mirror, not by hand. The two earlier static ring stills (`radial-categories.png`, `radial-formats.png`) were replaced by this GIF in the README.
- These are documentation captures, not a claim about the user's default desktop wallpaper.

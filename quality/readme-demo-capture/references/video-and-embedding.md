# Video recording and embedding

## Recording

- Playwright `record_video_dir` with `record_video_size` equal to the viewport (1280x720)
  writes a `.webm`; the video is finished when the context closes.
- Inject once with `add_init_script`: a cursor dot following `mousemove`, a bottom
  caption bar (short sentences, at most about 90 characters, two lines), and a full-screen
  title/end card. Move the mouse in 25+ steps before each click so motion is visible.
- Pause long enough to read each caption (about 3-5 seconds); a 100-second video is plenty.
- Open collapsed `<details>` sections on camera where the explanation is the point.
- Hide toasts with CSS in the recording and wait for them with `state="attached"`.

## Encoding

```sh
ffmpeg -y -i page.webm -r 30 -c:v libx264 -preset veryfast -crf 20 \
  -pix_fmt yuv420p -movflags +faststart demo.mp4
ffmpeg -y -ss 40 -i demo.mp4 -frames:v 1 -q:v 3 check_40.jpg     # check frames
```

One encode only; do not re-encode to add captions (they are drawn in the page).

## Embedding on GitHub

| Method | Result |
| --- | --- |
| Relative link to `docs/demo/x.mp4` | Opens a file page or downloads; not reliable as a player |
| **Drag the mp4 into the README editor on github.com** | GitHub uploads it and inserts a `github.com/user-attachments/assets/...` URL on its own line; the README then shows an inline player |
| GIF of 15-20 seconds, added as a Markdown image pointing at `docs/img/demo.gif` | Autoplays inline everywhere; no sound, larger file |
| YouTube (unlisted is fine) | Best player; link or thumbnail |

For the drag-and-drop method: put the URL on its own line under the Demo heading, with
blank lines before and after; check the Preview tab shows a player before committing.
The uploaded file does not need to be committed to the repository.

## Honest labeling

Title card or caption: "Recorded without a live API key: model answers come from the
offline file adapter." Remove it only after retaking the video against the real service.

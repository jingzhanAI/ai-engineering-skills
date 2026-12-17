---
name: readme-demo-capture
description: Produce real README screenshots and a captioned demo video of a web app with headless Chrome (Playwright) from a deterministic demo state, regenerable by script, then embed them so they actually play or render on GitHub. Use when preparing a portfolio or project README, recording a product walkthrough, or refreshing screenshots after a UI change.
---

# README Demo Capture

Outcome: a README that shows the real app (every main screen and feature), a 60-120 second
walkthrough video, and one script that retakes the images, so the docs never drift
from the UI.

## Rules

| Rule | Reason |
| --- | --- |
| Capture a **deterministic state**: seeded data, fixed "today", offline model adapter | The same pictures every time; no key or network needed |
| Never present offline or hand-written model output as live; say so in the README and on the video title card | Honest portfolio |
| Look at every image before using it | Looking found a real bug ("undefined" in a dialog); screenshots double as a UI test |
| Cover every feature a reader would ask about: main views, empty/error/stale states, forms and dialogs, the audit trail | "Does it have X?" should be answered by a picture |
| No secrets, personal emails, or real data in frames; commit with a noreply email | Public repository |

## Workflow

1. Start the app on a fresh database with the demo seed; if AI is involved, use the file
   adapter and pre-write valid answers (see `rules-first-ai-ranking`).
2. Adapt [assets/capture-template.py](assets/capture-template.py): list the screens and
   interactions; run it in fast mode with screenshots only, and review the images.
3. Fix what the images reveal (labels, overlapping toasts, clipped dialogs) and retake.
4. Record the video once in full mode, convert with ffmpeg, and extract frames at 4-6
   timestamps to check the title card, a caption over dense content, and the end card.
5. Save images in `docs/img/` with numbered names; put the retake command in the README.
6. Embed: screenshots with relative Markdown images; the video as described in
   [references/video-and-embedding.md](references/video-and-embedding.md).
7. Re-run the project's tests after any UI fix made while capturing.

## Cautions

- Run the recorder against a database you can throw away; the walkthrough approves and
  records real changes.
- Playwright cannot record the OS cursor; inject a visible dot and move the mouse in
  steps before each click.
- Hide transient toasts in the recording; they cover the captions.

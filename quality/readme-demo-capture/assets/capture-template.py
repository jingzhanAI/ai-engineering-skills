#!/usr/bin/env python3
"""Template: README screenshots (fast mode) or a captioned demo video (full mode).

    pip install playwright && playwright install chromium
    BASE_URL=http://localhost:8000 FAST=1 python capture-template.py   # screenshots only, no waiting
    BASE_URL=http://localhost:8000        python capture-template.py   # records out/video/*.webm

Edit the STEPS function: it is the only app-specific part. Run against a throwaway database,
because a walkthrough changes data. Convert the video afterwards (see
references/video-and-embedding.md). Set CHROME=/path/to/chrome to use an installed browser.
"""
import os
import pathlib
import time

from playwright.sync_api import sync_playwright

BASE = os.environ.get("BASE_URL", "http://localhost:8000")
FAST = os.environ.get("FAST") == "1"
OUT = pathlib.Path(os.environ.get("OUT_DIR", "out"))
(OUT / "shots").mkdir(parents=True, exist_ok=True)
(OUT / "video").mkdir(parents=True, exist_ok=True)

# Cursor dot, caption bar, title card; toasts hidden so they never cover the captions.
INIT = r"""
window.addEventListener('DOMContentLoaded', () => {
  const st = document.createElement('style');
  st.textContent = `
  #fc{position:fixed;z-index:99999;width:22px;height:22px;border-radius:50%;background:rgba(255,200,0,.55);
      border:2px solid #ffb300;pointer-events:none;transform:translate(-50%,-50%);left:-50px;top:-50px}
  #cap{position:fixed;z-index:99998;left:50%;bottom:26px;transform:translateX(-50%);max-width:900px;
       background:rgba(15,30,25,.92);color:#fff;font:600 21px/1.35 system-ui,sans-serif;padding:12px 22px;
       border-radius:12px;text-align:center;opacity:0;transition:opacity .3s;pointer-events:none}
  #cap.on{opacity:1}
  #ttl{position:fixed;z-index:100000;inset:0;background:#10281f;color:#fff;display:flex;flex-direction:column;
       align-items:center;justify-content:center;font-family:system-ui,sans-serif;text-align:center;
       opacity:0;pointer-events:none;transition:opacity .5s}
  #ttl.on{opacity:1} #ttl h1{font-size:52px;margin:0 0 14px} #ttl p{font-size:24px;margin:6px 0;max-width:980px}
  #ttl small{font-size:17px;opacity:.7;margin-top:26px;max-width:900px}
  .toast{display:none!important}`;
  document.head.appendChild(st);
  for (const id of ['fc', 'cap', 'ttl']) { const d = document.createElement('div'); d.id = id; document.body.appendChild(d); }
  document.addEventListener('mousemove', e => {
    const f = document.getElementById('fc'); f.style.left = e.clientX + 'px'; f.style.top = e.clientY + 'px';
  });
});
"""


def sleep(seconds):
    time.sleep(0.15 if FAST else seconds)


class Recorder:
    def __init__(self, page):
        self.page, self.n = page, 0

    def shot(self, name):
        """Fast mode: save a screenshot named NN_name.png (review every one of them)."""
        if FAST:
            self.page.screenshot(path=str(OUT / "shots" / f"{self.n:02d}_{name}.png"))
            self.n += 1

    def cap(self, text=None):
        self.page.evaluate(
            "t => { const c = document.getElementById('cap'); "
            "if (t) { c.textContent = t; c.classList.add('on'); } else c.classList.remove('on'); }", text)

    def title(self, heading, lines=(), small="", on=True):
        self.page.evaluate(
            "([h, l, s, on]) => { const t = document.getElementById('ttl'); "
            "if (on) t.innerHTML = `<h1>${h}</h1>${l.map(x => '<p>' + x + '</p>').join('')}<small>${s}</small>`; "
            "t.classList.toggle('on', on); }", [heading, list(lines), small, on])

    def move(self, selector, nth=0):
        el = self.page.locator(selector).nth(nth)
        el.scroll_into_view_if_needed()
        box = el.bounding_box()
        self.page.mouse.move(box["x"] + box["width"] / 2, box["y"] + box["height"] / 2, steps=8 if FAST else 28)

    def click(self, selector, nth=0):
        self.move(selector, nth)
        sleep(0.4)
        self.page.mouse.down(); sleep(0.12); self.page.mouse.up(); sleep(0.5)

    def smooth_scroll(self, dy, wait=1.2):
        self.page.evaluate("dy => window.scrollBy({top: dy, behavior: 'smooth'})", dy)
        sleep(wait)


def STEPS(r: Recorder):
    """EDIT ME: one block per feature. Keep captions short; pause 3-5 s so they can be read."""
    page = r.page
    r.title("My App", ["What it does in one sentence."], "Recorded with sample data.")
    sleep(5); r.shot("title"); r.title("", on=False); sleep(0.8)

    r.cap("Main view: what the person sees first"); sleep(3.5); r.shot("main")
    # r.click("nav button:has-text('Reports')"); r.cap("Reports: ..."); sleep(3.5); r.shot("reports")
    # r.click("header .primary-action"); page.wait_for_selector("dialog"); r.cap("Form: ..."); sleep(3); r.shot("form")
    r.cap()
    r.title("The one-line takeaway", ["github.com/<user>/<repo>"], "Tests, Docker, and the retake script are in the repo.")
    sleep(4)


def main():
    with sync_playwright() as p:
        launch = {"executable_path": os.environ["CHROME"], "args": ["--no-sandbox"]} if os.environ.get("CHROME") else {}
        browser = p.chromium.launch(**launch)
        ctx = browser.new_context(
            viewport={"width": 1280, "height": 720},
            record_video_dir=None if FAST else str(OUT / "video"),
            record_video_size={"width": 1280, "height": 720})
        ctx.add_init_script(INIT)
        page = ctx.new_page()
        errors = []
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.goto(BASE)
        page.wait_for_load_state("networkidle")
        page.mouse.move(640, 360)
        STEPS(Recorder(page))
        print("page errors:", errors or "none")
        ctx.close()      # the video file is finalized when the context closes
        browser.close()
    if not FAST:
        videos = sorted((OUT / "video").glob("*.webm"), key=lambda f: f.stat().st_mtime)
        print("video:", videos[-1] if videos else "none")


if __name__ == "__main__":
    main()

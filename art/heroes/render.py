"""Renders the hero portraits: python3 art/heroes/render.py [id ...]  (needs node + playwright, Pillow)

Writes assets/heroes/<id>.webp (the figure, transparent) and <id>_bg.webp (its background).
"""
import json
import pathlib
import subprocess
import sys
import tempfile

from PIL import Image

import heroes
import kit

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "heroes"
SCALE = 1.5
SHOOT = """
const { chromium } = require('playwright');
const jobs = JSON.parse(require('fs').readFileSync(process.argv[2]));
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: %d, height: %d }, deviceScaleFactor: %s });
  for (const [svg, png] of jobs) {
    await p.setContent('<style>*{margin:0}html,body{background:transparent}svg{display:block}</style>' + svg);
    await p.screenshot({ path: png, omitBackground: true });
  }
  await b.close();
})();
""" % (kit.W, kit.H, SCALE)


def main():
    ids = sys.argv[1:] or list(heroes.ALL)
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        jobs = []
        for i in ids:
            back, figure = heroes.ALL[i]()
            jobs += [[kit.svg(back), str(tmp / f"{i}_bg.png")], [kit.svg(figure), str(tmp / f"{i}.png")]]
        (tmp / "jobs.json").write_text(json.dumps(jobs))
        (tmp / "shoot.js").write_text(SHOOT)
        subprocess.run(["node", str(tmp / "shoot.js"), str(tmp / "jobs.json")], check=True)
        for _, png in jobs:
            png = pathlib.Path(png)
            im = Image.open(png).convert("RGB" if png.stem.endswith("_bg") else "RGBA")
            im.save(OUT / f"{png.stem}.webp", quality=90, method=4)


if __name__ == "__main__":
    main()

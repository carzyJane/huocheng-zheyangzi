#!/usr/bin/env python3
"""Copy jam-scope original art from ../assets into public/assets, compressed.

Originals are never modified. Photos/illustrations -> WebP (max width per
group, quality 82); pixel frames/icons stay PNG (tiny, crisp). The pixel
font is copied byte-for-byte (full woff2, no subsetting).
Requires Pillow. Run: python3 tools/copy-assets.py
"""
import pathlib, shutil
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent  # repo root
SRC = ROOT / "assets"
DST = ROOT / "h5" / "public" / "assets"

NPCS = ["jing_tai", "lin_wen", "bi_yi", "kun_kun"]
# (source rel path, max width or None=keep png as-is)
JOBS = []
for npc in NPCS:
    JOBS.append((f"image/npc_{npc}_avatar.png", 256))
    JOBS.append((f"image/npc_{npc}_fullbody.png", 512))
JOBS += [
    # Jam cover: regenerated from the original without the v3.0 update banner
    # (source kept in h5/cover-candidates/); falls back to the original cover.
    ("image/ui/start-page-cover.png", 720),
    ("image/ui/header-city.png", 720),
    ("image/ui/frame-outer-96.png", None),
    ("image/ui/frame-panel-64.png", None),
    ("image/ui/living-money-icon.png", None),
]
for name in ["scene-base", "window-sunny", "window-overcast", "window-rainy",
             "window-night", "character-energetic", "character-neutral",
             "character-tired", "character-exhausted", "character-unwell",
             "character-waist-pain", "equipment-default", "cat-fat-black"]:
    JOBS.append((f"image/ui/scene/{name}.png", 640))
for name in ["health", "body", "body-shape", "calendar", "dumbbell", "money",
             "person", "relationship", "home", "identity-card", "recovery",
             "strength", "training", "records", "settings"]:
    JOBS.append((f"image/ui/profile-icons/{name}.png", 96))
for name in ["Health-Monitor-Heart-Beat", "Interface-Essential-Calendar-Appointment",
             "Interface-Essential-Home-2", "Interface-Essential-Flash",
             "Interface-Essential-Clock", "Hand-Love"]:
    JOBS.append((f"image/ui/pixel-icons/streamline/{name}--Streamline-Pixel.png", None))

def main():
    total = 0
    for rel, max_w in JOBS:
        src = SRC / rel
        if rel == "image/ui/start-page-cover.png":
            jam_cover = ROOT / "h5" / "cover-candidates" / "start-page-cover-jam.webp"
            if jam_cover.exists():
                src = jam_cover
        if not src.exists():
            raise SystemExit(f"missing source asset: {src}")
        if max_w is None:
            dst = DST / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, dst)
        else:
            dst = (DST / rel).with_suffix(".webp")
            dst.parent.mkdir(parents=True, exist_ok=True)
            im = Image.open(src)
            if im.width > max_w:
                im = im.resize((max_w, round(im.height * max_w / im.width)),
                               Image.LANCZOS)
            im.save(dst, "WEBP", quality=82, method=6)
        size = dst.stat().st_size
        total += size
        print(f"{dst.relative_to(DST)}  {size/1024:.0f} KB")
    font_src = SRC / "fonts/fusion-pixel-12px-monospaced-sc-latin-400-normal.woff2"
    font_dst = DST / "fonts" / font_src.name
    font_dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(font_src, font_dst)
    total += font_dst.stat().st_size
    print(f"fonts/{font_src.name}  {font_dst.stat().st_size/1024:.0f} KB (original, unsubset)")
    print(f"TOTAL {total/1024:.0f} KB across {len(JOBS)+1} files")

if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Copy jam-scope original art from ../assets into public/assets, compressed.

Originals are never modified. Photos/illustrations -> WebP (max width per
group, quality 82); pixel frames/icons stay PNG (tiny, crisp). The pixel
font is copied byte-for-byte (full woff2, no subsetting).
Requires Pillow. Run: python3 tools/copy-assets.py
"""
import pathlib, shutil, subprocess
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent  # repo root
SRC = ROOT / "assets"
DST = ROOT / "h5" / "public" / "assets"

NPCS = ["jing_tai", "tang_bo", "lu_si", "hao_tiantian", "kun_kun", "bi_yi", "lin_wen", "a_ruo", "zhou_kai_dan", "zhou_xu", "qiao_mian", "dai_quan", "zhen_ziran", "chi_zhou", "he_zu", "chang_xie", "gu_huan", "yue_zhen"]  # levi handled below (timestamped sources)
# (source rel path, max width or None=keep png as-is)
JOBS = []
for npc in NPCS:
    JOBS.append((f"image/npc_{npc}_avatar.png", 256))
    JOBS.append((f"image/npc_{npc}_fullbody.png", 512))
# Levi's source files carry timestamped names; dest keeps npc_levi_* shape.
JOBS += [
    ("image/levi_avatar_20260729070114.png", 256, "image/npc_levi_avatar.png"),
    ("image/levi_fullbody_whey_20260729070333.png", 512, "image/npc_levi_fullbody.png"),
]
JOBS += [
    # Jam cover: regenerated from the original without the v3.0 update banner
    # (source kept in h5/cover-candidates/); falls back to the original cover.
    ("image/ui/start-page-cover.png", 720),
    ("image/ui/header-city.png", 720),
    ("image/ui/frame-outer-96.png", None),
    ("image/ui/frame-panel-64.png", None),
    ("image/ui/living-money-icon.png", None),
    ("image/ui/observation-icons/message.png", None),
]
# 颅内剧场 scene stickers: every layer MonthlyScene.lua can resolve.
for name in ["scene-base", "window-sunny", "window-overcast", "window-rainy",
             "window-night", "character-energetic", "character-neutral",
             "character-tired", "character-exhausted", "character-unwell",
             "character-waist-pain", "character-empty",
             "equipment-default", "equipment-with-items", "cat-fat-black"]:
    JOBS.append((f"image/ui/scene/{name}.png", 640))
for name in ["health", "body", "body-shape", "calendar", "dumbbell", "money",
             "person", "relationship", "home", "identity-card", "recovery",
             "strength", "training", "records", "settings"]:
    JOBS.append((f"image/ui/profile-icons/{name}.png", 96))
for name in ["Health-Monitor-Heart-Beat", "Interface-Essential-Calendar-Appointment",
             "Interface-Essential-Home-2", "Interface-Essential-Flash",
             "Interface-Essential-Clock", "Hand-Love",
             # PixelIconData paths used by setup / home / locations chrome
             "Interface-Essential-Heart-Favorite", "Health-Brain-2",
             "Entertainment-Events-Hobbies-Board-Game-Dice",
             "Business-Prodect-Diamond", "Health-Drug-Medicine-Bag-Aid-1",
             "Hand-Like", "Food-Drink-Pizza",
             "Building-Real-Eastate-House-2", "Ecology-Tree"]:
    JOBS.append((f"image/ui/pixel-icons/streamline/{name}--Streamline-Pixel.png", None))
for name in ["gym", "body-type", "strength"]:
    JOBS.append((f"image/ui/pixel-icons/generated/{name}.png", None))

def main():
    total = 0
    for job in JOBS:
        rel, max_w = job[0], job[1]
        dest_rel = job[2] if len(job) > 2 else rel
        src = SRC / rel
        if rel == "image/ui/start-page-cover.png":
            jam_cover = ROOT / "h5" / "cover-candidates" / "start-page-cover-jam.webp"
            if jam_cover.exists():
                src = jam_cover
        if not src.exists():
            raise SystemExit(f"missing source asset: {src}")
        if max_w is None:
            dst = DST / dest_rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, dst)
        else:
            dst = (DST / dest_rel).with_suffix(".webp")
            dst.parent.mkdir(parents=True, exist_ok=True)
            im = Image.open(src)
            if im.width > max_w:
                im = im.resize((max_w, round(im.height * max_w / im.width)),
                               Image.LANCZOS)
            im.save(dst, "WEBP", quality=82, method=6)
        size = dst.stat().st_size
        total += size
        print(f"{dst.relative_to(DST)}  {size/1024:.0f} KB")
    # Generated kawaii charm sticker (source in h5/cover-candidates/,
    # transparent 200x640); copied as-is, binary cannot enter git via
    # the connector, so a fresh clone needs the source file present.
    charm_src = ROOT / "h5" / "cover-candidates" / "charm-sticker.webp"
    if charm_src.exists():
        charm_dst = DST / "image/ui/charm-sticker.webp"
        charm_dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(charm_src, charm_dst)
        total += charm_dst.stat().st_size
        print(f"image/ui/charm-sticker.webp  {charm_dst.stat().st_size/1024:.0f} KB")
    # Original audio: BGM loop + click. BGM transcoded mono 40kbps and split
    # into <=80KB parts (app reassembles; keeps every file uploadable).
    audio_dst = DST / "audio"
    audio_dst.mkdir(parents=True, exist_ok=True)
    bgm_tmp = audio_dst / "bgm.mp3"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i",
                    str(SRC / "audio/sonican-sneaky-jazz-curious-loop-527153.mp3"),
                    "-ac", "1", "-b:a", "40k", str(bgm_tmp)], check=True)
    data = bgm_tmp.read_bytes(); bgm_tmp.unlink()
    for i in range(0, len(data), 80000):
        part = audio_dst / f"bgm.mp3.part{i // 80000}"
        part.write_bytes(data[i:i + 80000])
        total += part.stat().st_size
        print(f"audio/{part.name}  {part.stat().st_size/1024:.0f} KB")
    click_dst = audio_dst / "click.mp3"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i",
                    str(SRC / "audio/mixkit-modern-technology-select-3124.wav"),
                    "-ac", "1", "-b:a", "64k", str(click_dst)], check=True)
    total += click_dst.stat().st_size
    print(f"audio/click.mp3  {click_dst.stat().st_size/1024:.0f} KB")
    font_src = SRC / "fonts/fusion-pixel-12px-monospaced-sc-latin-400-normal.woff2"
    font_dst = DST / "fonts" / font_src.name
    font_dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(font_src, font_dst)
    total += font_dst.stat().st_size
    print(f"fonts/{font_src.name}  {font_dst.stat().st_size/1024:.0f} KB (original, unsubset)")
    print(f"TOTAL {total/1024:.0f} KB across {len(JOBS)+1} files")

if __name__ == "__main__":
    main()

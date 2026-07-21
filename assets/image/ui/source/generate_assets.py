#!/usr/bin/env python3
import random
import struct
import zlib
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent
SCENE_OUT = OUT / "scene"

COLORS = {
    "black": (12, 15, 13, 255),
    "header": (23, 54, 47, 255),
    "header2": (35, 73, 63, 255),
    "text": (23, 43, 37, 255),
    "paper": (237, 243, 238, 255),
    "paper2": (220, 231, 223, 255),
    "paper3": (194, 209, 199, 255),
    "line": (88, 114, 104, 255),
    "strong": (40, 75, 64, 255),
    "accent": (214, 154, 69, 255),
    "success": (86, 117, 92, 255),
    "info": (113, 128, 135, 255),
    "sky": (160, 190, 188, 255),
}


class Canvas:
    def __init__(self, width, height, color):
        self.w = width
        self.h = height
        self.pixels = [list(color)] * (width * height)

    def pixel(self, x, y, color):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.pixels[y * self.w + x] = list(color)

    def rect(self, x, y, width, height, color):
        for yy in range(max(0, y), min(self.h, y + height)):
            start = yy * self.w + max(0, x)
            end = yy * self.w + min(self.w, x + width)
            self.pixels[start:end] = [list(color)] * max(0, end - start)

    def outline(self, x, y, width, height, color, thickness=1):
        self.rect(x, y, width, thickness, color)
        self.rect(x, y + height - thickness, width, thickness, color)
        self.rect(x, y, thickness, height, color)
        self.rect(x + width - thickness, y, thickness, height, color)

    def line(self, x0, y0, x1, y1, color, thickness=1):
        dx = abs(x1 - x0)
        sx = 1 if x0 < x1 else -1
        dy = -abs(y1 - y0)
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            self.rect(x0 - thickness // 2, y0 - thickness // 2, thickness, thickness, color)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def circle(self, cx, cy, radius, color):
        for y in range(-radius, radius + 1):
            for x in range(-radius, radius + 1):
                if x * x + y * y <= radius * radius:
                    self.pixel(cx + x, cy + y, color)

    def save(self, path):
        raw = bytearray()
        for y in range(self.h):
            raw.append(0)
            for x in range(self.w):
                raw.extend(self.pixels[y * self.w + x])
        def chunk(kind, data):
            return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
        png = b"\x89PNG\r\n\x1a\n"
        png += chunk(b"IHDR", struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0))
        png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        png += chunk(b"IEND", b"")
        path.write_bytes(png)


def gym_scene():
    c = Canvas(780, 300, COLORS["header"])
    c.rect(12, 12, 756, 248, COLORS["line"])
    c.rect(20, 20, 740, 232, COLORS["text"])
    c.rect(240, 30, 452, 178, COLORS["sky"])
    c.rect(248, 38, 436, 162, COLORS["paper2"])
    c.rect(248, 148, 436, 52, (134, 163, 154, 255))
    buildings = [(270, 116, 42, 84, COLORS["info"]), (320, 92, 52, 108, COLORS["line"]),
                 (386, 128, 34, 72, COLORS["success"]), (470, 108, 62, 92, COLORS["muted"] if "muted" in COLORS else COLORS["line"]),
                 (548, 126, 42, 74, COLORS["info"]), (604, 88, 54, 112, COLORS["line"])]
    for x, y, w, h, color in buildings:
        c.rect(x, y, w, h, color)
        for wy in range(y + 8, y + h - 4, 13):
            for wx in range(x + 7, x + w - 4, 12):
                c.rect(wx, wy, 3, 4, COLORS["paper3"])
    c.rect(386, 38, 7, 162, COLORS["strong"])
    c.rect(532, 38, 7, 162, COLORS["strong"])
    c.rect(248, 194, 436, 6, COLORS["strong"])
    c.rect(34, 38, 150, 172, COLORS["header2"])
    c.rect(48, 48, 12, 146, COLORS["black"])
    c.rect(154, 48, 12, 146, COLORS["black"])
    c.rect(48, 72, 118, 8, COLORS["accent"])
    c.rect(48, 132, 118, 8, COLORS["line"])
    for cx in (78, 136):
        c.circle(cx, 106, 20, COLORS["info"])
        c.circle(cx, 106, 13, COLORS["text"])
    c.rect(58, 164, 96, 15, COLORS["text"])
    c.rect(76, 179, 12, 38, COLORS["strong"])
    c.rect(130, 179, 12, 38, COLORS["strong"])
    c.rect(702, 44, 38, 166, COLORS["header2"])
    c.rect(712, 58, 8, 134, COLORS["black"])
    c.rect(696, 72, 50, 8, COLORS["accent"])
    c.rect(16, 218, 748, 34, COLORS["black"])
    for x in range(70, 750, 70):
        c.rect(x, 218, 2, 34, (52, 58, 52, 255))
    c.rect(16, 235, 748, 2, (52, 58, 52, 255))
    c.rect(362, 180, 54, 48, COLORS["header2"])
    c.rect(370, 144, 38, 42, COLORS["text"])
    c.rect(376, 134, 26, 18, COLORS["black"])
    c.rect(354, 188, 12, 46, COLORS["accent"])
    c.rect(412, 188, 12, 46, COLORS["accent"])
    c.rect(346, 226, 86, 12, COLORS["strong"])
    c.rect(28, 266, 724, 22, COLORS["header"])
    c.rect(36, 272, 180, 4, COLORS["success"])
    c.rect(36, 280, 112, 3, COLORS["line"])
    c.save(OUT / "pixel-gym-scene.png")


def _transparent_scene():
    return Canvas(780, 300, (0, 0, 0, 0))


def _draw_window(c, sky, skyline, lit=False, rain=False):
    c.rect(248, 38, 436, 162, sky)
    c.rect(248, 148, 436, 52, skyline)
    buildings = [(270, 116, 42, 84), (320, 92, 52, 108), (386, 128, 34, 72),
                 (470, 108, 62, 92), (548, 126, 42, 74), (604, 88, 54, 112)]
    shades = [COLORS["info"], COLORS["line"], COLORS["success"], COLORS["line"], COLORS["info"], COLORS["line"]]
    for i, (x, y, w, h) in enumerate(buildings):
        c.rect(x, y, w, h, shades[i])
        if lit:
            for wy in range(y + 9, y + h - 5, 14):
                for wx in range(x + 7, x + w - 4, 13):
                    c.rect(wx, wy, 4, 5, COLORS["accent"])
    if rain:
        for x in range(258, 680, 24):
            c.line(x, 48 + (x % 17), x - 8, 70 + (x % 17), COLORS["paper3"], 2)


def scene_layers():
    SCENE_OUT.mkdir(parents=True, exist_ok=True)

    base = _transparent_scene()
    base.rect(0, 0, 780, 300, COLORS["header"])
    base.rect(12, 12, 756, 248, COLORS["line"])
    base.rect(20, 20, 740, 232, COLORS["text"])
    base.rect(240, 30, 452, 178, COLORS["strong"])
    base.rect(248, 38, 436, 162, (0, 0, 0, 0))
    base.rect(386, 38, 7, 162, COLORS["strong"])
    base.rect(532, 38, 7, 162, COLORS["strong"])
    base.rect(248, 194, 436, 6, COLORS["strong"])
    base.rect(16, 218, 748, 34, COLORS["black"])
    for x in range(70, 750, 70):
        base.rect(x, 218, 2, 34, (52, 58, 52, 255))
    base.rect(16, 235, 748, 2, (52, 58, 52, 255))
    base.rect(346, 226, 86, 12, COLORS["strong"])
    base.rect(28, 266, 724, 22, COLORS["header"])
    base.rect(36, 272, 180, 4, COLORS["success"])
    base.rect(36, 280, 112, 3, COLORS["line"])
    base.save(SCENE_OUT / "scene-base.png")

    windows = {
        "sunny": ((205, 219, 210, 255), (134, 163, 154, 255), False, False),
        "overcast": ((154, 177, 168, 255), (104, 132, 122, 255), False, False),
        "rainy": ((113, 137, 135, 255), (79, 103, 94, 255), False, True),
        "night": ((28, 48, 55, 255), (23, 43, 37, 255), True, False),
    }
    for name, args in windows.items():
        layer = _transparent_scene()
        _draw_window(layer, *args)
        layer.save(SCENE_OUT / f"window-{name}.png")

    equipment = _transparent_scene()
    equipment.rect(34, 38, 150, 172, COLORS["header2"])
    equipment.rect(48, 48, 12, 146, COLORS["black"])
    equipment.rect(154, 48, 12, 146, COLORS["black"])
    equipment.rect(48, 72, 118, 8, COLORS["accent"])
    equipment.rect(48, 132, 118, 8, COLORS["line"])
    for cx in (78, 136):
        equipment.circle(cx, 106, 20, COLORS["info"])
        equipment.circle(cx, 106, 13, COLORS["text"])
    equipment.rect(58, 164, 96, 15, COLORS["text"])
    equipment.rect(76, 179, 12, 38, COLORS["strong"])
    equipment.rect(130, 179, 12, 38, COLORS["strong"])
    equipment.rect(702, 44, 38, 166, COLORS["header2"])
    equipment.rect(712, 58, 8, 134, COLORS["black"])
    equipment.rect(696, 72, 50, 8, COLORS["accent"])
    equipment.save(SCENE_OUT / "equipment-default.png")

    traces = _transparent_scene()
    traces.pixels = [pixel[:] for pixel in equipment.pixels]
    traces.rect(176, 188, 18, 28, COLORS["accent"])
    traces.rect(179, 181, 12, 8, COLORS["paper3"])
    traces.circle(680, 222, 13, COLORS["line"])
    traces.circle(680, 222, 7, COLORS["text"])
    traces.rect(650, 228, 58, 5, COLORS["accent"])
    traces.save(SCENE_OUT / "equipment-with-items.png")

    def draw_person(name, head_x, head_y, body_x, body_y, tired=False, waist=False):
        person = _transparent_scene()
        person.rect(362, 180, 54, 48, COLORS["header2"])
        person.rect(354, 188, 12, 46, COLORS["accent"])
        person.rect(412, 188, 12, 46, COLORS["accent"])
        person.rect(head_x, head_y, 26, 18, COLORS["black"])
        person.rect(body_x, body_y, 38, 42, COLORS["text"])
        if tired:
            person.rect(body_x - 10, body_y + 12, 14, 8, COLORS["info"])
        if waist:
            person.rect(body_x + 30, body_y + 22, 18, 7, COLORS["accent"])
        person.save(SCENE_OUT / f"character-{name}.png")

    draw_person("neutral", 376, 134, 370, 144)
    draw_person("tired", 388, 145, 374, 158, tired=True)
    draw_person("waist-pain", 376, 134, 370, 144, waist=True)
    _transparent_scene().save(SCENE_OUT / "character-empty.png")


def frames():
    c = Canvas(96, 96, COLORS["header"])
    c.rect(3, 3, 90, 90, COLORS["header2"])
    c.outline(3, 3, 90, 90, COLORS["black"], 3)
    c.outline(10, 10, 76, 76, COLORS["line"], 3)
    c.rect(16, 16, 64, 64, COLORS["paper"])
    c.outline(16, 16, 64, 64, COLORS["strong"], 2)
    for x, y in ((6, 6), (83, 6), (6, 83), (83, 83)):
        c.rect(x, y, 7, 7, COLORS["info"])
    c.save(OUT / "frame-outer-96.png")

    c = Canvas(64, 64, COLORS["paper"])
    c.outline(1, 1, 62, 62, COLORS["strong"], 2)
    c.outline(5, 5, 54, 54, COLORS["line"], 1)
    c.rect(9, 9, 2, 2, COLORS["accent"])
    c.rect(53, 53, 2, 2, COLORS["accent"])
    c.save(OUT / "frame-panel-64.png")


def textures():
    random.seed(1997)
    for name, size, base, speck in (
        ("texture-paper-128.png", 128, COLORS["paper"], COLORS["paper3"]),
        ("texture-screen-64.png", 64, COLORS["header"], COLORS["line"]),
        ("texture-plastic-128.png", 128, COLORS["header2"], COLORS["line"]),
    ):
        c = Canvas(size, size, base)
        for _ in range(size * size // 90):
            c.pixel(random.randrange(size), random.randrange(size), speck)
        if "plastic" in name:
            for y in (24, 68, 104):
                c.rect(0, y, size, 1, COLORS["header"])
        c.save(OUT / name)


def icons():
    c = Canvas(256, 32, COLORS["paper"])
    ink = COLORS["header"]
    def box(ox, selected=False):
        c.outline(ox + 2, 2, 12, 12, ink, 2)
        if selected:
            c.line(ox + 5, 8, ox + 7, 11, ink, 2)
            c.line(ox + 7, 11, ox + 12, 5, ink, 2)
    for i in range(16):
        ox = i * 16
        if i == 0:
            box(ox); c.rect(ox + 5, 2, 6, 5, COLORS["paper"]); c.outline(ox + 5, 9, 6, 5, ink, 1)
        elif i in (1, 2, 3, 4, 5, 6, 7):
            c.circle(ox + 8, 8, 6, ink); c.circle(ox + 8, 8, 3, COLORS["paper"])
        elif i == 8:
            c.line(ox + 2, 8, ox + 13, 8, ink, 2); c.line(ox + 9, 4, ox + 13, 8, ink, 2); c.line(ox + 9, 12, ox + 13, 8, ink, 2)
        elif i == 9:
            c.line(ox + 3, 8, ox + 14, 8, ink, 2); c.line(ox + 3, 8, ox + 7, 4, ink, 2); c.line(ox + 3, 8, ox + 7, 12, ink, 2)
        elif i == 10:
            c.line(ox + 2, 4, ox + 7, 8, ink, 2); c.line(ox + 7, 8, ox + 2, 12, ink, 2); c.line(ox + 8, 4, ox + 13, 8, ink, 2); c.line(ox + 13, 8, ox + 8, 12, ink, 2)
        elif i == 11:
            c.line(ox + 14, 4, ox + 9, 8, ink, 2); c.line(ox + 9, 8, ox + 14, 12, ink, 2); c.line(ox + 8, 4, ox + 3, 8, ink, 2); c.line(ox + 3, 8, ox + 8, 12, ink, 2)
        elif i == 12:
            box(ox, False)
        elif i == 13:
            box(ox, True)
        elif i == 14:
            c.line(ox + 8, 1, ox + 8, 15, ink, 2); c.line(ox + 1, 8, ox + 15, 8, ink, 2); c.line(ox + 3, 3, ox + 13, 13, ink, 2); c.line(ox + 13, 3, ox + 3, 13, ink, 2)
        else:
            c.rect(ox + 4, 3, 3, 10, ink); c.rect(ox + 8, 5, 3, 6, ink); c.rect(ox + 12, 7, 2, 2, ink)
    c.save(OUT / "icons-16-sprite.png")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    gym_scene()
    scene_layers()
    frames()
    textures()
    icons()

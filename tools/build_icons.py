"""Draws the GaadiTime mark and writes every icon the app needs.

Original artwork for Ibtidaa Tech, in the family of CalcDost, UnitUstad and
WaqtWatch: the open ring of the company logo with a node at its tip, and here a
bus whose signal reaches the node.

Run from the project folder:  python tools/build_icons.py
Needs:  pip install pillow cairocffi
"""
import math
import os

import cairocffi as cairo
from PIL import Image

NAVY, LIME, WHITE = (14, 71, 131), (155, 224, 58), (255, 255, 255)
RES = 'android/app/src/main/res'
DENSITY = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


def mark(size, scale=1.0, back=None, one=None, round_by=0):
    """The mark in a square. [scale] shrinks it, [one] draws it in one colour."""
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
    c = cairo.Context(s)
    c.scale(size / 290, size / 290)

    def ink(rgb):
        c.set_source_rgb(*[v / 255 for v in rgb])

    def box(x, y, w, h, r):
        c.new_sub_path()
        for cx, cy, a in ((x + w - r, y + r, -90), (x + w - r, y + h - r, 0), (x + r, y + h - r, 90), (x + r, y + r, 180)):
            c.arc(cx, cy, r, math.radians(a), math.radians(a + 90))
        c.close_path()

    if back:
        ink(back)
        box(0, 0, 290, 290, round_by * 290) if round_by else c.rectangle(0, 0, 290, 290)
        c.fill()
    c.translate(145, 145)
    c.scale(scale, scale)
    c.translate(-145, -145)
    white, node = one or WHITE, one or LIME
    # the open ring
    ink(white)
    c.set_line_width(20)
    c.arc(145, 150, 103, math.radians(-90 + 65), math.radians(270 + 8))
    c.stroke()
    # the signal, from the roof to the node
    c.set_line_width(14)
    c.set_line_join(cairo.LINE_JOIN_MITER)
    c.move_to(157, 128)
    c.line_to(157, 119)
    c.line_to(200, 76)
    c.stroke()
    # the bus: body and wheels, with window and lamps cut out
    c.push_group()
    ink(white)
    box(92, 126, 100, 84, 15)
    c.fill()
    for x in (104, 160):
        box(x, 200, 20, 24, 6)
        c.fill()
    c.set_operator(cairo.OPERATOR_CLEAR)
    box(105, 140, 74, 32, 6)
    c.fill()
    for x in (113, 171):
        c.arc(x, 190, 7, 0, 7)
        c.fill()
    c.pop_group_to_source()
    c.paint()
    ink(node)
    c.arc(205, 71, 20, 0, 7)
    c.fill()
    s.flush()
    return Image.frombuffer('RGBA', (size, size), bytes(s.get_data()), 'raw', 'BGRa', 0, 1).copy()


def save(im, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path)


for name, k in DENSITY.items():
    px = lambda dp: round(dp * k)
    save(mark(px(48), .92, NAVY, round_by=.22), f'{RES}/mipmap-{name}/ic_launcher.png')
    # Adaptive icons are cut to the middle 72 of 108.
    save(mark(px(108), .62), f'{RES}/mipmap-{name}/ic_launcher_foreground.png')
    save(mark(px(108), .62, one=(0, 0, 0)), f'{RES}/mipmap-{name}/ic_launcher_monochrome.png')
    save(Image.new('RGB', (px(108), px(108)), NAVY), f'{RES}/mipmap-{name}/ic_launcher_background.png')
    save(mark(px(24), 1.12, one=WHITE), f'{RES}/drawable-{name}/ic_stat.png')
save(mark(256, .92, NAVY, round_by=.22), 'assets/app.png')
save(mark(512, 1, NAVY).convert('RGB'), 'store/icon-512.png')
save(mark(32, 1, NAVY, round_by=.2), 'web/favicon.png')
for n in (192, 512):
    save(mark(n, .92, NAVY, round_by=.22), f'web/icons/Icon-{n}.png')
    save(mark(n, .78, NAVY), f'web/icons/Icon-maskable-{n}.png')
print('Icons written')

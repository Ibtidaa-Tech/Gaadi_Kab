"""Draws the Gaadi Kab? logo and writes every icon the project needs.

The mark is original artwork for Ibtidaa Tech, drawn from plain geometry in
this file: a bus seen head-on, its destination board replaced by a clock
showing 8 o'clock. Nothing is traced or copied from another logo.
brand/logo.svg is the same drawing by hand, for printing and large use.

Run from the project root (needs Pillow):
    python tools/build_icons.py

Writes:
  android/app/src/main/res/mipmap-*/ic_launcher.png            legacy icon
  android/app/src/main/res/mipmap-*/ic_launcher_foreground.png adaptive layer
  web/favicon.png, web/icons/Icon-*.png                        web + PWA
  assets/logo.png                                              shown in-app
  brand/play-store-icon-512.png                                Play listing
"""
import math
import os

from PIL import Image, ImageDraw

GREEN = (11, 110, 79, 255)  # #0B6E4F - Ibtidaa Tech green, the app's seed
CREAM = (246, 244, 236, 255)  # #F6F4EC - the bus body
AMBER = (242, 183, 5, 255)  # #F2B705 - headlights

SS = 8  # supersampling: draw big, shrink down, edges come out smooth


def _mark(draw, x0, y0, size):
    """Draws the bus-and-clock mark in a size x size box at (x0, y0).

    Geometry is written against a 100 x 100 box and scaled, so every icon
    size comes from the same drawing.
    """

    def p(x, y):
        return (x0 + x * size / 100, y0 + y * size / 100)

    def box(a, b, c, d):
        return [p(a, b), p(c, d)]

    r = size / 100

    # Bus body, seen head-on: one wide slab with a rounded roof.
    draw.rounded_rectangle(box(9, 7, 91, 95), radius=19 * r, fill=CREAM)

    # Windscreen: nearly the full width, which is what says "vehicle front"
    # rather than "handset".
    draw.rounded_rectangle(box(17, 16, 83, 38), radius=8 * r, fill=GREEN)

    # Headlights, pushed out to the corners.
    draw.rounded_rectangle(box(14, 80, 32, 90), radius=5 * r, fill=AMBER)
    draw.rounded_rectangle(box(68, 80, 86, 90), radius=5 * r, fill=AMBER)

    # Clock face where a bus carries its destination board.
    cx, cy, rad = 50, 60, 18
    draw.ellipse(box(cx - rad, cy - rad, cx + rad, cy + rad), fill=GREEN)

    def hand(hour, length, width):
        angle = math.radians(hour / 12 * 360)
        ex = cx + math.sin(angle) * length
        ey = cy - math.cos(angle) * length
        draw.line([p(cx, cy), p(ex, ey)], fill=CREAM, width=max(1, int(width * r)))

    hand(12, 13.5, 4.6)  # minute hand, straight up
    hand(8, 9.5, 5.2)  # hour hand: eight o'clock
    draw.ellipse(box(cx - 2.6, cy - 2.6, cx + 2.6, cy + 2.6), fill=CREAM)


def _clock_only(draw, x0, y0, size):
    """Just the clock, for 16-32 px icons where the bus turns to mush."""

    def p(x, y):
        return (x0 + x * size / 100, y0 + y * size / 100)

    r = size / 100
    draw.ellipse([p(4, 4), p(96, 96)], fill=CREAM)
    cx, cy = 50, 50

    def hand(hour, length, width):
        angle = math.radians(hour / 12 * 360)
        draw.line(
            [p(cx, cy), p(cx + math.sin(angle) * length, cy - math.cos(angle) * length)],
            fill=GREEN,
            width=max(1, int(width * r)),
        )

    hand(12, 30, 11)
    hand(8, 21, 12)


def icon(size, *, background, mark_ratio, corner=0.0, simple=False):
    """One icon. background=None leaves it transparent (adaptive foreground)."""
    big = size * SS
    img = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if background is not None:
        if corner > 0:
            d.rounded_rectangle([0, 0, big - 1, big - 1], radius=corner * big, fill=background)
        else:
            d.rectangle([0, 0, big, big], fill=background)
    m = big * mark_ratio
    off = (big - m) / 2
    (_clock_only if simple else _mark)(d, off, off, m)
    return img.resize((size, size), Image.LANCZOS)


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print(f'  {path}  {img.size[0]}x{img.size[1]}')


def main(root):
    def out(*parts):
        return os.path.join(root, *parts)

    # ---- Android ----
    # Legacy launcher icon: our own rounded tile (48 dp base).
    legacy = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
    for density, px in legacy.items():
        save(
            icon(px, background=GREEN, mark_ratio=0.70, corner=0.22),
            out('android', 'app', 'src', 'main', 'res', f'mipmap-{density}', 'ic_launcher.png'),
        )

    # Adaptive icon foreground (108 dp canvas; art must stay inside the
    # middle 66 dp or the system's mask crops it).
    adaptive = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
    for density, px in adaptive.items():
        save(
            icon(px, background=None, mark_ratio=0.52),
            out(
                'android', 'app', 'src', 'main', 'res',
                f'mipmap-{density}', 'ic_launcher_foreground.png',
            ),
        )

    # ---- Web ----
    save(icon(16, background=GREEN, mark_ratio=0.86, simple=True), out('web', 'favicon.png'))
    for px in (192, 512):
        save(
            icon(px, background=GREEN, mark_ratio=0.70, corner=0.22),
            out('web', 'icons', f'Icon-{px}.png'),
        )
        # Maskable: full bleed, art inside the safe circle.
        save(
            icon(px, background=GREEN, mark_ratio=0.52),
            out('web', 'icons', f'Icon-maskable-{px}.png'),
        )

    # ---- In-app and store ----
    save(icon(512, background=GREEN, mark_ratio=0.70, corner=0.22), out('assets', 'logo.png'))
    save(icon(512, background=GREEN, mark_ratio=0.70, corner=0.0),
         out('brand', 'play-store-icon-512.png'))
    save(icon(1024, background=GREEN, mark_ratio=0.70, corner=0.22),
         out('brand', 'logo-1024.png'))


if __name__ == '__main__':
    main(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))

"""Draws the app icons, splash marks and sounds. Same shapes as lib/widgets/pieces.dart.

Needs: pip install cairocffi numpy.  Run: python3 tool/make_art.py
"""
import json, math, os, struct, wave
import cairocffi as cairo
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DARK, ORANGE = 0x2A1710, 0xF28C1E

def rgb(c, v, a=1.0):
    c.set_source_rgba((v >> 16 & 255) / 255, (v >> 8 & 255) / 255, (v & 255) / 255, a)

def oval(c, x, y, rx, ry, v, a=1.0):
    c.save(); c.translate(x, y); c.scale(rx, ry); c.new_path(); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore()
    rgb(c, v, a); c.fill()

def poly(c, xy, v):
    c.new_path(); c.move_to(*xy[:2])
    for i in range(2, len(xy), 2): c.line_to(xy[i], xy[i + 1])
    c.close_path(); rgb(c, v); c.fill()

def quad(c, x0, y0, x1, y1, x2, y2):
    c.curve_to(x0 + 2 / 3 * (x1 - x0), y0 + 2 / 3 * (y1 - y0), x2 + 2 / 3 * (x1 - x2), y2 + 2 / 3 * (y1 - y2), x2, y2)

def tiger(c):
    for s in (-1, 1):
        oval(c, s*.6, -.62, .31, .31, DARK); oval(c, s*.6, -.6, .23, .23, ORANGE); oval(c, s*.58, -.56, .12, .12, 0xFFE3BF)
    oval(c, 0, .03, .9, .84, DARK); oval(c, 0, .03, .82, .76, ORANGE)
    poly(c, [-.08, -.74, .08, -.74, 0, -.32], DARK)
    for s in (-1, 1):
        poly(c, [s*.22, -.7, s*.37, -.65, s*.2, -.38], DARK)
        poly(c, [s*.81, -.08, s*.8, .09, s*.53, .06], DARK)
        poly(c, [s*.77, .25, s*.69, .41, s*.48, .27], DARK)
        oval(c, s*.2, .42, .27, .23, 0xFFF3E0)
    oval(c, 0, .56, .2, .14, 0xFFF3E0)
    poly(c, [-.15, .18, .15, .18, 0, .34], DARK)
    for s in (-1, 1):
        oval(c, s*.33, -.1, .17, .17, 0xFFF8E8); oval(c, s*.31, -.08, .1, .12, DARK); oval(c, s*.34, -.13, .035, .035, 0xFFFFFF)
    c.new_path(); c.move_to(-.2, .47); quad(c, -.2, .47, -.06, .56, 0, .42); quad(c, 0, .42, .06, .56, .2, .47)
    c.set_line_width(.055); c.set_line_cap(cairo.LINE_CAP_ROUND); rgb(c, DARK); c.stroke()

def goat(c):
    d = 0x33231B
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    for s in (-1, 1):
        for w, v in ((.27, d), (.15, 0xC79A5B)):
            c.new_path(); c.move_to(s*.2, -.5); quad(c, s*.2, -.5, s*.26, -.92, s*.62, -.9); c.set_line_width(w); rgb(c, v); c.stroke()
        c.save(); c.translate(s*.7, -.14); c.rotate(s*.45); oval(c, 0, 0, .3, .17, d); oval(c, 0, 0, .22, .1, 0xF2B8A6); c.restore()
    poly(c, [-.22, .66, .22, .66, .02, 1.0], d)
    oval(c, 0, .08, .62, .78, d); oval(c, 0, .08, .54, .7, 0xFFF7EA)
    poly(c, [-.13, .7, .13, .7, .02, .9], 0xFFF7EA)
    oval(c, 0, -.44, .24, .16, 0xC98B55); oval(c, 0, .5, .32, .22, 0xF2B8A6)
    for s in (-1, 1):
        oval(c, s*.26, -.04, .1, .13, d); oval(c, s*.29, -.09, .035, .035, 0xFFFFFF); oval(c, s*.1, .44, .04, .05, d)
    c.new_path(); c.move_to(-.12, .57); quad(c, -.12, .57, 0, .65, .12, .57); c.set_line_width(.05); rgb(c, d); c.stroke()

def picture(size, scale, ground=True, lines=True):
    """Tiger where the chalk lines meet. [scale] is the head's share of the width."""
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size); c = cairo.Context(s)
    c.scale(size, size)
    if ground: rgb(c, 0x17323A); c.paint()
    c.translate(.5, .5)
    if lines:
        rgb(c, 0xF5EFE2, .9); c.set_line_width(.022); c.set_line_cap(cairo.LINE_CAP_ROUND)
        for x in (-.62, -.21, .21, .62): c.move_to(0, -.46); c.line_to(x, .62)
        for y in (-.12, .27): c.move_to(-.7, y); c.line_to(.7, y)
        c.stroke()
    c.save(); c.translate(0, .03 if lines else 0); c.scale(scale / 2, scale / 2); tiger(c); c.restore()
    return s

def save(s, path):
    path = os.path.join(ROOT, path); os.makedirs(os.path.dirname(path), exist_ok=True)
    w, h = s.get_width(), s.get_height()
    s.write_to_png(path)

def opaque(size, scale, path):
    """iOS icons may not have an alpha channel."""
    s = cairo.ImageSurface(cairo.FORMAT_RGB24, size, size); c = cairo.Context(s)
    c.set_source_surface(picture(size, scale)); c.paint(); save(s, path)

def icons():
    res = 'android/app/src/main/res/'
    for name, k in dict(mdpi=1, hdpi=1.5, xhdpi=2, xxhdpi=3, xxxhdpi=4).items():
        save(picture(int(48*k), .74), f'{res}mipmap-{name}/ic_launcher.png')
        # Adaptive icons show only the middle two thirds.
        save(picture(int(108*k), .5, ground=False), f'{res}mipmap-{name}/ic_launcher_foreground.png')
    sets = os.path.join(ROOT, 'ios/Runner/Assets.xcassets')
    contents = os.path.join(sets, 'AppIcon.appiconset/Contents.json')
    if os.path.exists(contents):
        for i in json.load(open(contents))['images']:
            if 'filename' in i:
                px = round(float(i['size'].split('x')[0]) * int(i.get('scale', '1x')[0]))
                opaque(px, .74, 'ios/Runner/Assets.xcassets/AppIcon.appiconset/' + i['filename'])
    # The splash pictures come from the 3D room now: tool/scene3d.
    save(picture(512, .74), 'docs/store/icon-512.png')

RATE = 22050
def tone(f, ms, decay, wave_=(1, .3, .1)):
    t = np.arange(int(RATE * ms / 1000)) / RATE
    y = sum(a * np.sin(2 * math.pi * f * (i + 1) * t) for i, a in enumerate(wave_))
    return y * np.exp(-t * decay) * np.minimum(1, t * 400)
def knock(f, ms, decay, noise=.5, seed=1):
    t = np.arange(int(RATE * ms / 1000)) / RATE
    n = np.random.default_rng(seed).normal(size=len(t)); n = np.convolve(n, np.ones(6) / 6, 'same')
    return (np.sin(2 * math.pi * f * t * (1 - t)) + noise * n * np.exp(-t * decay)) * np.exp(-t * decay)
def mix(parts, ms):
    out = np.zeros(int(RATE * ms / 1000))
    for at, y in parts:
        i = int(RATE * at / 1000); y = y[:len(out) - i]; out[i:i + len(y)] += y
    return out
def sounds():
    made = dict(
        place=knock(210, 140, 38), step=knock(420, 70, 75, .3) * .6,
        capture=mix([(0, knock(130, 220, 20, .9)), (70, tone(330, 160, 18)), (140, tone(220, 240, 12))], 400),
        dice=mix([(a, knock(500 + 90 * i, 70, 60, 1, i) * (1 - i * .09)) for i, a in enumerate((0, 70, 135, 215, 310, 420))], 520),
        home=mix([(0, tone(587, 260, 11)), (110, tone(880, 380, 8))], 500),
        win=mix([(0, tone(523, 300, 8)), (130, tone(659, 300, 8)), (260, tone(784, 300, 8)), (390, tone(1047, 800, 4))], 1200),
        strike=mix([(0, knock(300, 90, 60, .5)), (0, tone(1500, 40, 120, (1, .4)) * .5)], 110),
        clack=mix([(0, tone(1850, 60, 95, (1, .5, .3))), (0, knock(700, 45, 110, .5, 4) * .7)], 75),
        cushion=knock(170, 110, 48, .35, 6),
        pocket=mix([(0, knock(240, 90, 40, .7, 7)), (75, knock(150, 170, 24, .6, 8)), (150, knock(330, 80, 50, .4, 9) * .5)], 330),
        lose=mix([(0, tone(392, 350, 7)), (190, tone(330, 350, 7)), (380, tone(262, 700, 5))], 1050),
    )
    os.makedirs(os.path.join(ROOT, 'assets/sounds'), exist_ok=True)
    for name, y in made.items():
        y = y / np.abs(y).max() * (.45 if name == 'step' else .8)
        with wave.open(os.path.join(ROOT, f'assets/sounds/{name}.wav'), 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes((y * 32767).astype('<i2').tobytes())

if __name__ == '__main__':
    # The icon and the opening pictures come from tool/scene3d now.
    sounds()

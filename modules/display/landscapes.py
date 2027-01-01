"""Render a small edition of deterministic, layered landscape prints at build time."""
from math import cos, sin
from pathlib import Path
from random import Random
import sys

from PIL import Image, ImageDraw, ImageColor

W, H = 3840, 2160
# Sky, horizon, light, distant peaks, middle ground, foreground, water.
PALETTES = {
    "blue-hour": "101838 897bb0 fff6d6 696399 303967 090f27 303e68",
    "copper-sun": "9d3c43 f7bc81 ffe8ae cb7555 842f3a 301931 a94c45",
    "glacier": "093a52 a2dacd eafff2 69a5aa 266276 062535 23677c",
    "saffron": "49345d e29771 ffd683 a45355 622d4b 211731 863d59",
}


def mix(a, b, ratio):
    return tuple(round(x + (y - x) * ratio) for x, y in zip(a, b))


def render(index, palette):
    rng = Random(1749 + index)
    sky, haze, light, far, mid, ink, sea = [ImageColor.getrgb("#"+c) for c in palette.split()]
    image = Image.new("RGB", (W, H))
    pen = ImageDraw.Draw(image)
    horizon = 1410
    sun = [2680, 1240, 2350, 1520][index]
    cy = [590, 815, 690, 740][index]
    radius = [143, 346, 206, 275][index]
    for y in range(H):
        color = mix(sky, haze, (y / horizon) ** 1.35) if y < horizon else mix(
            mix(haze, sea, 0.45), sea, ((y - horizon) / (H - horizon)) ** 0.65)
        pen.line((0, y, W, y), color)

    if index in (0, 2):
        for _ in range(560):
            x, y = rng.randrange(W), rng.randrange(780)
            r = rng.choice([1, 1, 1, 2, 3])
            pen.ellipse((x-r, y-r, x+r, y+r), mix(sky, light, rng.uniform(.2, .86)))
    pen.ellipse((sun-radius, cy-radius, sun+radius, cy+radius), light)
    for _ in range(50):
        x, y = rng.randrange(-500, W), rng.randrange(500, 1160)
        length = rng.randrange(100, 950)
        pen.polygon([(x, y), (x+length, y-5), (x+length//3, y+rng.randrange(3, 19))],
                    mix(haze, light, rng.random() * .4))

    def ridge(base, height, color, roughness, phase):
        offsets = [0.0] * W
        for step in (640, 320, 160, 80, 40, 20, 10, 5, 2):
            knots = [rng.uniform(-1, 1) for _ in range(W // step + 2)]
            for x in range(W):
                i, f = divmod(x, step)
                offsets[x] += (knots[i] + (knots[i+1]-knots[i])*f/step) * step ** .78
        points = []
        for x in range(W):
            wave = abs(sin((x-sun) / 1270 + phase))
            y = int(base - height * wave + roughness * offsets[x])
            points.append((x, y))
        pen.polygon(points + [(W, horizon), (0, horizon)], color)
        return points

    for layer in range(5):
        ridge(1100 + layer*70, 480 - layer*50, mix(far, mid, layer/4),
              [.82, .24, 1.14, .41][index], rng.uniform(-.55, .55))

    # Broken reflections stretch vertically below the sun.
    for _ in range(10500):
        y = rng.randrange(horizon, H)
        depth = (y-horizon)/(H-horizon)
        x = rng.randrange(W)
        length = rng.randrange(5, 38) * (1 + depth)
        color = mix(sea, haze, rng.random() * .55)
        if abs(x-sun) < abs(rng.gauss(0, 85 + 220*depth)):
            color = mix(haze, light, rng.random())
        pen.line((x, y, x+length, y), color, width=rng.randint(1, 4))

    def pine(x, y, h):
        pen.line((x, y, x, y-h), ink, width=max(1, h//45))
        for i in range(1, 18):
            tip = y-h + int(h*i/22)
            for side in (-1, 1):
                dx = side * int(h*i*rng.uniform(.004, .011))
                pen.polygon([(x, tip-h//10), (x+dx, tip+h//20), (x, tip)], ink)

    for side in (0, 1):
        length = 1480 if side == index % 2 else 860
        edge = [(abs(side*(W-1)-x), int(H-500*(1-x/length)**.8
                 + 36*cos(x/116) + 12*sin(x/32))) for x in range(length)]
        pen.polygon(edge + [(side*W, H)], ink)
        if index != 1:
            for x, y in edge[::5]:
                pine(x, y, int(rng.uniform(18, 250) * (1-abs(side*W-x)/length)**.6))
            if length > 1000:
                for x, h in [(260, 720), (440, 460), (660, 540)]:
                    pine(*edge[x], h)

    for _ in range(8):
        x, y = sun + rng.randrange(360, 820), cy + rng.randrange(-170, 90)
        span = rng.randrange(12, 38)
        pen.line((x-span, y-span//3, x, y, x+span, y-span//2), ink, width=4)
    return image


if __name__ == "__main__":
    for i, (name, palette) in enumerate(PALETTES.items()):
        render(i, palette).save(Path(sys.argv[1]) / (name + ".jpg"), quality=95)

"""Build the Threat Meter's soft screen-edge glow (Media key ThreatEdgeGlow).

One white strip whose opacity falls from the screen edge (left, x = 0) to
nothing (right) along a smooth curve, so the flash has no hard inner line.
Modules/ThreatMeter/Alerts.lua tints it with the flash color and turns it for
each edge; where two edges meet the strips blend into a rounded corner.

    python tools/build_threat_textures.py
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / 'PlayTheGameTools/Media/Textures/ThreatMeter'
WIDTH, HEIGHT = 256, 8


def opacity(t):
    # Smooth fall-off: full at the edge, flat (no visible line) where it ends.
    return (1 - t) ** 2.4


def build():
    DEST.mkdir(parents=True, exist_ok=True)
    strip = Image.new('RGBA', (WIDTH, HEIGHT))
    for x in range(WIDTH):
        alpha = round(255 * opacity(x / (WIDTH - 1)))
        for y in range(HEIGHT):
            strip.putpixel((x, y), (255, 255, 255, alpha))
    strip.save(DEST / 'EdgeGlow.tga', compression=None)
    print('PASS threat edge glow: EdgeGlow.tga')


if __name__ == '__main__':
    build()

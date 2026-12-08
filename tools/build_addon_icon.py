"""Build the AddOns-list icon from the guild logo (design/logo/ptg-logo.png).

The Forever AddOns list draws a TOC's `## IconTexture` at 20x20
(Blizzard_AddOnList/AddonList.lua); both TOCs point at the 64x64 uncompressed
RGBA TGA this writes to PlayTheGameTools/Media/Textures/AddonIcon.tga.

    python tools/build_addon_icon.py [path/to/full-size-logo.png]

With a path, the full-size logo is first saved as the 512x512 design source.
"""
from pathlib import Path
import sys

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'design/logo/ptg-logo.png'
TARGET = ROOT / 'PlayTheGameTools/Media/Textures/AddonIcon.tga'


def build(original=None):
    if original:
        SOURCE.parent.mkdir(parents=True, exist_ok=True)
        Image.open(original).convert('RGBA').resize((512, 512), Image.Resampling.LANCZOS).save(SOURCE, optimize=True)
    Image.open(SOURCE).convert('RGBA').resize((64, 64), Image.Resampling.LANCZOS).save(TARGET, compression=None)
    print(f'PASS {TARGET.relative_to(ROOT).as_posix()} (64x64 RGBA)')


if __name__ == '__main__':
    build(sys.argv[1] if len(sys.argv) > 1 else None)

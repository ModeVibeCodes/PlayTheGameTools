"""Convert the owner logo (design/mode/Logo.png) to the runtime RGBA TGA.

The settings window header draws it (Media key ModeLogo). The other Figma
sources in design/mode/ belonged to the retired mode interface theme and are
kept as design history only; nothing at runtime uses them.

    python tools/build_mode_textures.py
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / 'PlayTheGameTools/Media/Textures/Mode'


def build():
    DEST.mkdir(parents=True, exist_ok=True)
    logo = Image.open(ROOT / 'design/mode/Logo.png').convert('RGBA')
    logo.resize((128, 128), Image.Resampling.LANCZOS).save(DEST / 'Logo.tga', compression=None)
    print('PASS owner logo: Logo.tga')


if __name__ == '__main__':
    build()

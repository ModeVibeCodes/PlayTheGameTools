"""Bundled media: every catalogued texture ships, every shipped file is used,
the owner logo keeps its transparent silhouette and the fonts their licenses."""
from pathlib import Path
import re
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from build_release import payload

files, order, _ = payload()
media = {name: data for name, data in files.items() if name.startswith('Media/')}
lua = {name: files[name].decode('utf-8-sig') for name in order if name.endswith('.lua')}

# Shared/Media/Media.lua M.Textures: key -> file under Media/Textures/.
catalog = dict(re.findall(r'^\s+(\w+) = \{ file = "([^"]+)"', lua['Shared/Media/Media.lua'], re.M))
assert catalog, 'texture catalogue found'
for key, file in catalog.items():
    assert 'Media/Textures/' + file in media, f'{key} names a file that does not ship: {file}'

# Every shipped file is catalogued or loaded by its file name (QuickActions,
# SharedMedia and fonts are loaded by path; the AddOns-list icon by the TOC).
# Unused media only adds weight.
catalogued = {'Media/Textures/' + file for file in catalog.values()}
source = '\n'.join(lua.values())
toc = files['PlayTheGameTools.toc'].decode('utf-8-sig')
for name in media:
    file = name.rsplit('/', 1)[1]
    by_path = re.search(r'(?:\\\\|/|")' + re.escape(file) + '"', source)
    by_toc = name.replace('/', chr(92)) in toc
    assert name in catalogued or by_path or by_toc, f'shipped but never loaded: {name}'
assert 'Media/Textures/AddonIcon.tga' in media and 'AddonIcon.tga' in toc, 'the AddOns-list icon ships and the TOC names it'

logo = media['Media/Textures/Mode/Logo.tga']
header = struct.unpack('<BBBHHBHHHHBB', logo[:18])
assert header[2] == 2 and header[10] == 32 and header[8:10] == (128, 128), 'uncompressed 128x128 RGBA logo'
pixels = [tuple(logo[i:i + 4]) for i in range(18, 18 + 128 * 128 * 4, 4)]
assert pixels[0][3] == 0 and any(a > 200 for _, _, _, a in pixels), 'transparent owner logo'

for font, notice in (('JetBrainsMono-Regular.ttf', 'JetBrainsMono-OFL.txt'), ('Lato-Regular.ttf', 'Lato-OFL.txt')):
    assert media['Media/Fonts/' + font][:4] == b'\x00\x01\x00\x00', font + ' is TrueType'
    assert b'SIL OPEN FONT LICENSE' in files['LICENSES/' + notice], notice + ' ships with ' + font

print(f'PASS {len(media)} media files: {len(catalog)} catalogued textures ship, none unused, logo and font licenses')

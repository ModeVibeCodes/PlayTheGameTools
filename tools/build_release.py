"""Build the standalone Forever addon; never install or publish it."""
from pathlib import Path, PurePosixPath
import hashlib
import io
import re
import zipfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / 'PlayTheGameTools'
# The settings window: a load-on-demand addon that ships in the same zip.
OPTIONS = ROOT / 'PlayTheGameTools_Options'
DOCUMENTS = ('README.md', 'CHANGELOG.md', 'LICENSE', 'THIRD_PARTY_NOTICES.md', 'TESTING.md', 'LICENSES/GPL-3.0.txt', 'LICENSES/LGPL-2.1.txt', 'LICENSES/CallbackHandler-BSD.txt', 'LICENSES/JetBrainsMono-OFL.txt', 'LICENSES/Lato-OFL.txt')
MEDIA = {'.tga', '.blp', '.png', '.jpg', '.jpeg', '.ogg', '.mp3', '.wav', '.ttf', '.otf'}
NS = '{http://www.blizzard.com/wow/ui/}'
BACKSLASH = chr(92)
# The AddOns-list icon both TOCs name (Blizzard_AddOnList draws it at 20x20).
ICON_FILE = 'Media/Textures/AddonIcon.tga'
ICON_FIELD = '## IconTexture: Interface' + BACKSLASH + 'AddOns' + BACKSLASH + 'PlayTheGameTools' + BACKSLASH + ICON_FILE.replace('/', BACKSLASH)
# Each map pin template loads right after the Lua file that defines its mixin.
PIN_TEMPLATES = {'Modules/CityLabels/MapPins.xml': ('Modules/CityLabels/Map.lua', 'CityLabels')}


def ordinary(path):
    for p in (path, *path.parents):
        if p.exists() and (p.is_symlink() or getattr(p.lstat(), 'st_file_attributes', 0) & 0x400):
            raise ValueError(f'Refusing link/reparse point: {p}')


def source_path(name, base=ADDON):
    if BACKSLASH in name or ':' in name or any(ord(c) < 32 for c in name):
        raise ValueError(f'Unsafe path: {name}')
    if PurePosixPath(name).is_absolute() or any(p in ('', '.', '..') for p in name.split('/')):
        raise ValueError(f'Unsafe path: {name}')
    path = base / name
    ordinary(path)
    return path


def expand(entries, owner='TOC'):
    """TOC or manifest entries -> every file the client loads, in load order.

    A module manifest (Modules/<Name>/<Name>.xml) holds only <Script file=...>
    and <Include file=...> lines, with paths relative to the manifest. The map
    pin templates (PIN_TEMPLATES) are the only other XML files."""
    sequence = []
    for name in entries:
        if name.endswith('.lua'):
            sequence.append(name)
            continue
        if not name.endswith('.xml'):
            raise ValueError(f'Unsupported entry in {owner}: {name}')
        sequence.append(name)
        if name in PIN_TEMPLATES:
            continue
        root = ET.fromstring(source_path(name).read_bytes())
        folder = PurePosixPath(name).parent
        children = []
        for node in root:
            if (root.tag != NS + 'Ui' or node.tag not in (NS + 'Script', NS + 'Include')
                    or set(node.attrib) != {'file'} or len(node)):
                raise ValueError(f'A manifest may only list <Script file> and <Include file>: {name}')
            children.append((folder / node.attrib['file'].replace(BACKSLASH, '/')).as_posix())
        sequence += expand(children, name)
    return sequence


def payload():
    ordinary(ADDON)
    toc = (ADDON / 'PlayTheGameTools.toc').read_text(encoding='utf-8-sig')
    for field in ('## Interface: 16001', '## Title: Play The Game Tools',
                  '## X-PlayTheGameTools-Edition: Forever', '## SavedVariables: PTGToolsDB, ModeToolsDB', ICON_FIELD):
        if field not in toc.splitlines():
            raise ValueError(f'Missing Forever identity: {field}')
    if not (ADDON / ICON_FILE).is_file():
        raise ValueError(f'AddOns-list icon missing: {ICON_FILE}')
    entries = [s.strip().replace(BACKSLASH, '/') for s in toc.splitlines() if s.strip() and not s.lstrip().startswith('#')]
    sequence = expand(entries)
    order = [name for name in sequence if name.endswith('.lua')]
    xml = [name for name in sequence if name.endswith('.xml')]
    if (len(sequence) != len(set(sequence)) or order[0] != 'Shared/Runtime/Edition.lua'
            or order[-2:] != ['Shared/Runtime/Boot.lua', 'Shared/Runtime/ReleaseMetadata.lua']):
        raise ValueError('Invalid TOC order or duplicate entries')
    for xml_name, (mixin_file, prefix) in PIN_TEMPLATES.items():
        if sequence.count(xml_name) != 1 or mixin_file not in sequence or sequence.index(xml_name) != sequence.index(mixin_file) + 1:
            raise ValueError('Map pin template must follow its Lua mixin')
        template = ET.fromstring(source_path(xml_name).read_bytes())
        nodes = list(template)
        if (template.tag != NS + 'Ui' or len(nodes) != 1 or nodes[0].tag != NS + 'Frame'
                or nodes[0].attrib != {'name': f'PlayTheGameTools{prefix}MapPinTemplate', 'virtual': 'true',
                                       'enableMouse': 'true', 'mixin': f'PlayTheGameTools{prefix}MapPinMixin'}
                or len(nodes[0]) != 0):
            raise ValueError('Unexpected map pin template contents')
    actual_xml = {p.relative_to(ADDON).as_posix() for p in ADDON.rglob('*.xml')}
    binding_name = 'Bindings.xml'
    binding = ET.fromstring(source_path(binding_name).read_bytes())
    bindings = list(binding)
    # Quick Actions runs on key down and key up (hold-to-open uses keystate)
    # and carries the addon's Key Bindings header.
    if (binding.tag != 'Bindings' or len(bindings) != 1 or bindings[0].tag != 'Binding'
            or bindings[0].attrib != {'name': 'PTGTOOLS_QUICK_ACTIONS', 'category': 'ADDONS', 'header': 'PTGTOOLS', 'runOnUp': 'true'}
            or len(bindings[0]) or (bindings[0].text or '').strip() != 'PlayTheGameToolsQuickActionsBinding(keystate);'):
        raise ValueError('Unexpected Quick Actions binding definition')
    if actual_xml != {*xml, binding_name}:
        raise ValueError('XML source inventory differs from TOC')
    for name in order:
        if not re.fullmatch(r'(?:Libs|Shared|Modules)/.+\.lua', name):
            raise ValueError(f'Unsupported runtime source: {name}')
    files = {'PlayTheGameTools.toc': (ADDON / 'PlayTheGameTools.toc').read_bytes(), binding_name: source_path(binding_name).read_bytes()}
    files.update({name: source_path(name).read_bytes() for name in sequence})
    for path in (ADDON / 'Media').rglob('*'):
        ordinary(path)
        if path.is_file():
            if path.suffix.lower() not in MEDIA:
                raise ValueError(f'Non-runtime media: {path}')
            files[path.relative_to(ADDON).as_posix()] = path.read_bytes()
    actual_lua = {p.relative_to(ADDON).as_posix() for p in ADDON.rglob('*.lua')}
    if actual_lua != set(order):
        raise ValueError('Lua source inventory differs from TOC')
    for name in DOCUMENTS:
        files[name] = (ROOT / name).read_bytes()
    return files, order, toc


def options_payload():
    """The settings addon: (files, Lua load order, TOC text), paths relative to it."""
    ordinary(OPTIONS)
    toc = (OPTIONS / 'PlayTheGameTools_Options.toc').read_text(encoding='utf-8-sig')
    main_toc = (ADDON / 'PlayTheGameTools.toc').read_text(encoding='utf-8-sig')
    version = re.search(r'^## Version: (.+)$', main_toc, re.M)[1]
    lines = toc.splitlines()
    for field in ('## Interface: 16001', '## Title: PTG Options', ICON_FIELD, '## LoadOnDemand: 1',
                  '## Dependencies: PlayTheGameTools', '## Group: PlayTheGameTools',
                  '## X-PlayTheGameTools-Edition: Forever', '## Version: ' + version):
        if field not in lines:
            raise ValueError(f'Options TOC needs: {field}')
    if any(line.startswith('## SavedVariables') for line in lines):
        raise ValueError('The options addon keeps no data; settings are saved by the main addon')
    order = [s.strip().replace(BACKSLASH, '/') for s in lines if s.strip() and not s.lstrip().startswith('#')]
    if len(order) != len(set(order)) or order[0] != 'Framework/Bootstrap.lua':
        raise ValueError('Invalid options TOC order or duplicate entries')
    for name in order:
        if not re.fullmatch(r'(?:Framework|Modules)/.+\.lua', name):
            raise ValueError(f'Unsupported options source: {name}')
    actual = {p.relative_to(OPTIONS).as_posix() for p in OPTIONS.rglob('*') if p.is_file()}
    if actual != {*order, 'PlayTheGameTools_Options.toc'}:
        raise ValueError('Options file inventory differs from its TOC')
    files = {'PlayTheGameTools_Options.toc': (OPTIONS / 'PlayTheGameTools_Options.toc').read_bytes()}
    files.update({name: source_path(name, OPTIONS).read_bytes() for name in order})
    return files, order, toc


def archive_bytes(files, options_files):
    buffer = io.BytesIO()
    entries = [('PlayTheGameTools/' + n, d) for n, d in files.items()]
    entries += [('PlayTheGameTools_Options/' + n, d) for n, d in options_files.items()]
    with zipfile.ZipFile(buffer, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for name, data in sorted(entries):
            info = zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            archive.writestr(info, data, compresslevel=9)
    return buffer.getvalue()


def main():
    files, order, toc = payload()
    options_files, options_order, _ = options_payload()
    version = re.search(r'^## Version: ([A-Za-z0-9.+-]+)$', toc, re.M)
    if not version:
        raise ValueError('Missing valid version')
    target = ROOT / 'dist' / f'PlayTheGameTools-{version[1]}-forever.zip'
    ordinary(target)
    data = archive_bytes(files, options_files)
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        expected = {'PlayTheGameTools/' + n: d for n, d in files.items()}
        expected.update({'PlayTheGameTools_Options/' + n: d for n, d in options_files.items()})
        assert sorted(archive.namelist()) == sorted(expected)
        assert all(archive.read(n) == d for n, d in expected.items())
    if target.exists() and target.read_bytes() != data:
        raise ValueError('Different artifact already exists; preserve it or bump the version')
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(data)
    checksum = hashlib.sha256(data).hexdigest()
    target.with_suffix('.zip.sha256').write_text(f'{checksum}  {target.name}\n', encoding='ascii')
    print(f'PASS {len(order)} + {len(options_order)} Lua / {len(files) + len(options_files)} package files: {target.name}')
    print(f'SHA256 {checksum}')


if __name__ == '__main__':
    main()

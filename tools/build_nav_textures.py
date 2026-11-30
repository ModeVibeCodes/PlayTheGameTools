"""Build the settings sidebar's navigation textures (white art, tinted in game).

The group icons were drawn on a 20-unit grid with a 1.5-unit round stroke in the
sidebar design artifact. This script keeps their path data, writes each icon as
an SVG source under design/navigation/ and rasterizes it, 4x supersampled, to a
32x32 uncompressed RGBA TGA under PlayTheGameTools/Media/Textures/Navigation/.
It also draws the fold plus, the rounded branch corner and the on/off socket
(rim, well, gem, glint, glow). Every pixel is white; alpha carries the shape,
so the theme tints each texture with SetVertexColor. Needs Pillow only.

    python tools/build_nav_textures.py
"""
import math
import re
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / 'PlayTheGameTools/Media/Textures/Navigation'
SOURCE = ROOT / 'design/navigation'
SUPER = 4


def gear_path():
    cx = cy = 10.0
    ro, ri, n = 7.6, 5.9, 8
    points = []
    for i in range(n):
        a = i * 2 * math.pi / n
        w = 0.2
        gap = math.pi / n - w
        for t, r in ((a - w, ro), (a + w, ro), (a + w + gap * 0.35, ri), (a + 2 * math.pi / n - w - gap * 0.35, ri)):
            points.append('%.2f %.2f' % (cx + r * math.cos(t), cy + r * math.sin(t)))
    return 'M' + 'L'.join(points) + 'Z'


# name -> (paths, circles (cx, cy, r)) on the 20-unit grid.
ICONS = {
    'Home': (['M3.2 9.6 10 3.8l6.8 5.8', 'M5.3 8.2v8h3.4v-4.4h2.6v4.4h3.4v-8'], []),
    'Combat': (['M16.6 3.4h-2.4L6.9 10.7l2.4 2.4 7.3-7.3z', 'M5.5 10.8l3.7 3.7M7.3 12.7l-3.2 3.2',
                'M3.4 3.4h2.4l7.3 7.3-2.4 2.4-7.3-7.3z', 'M14.5 10.8l-3.7 3.7M12.7 12.7l3.2 3.2'],
               [(3.6, 16.4, 0.9), (16.4, 16.4, 0.9)]),
    'Buffs': (['M9.4 3.4c-2.6 0-4.5 2-4.5 4.7v2.8l-1.4 2.6h11.8l-1.4-2.6V8.1c0-2.7-1.9-4.7-4.5-4.7z',
               'M7.7 15.6a1.8 1.8 0 0 0 3.4 0', 'M16.2 2.2v3M14.7 3.7h3'], []),
    'Quest': (['M6.2 4.2h8.6a1.9 1.9 0 0 1 0 3.8h-1.3v6.4a2 2 0 0 1-2 2H4.9a1.9 1.9 0 0 1 0-3.8h1.3z',
               'M14.8 4.2a1.9 1.9 0 0 0-1.9 1.9V8', 'M8.7 8.4h2.6M8.7 11h2.6'], []),
    'Professions': (['M2.8 8.3h10.6c1.4 0 2.6-.7 3.2-1.8v3.4h-3.3l-1.6 2.2v1.3h1.6v2.4H6.8v-2.4h1.6v-1.3L6.6 10H4.6C3.6 10 2.8 9.3 2.8 8.3z',
                     'M10.6 5.6l3.3-3.3M12.6 2.6l1.6 1.6'], []),
    'Utility': (['M14.7 3.3a3.9 3.9 0 0 0-4.9 4.9l-6 6a1.7 1.7 0 0 0 2.4 2.4l6-6a3.9 3.9 0 0 0 4.9-4.9l-2.2 2.2-2.1-.5-.5-2.1z'], []),
    'Settings': ([gear_path()], [(10, 10, 2.4)]),
    'Search': (['m12.3 12.3 4.2 4.2'], [(8.5, 8.5, 5)]),
}

TOKEN = re.compile(r'[MmLlHhVvCcAaZz]|-?(?:\d+\.?\d*|\.\d+)')


def arc_points(x1, y1, rx, ry, phi, large, sweep, x2, y2, steps=24):
    """SVG endpoint arc to points (F.6.5 of the SVG spec), excluding the start."""
    if rx == 0 or ry == 0:
        return [(x2, y2)]
    phi = math.radians(phi)
    cos, sin = math.cos(phi), math.sin(phi)
    dx, dy = (x1 - x2) / 2, (y1 - y2) / 2
    x1p, y1p = cos * dx + sin * dy, -sin * dx + cos * dy
    rx, ry = abs(rx), abs(ry)
    scale = (x1p ** 2) / (rx ** 2) + (y1p ** 2) / (ry ** 2)
    if scale > 1:
        rx, ry = rx * math.sqrt(scale), ry * math.sqrt(scale)
    num = rx ** 2 * ry ** 2 - rx ** 2 * y1p ** 2 - ry ** 2 * x1p ** 2
    den = rx ** 2 * y1p ** 2 + ry ** 2 * x1p ** 2
    coef = math.sqrt(max(0, num / den)) if den else 0
    if large == sweep:
        coef = -coef
    cxp, cyp = coef * rx * y1p / ry, -coef * ry * x1p / rx
    cx = cos * cxp - sin * cyp + (x1 + x2) / 2
    cy = sin * cxp + cos * cyp + (y1 + y2) / 2

    def angle(ux, uy, vx, vy):
        a = math.atan2(ux * vy - uy * vx, ux * vx + uy * vy)
        return a
    t1 = angle(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
    dt = angle((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
    if not sweep and dt > 0:
        dt -= 2 * math.pi
    elif sweep and dt < 0:
        dt += 2 * math.pi
    out = []
    for i in range(1, steps + 1):
        t = t1 + dt * i / steps
        out.append((cx + rx * math.cos(t) * cos - ry * math.sin(t) * sin,
                    cy + rx * math.cos(t) * sin + ry * math.sin(t) * cos))
    return out


def parse(d):
    """Path data to a list of polylines (lists of points) on the 20-unit grid."""
    tokens = TOKEN.findall(d)
    lines, current = [], []
    x = y = sx = sy = 0.0
    i, cmd = 0, None

    def num():
        nonlocal i
        value = float(tokens[i])
        i += 1
        return value
    while i < len(tokens):
        if re.match(r'[A-Za-z]', tokens[i]):
            cmd = tokens[i]
            i += 1
        rel = cmd.islower()
        c = cmd.upper()
        if c == 'Z':
            current.append((sx, sy))
            x, y = sx, sy
            lines.append(current)
            current = []
            continue
        if c == 'M':
            nx, ny = num(), num()
            if rel:
                nx, ny = x + nx, y + ny
            if current:
                lines.append(current)
            current = [(nx, ny)]
            x, y, sx, sy = nx, ny, nx, ny
            cmd = 'l' if rel else 'L'
        elif c == 'L':
            nx, ny = num(), num()
            if rel:
                nx, ny = x + nx, y + ny
            current.append((nx, ny))
            x, y = nx, ny
        elif c == 'H':
            nx = num()
            x = x + nx if rel else nx
            current.append((x, y))
        elif c == 'V':
            ny = num()
            y = y + ny if rel else ny
            current.append((x, y))
        elif c == 'C':
            pts = [num() for _ in range(6)]
            if rel:
                pts = [pts[k] + (x if k % 2 == 0 else y) for k in range(6)]
            x1, y1, x2, y2, nx, ny = pts
            for s in range(1, 17):
                t = s / 16
                mt = 1 - t
                current.append((mt ** 3 * x + 3 * mt * mt * t * x1 + 3 * mt * t * t * x2 + t ** 3 * nx,
                                mt ** 3 * y + 3 * mt * mt * t * y1 + 3 * mt * t * t * y2 + t ** 3 * ny))
            x, y = nx, ny
        elif c == 'A':
            rx, ry, phi, large, sweep, nx, ny = (num() for _ in range(7))
            if rel:
                nx, ny = x + nx, y + ny
            current.extend(arc_points(x, y, rx, ry, phi, int(large), int(sweep), nx, ny))
            x, y = nx, ny
        else:
            raise ValueError('unsupported path command ' + cmd)
    if current:
        lines.append(current)
    return lines


def stroke(draw, points, width):
    r = width / 2
    for a, b in zip(points, points[1:]):
        draw.line([a, b], fill=255, width=max(1, round(width)))
    for px, py in points:
        draw.ellipse([px - r, py - r, px + r, py + r], fill=255)


def white(mask):
    image = Image.new('RGBA', mask.size, (255, 255, 255, 0))
    image.putalpha(mask)
    return image


def save(image, name):
    target = DEST / (name + '.tga')
    image.save(target, compression=None)
    assert Image.open(target).convert('RGBA').tobytes() == image.tobytes()
    print('PASS', target.relative_to(ROOT))


def icon(name, paths, circles, size=32):
    big = size * SUPER
    unit = big / 20
    mask = Image.new('L', (big, big), 0)
    draw = ImageDraw.Draw(mask)
    width = 1.5 * unit
    for d in paths:
        for line in parse(d):
            stroke(draw, [(px * unit, py * unit) for px, py in line], width)
    for cx, cy, r in circles:
        draw.ellipse([(cx - r) * unit, (cy - r) * unit, (cx + r) * unit, (cy + r) * unit], outline=255, width=round(width))
    save(white(mask.resize((size, size), Image.Resampling.LANCZOS)), 'Icon' + name)
    svg = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="none" stroke="#fff" '
           'stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">']
    svg += ['  <path d="%s"/>' % d for d in paths]
    svg += ['  <circle cx="%g" cy="%g" r="%g"/>' % c for c in circles]
    svg.append('</svg>\n')
    (SOURCE / (name + '.svg')).write_text('\n'.join(svg), encoding='utf-8')


def disc(size, radius, blur=0.0, ring=0.0):
    big = size * SUPER
    mask = Image.new('L', (big, big), 0)
    draw = ImageDraw.Draw(mask)
    c, r = big / 2, radius * SUPER
    if ring:
        draw.ellipse([c - r, c - r, c + r, c + r], outline=255, width=round(ring * SUPER))
    else:
        draw.ellipse([c - r, c - r, c + r, c + r], fill=255)
    if blur:
        mask = mask.filter(ImageFilter.GaussianBlur(blur * SUPER))
    return mask.resize((size, size), Image.Resampling.LANCZOS)


def build():
    DEST.mkdir(parents=True, exist_ok=True)
    SOURCE.mkdir(parents=True, exist_ok=True)
    for name, (paths, circles) in ICONS.items():
        icon(name, paths, circles)
    # Fold control: an 8-unit plus with 1.5-unit round bars, drawn 4x (32 px).
    big = 32 * SUPER
    mask = Image.new('L', (big, big), 0)
    draw = ImageDraw.Draw(mask)
    s = big / 8
    stroke(draw, [(0.75 * s, 4 * s), (7.25 * s, 4 * s)], 1.5 * s)
    stroke(draw, [(4 * s, 0.75 * s), (4 * s, 7.25 * s)], 1.5 * s)
    save(white(mask.resize((32, 32), Image.Resampling.LANCZOS)), 'Plus')
    # Rounded branch corner: a 7-unit box (4 px per unit). The 1-unit stroke
    # enters at the top along x = 0.5 and leaves on the right along y = 6.5,
    # meeting the 1-unit trunk and branch fills exactly.
    big = 28 * SUPER
    mask = Image.new('L', (big, big), 0)
    draw = ImageDraw.Draw(mask)
    u = big / 7
    pts = [(0.5 * u, 0)] + [(px * u, py * u) for px, py in arc_points(0.5, 0.5, 6, 6, 0, 0, 0, 6.5, 6.5, 32)] + [(7 * u, 6.5 * u)]
    pts.insert(1, (0.5 * u, 0.5 * u))
    stroke(draw, pts, u)
    save(white(mask.resize((28, 28), Image.Resampling.LANCZOS)), 'Corner')
    # Socket, 32 px for a 9-unit marker: rim ring, dark well, gem body with a
    # soft top-left light, a small glint and a soft glow.
    save(white(disc(32, 13.5, ring=2.4)), 'SocketRim')
    save(white(disc(32, 12.5)), 'SocketWell')
    big = 32 * SUPER
    body = Image.new('L', (big, big), 0)
    shade = ImageDraw.Draw(body)
    c, r = big / 2, 11.5 * SUPER
    for k in range(int(r), 0, -1):
        # Brighter toward the upper left, like light on a cut stone.
        level = 150 + int(105 * (1 - k / r))
        off = (r - k) * 0.25
        shade.ellipse([c - k - off, c - k - off, c + k - off, c + k - off], fill=level)
    edge = Image.new('L', (big, big), 0)
    ImageDraw.Draw(edge).ellipse([c - r, c - r, c + r, c + r], fill=255)
    gem = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    gem.putalpha(edge)
    rgb = Image.merge('RGB', (body, body, body))
    gem = Image.merge('RGBA', (*rgb.split(), edge)).resize((32, 32), Image.Resampling.LANCZOS)
    save(gem, 'Gem')
    glint = Image.new('L', (big, big), 0)
    ImageDraw.Draw(glint).ellipse([c - 7 * SUPER, c - 8 * SUPER, c - 2 * SUPER, c - 4 * SUPER], fill=255)
    save(white(glint.filter(ImageFilter.GaussianBlur(1.5 * SUPER)).resize((32, 32), Image.Resampling.LANCZOS)), 'GemGlint')
    save(white(disc(32, 11, blur=3.2)), 'GemGlow')


if __name__ == '__main__':
    build()

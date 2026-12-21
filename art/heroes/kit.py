"""Small drawing kit for the hero portraits: cel-shaded anime busts as SVG (canvas 600 x 750).

Shapes are written as point lists: (x, y) starts, (x, y, bulge) draws a curve to that point. Going clockwise,
a positive bulge swells outward (as a share of the segment's length).
"""
import math

W, H = 600, 750
_ids = [0]


def uid(prefix="i"):
    _ids[0] += 1
    return f"{prefix}{_ids[0]}"


def curve(pts, close=True):
    x, y = pts[0][:2]
    d = [f"M{x:.1f},{y:.1f}"]
    for p in pts[1:]:
        nx, ny = p[:2]
        b = p[2] if len(p) > 2 else 0
        if b:
            cx = (x + nx) / 2 + (ny - y) * b
            cy = (y + ny) / 2 - (nx - x) * b
            d.append(f"Q{cx:.1f},{cy:.1f} {nx:.1f},{ny:.1f}")
        else:
            d.append(f"L{nx:.1f},{ny:.1f}")
        x, y = nx, ny
    return " ".join(d) + (" Z" if close else "")


def path(d, fill="none", extra=""):
    if not isinstance(d, str):
        d = curve(d)
    return f'<path d="{d}" fill="{fill}" {extra}/>'


def line(d, color, w=3, extra=""):
    if not isinstance(d, str):
        d = curve(d, False)
    return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" {extra}/>'


def taper(x0, y0, x1, y1, b, w, color, extra=""):
    """A pen stroke that is thick in the middle and pointed at both ends."""
    n = math.hypot(x1 - x0, y1 - y0) or 1
    px, py = (y1 - y0), -(x1 - x0)
    mx, my = (x0 + x1) / 2 + px * b, (y0 + y1) / 2 + py * b
    ux, uy = px / n * w, py / n * w
    return (f'<path d="M{x0:.1f},{y0:.1f} Q{mx + ux:.1f},{my + uy:.1f} {x1:.1f},{y1:.1f} '
            f'Q{mx - ux:.1f},{my - uy:.1f} {x0:.1f},{y0:.1f} Z" fill="{color}" {extra}/>')


def cel(shapes, fill, ink, inside="", w=6):
    """Several shapes that read as one: common outline, flat fill, and everything in `inside` clipped to them."""
    ds = [s if isinstance(s, str) else curve(s) for s in shapes]
    cid = uid("c")
    out = "".join(f'<path d="{d}" fill="{ink}" stroke="{ink}" stroke-width="{w}" stroke-linejoin="round"/>' for d in ds)
    out += "".join(f'<path d="{d}" fill="{fill}"/>' for d in ds)
    if inside:
        out += f'<clipPath id="{cid}">' + "".join(f'<path d="{d}"/>' for d in ds) + "</clipPath>"
        out += f'<g clip-path="url(#{cid})">{inside}</g>'
    return out


def grad(stops, x1=0, y1=0, x2=0, y2=1, kind="linear", units="", extra=""):
    gid = uid("g")
    st = "".join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a}"/>' for o, c, a in [(s + (1,))[:3] for s in stops])
    if kind == "radial":
        return f'<radialGradient id="{gid}" {extra}>{st}</radialGradient>', f"url(#{gid})"
    return f'<linearGradient id="{gid}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" {units}>{st}</linearGradient>', f"url(#{gid})"


def g(content, tf="", extra=""):
    return f'<g transform="{tf}" {extra}>{content}</g>'


def ell(cx, cy, rx, ry, fill, extra=""):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="{fill}" {extra}/>'


def ell_path(cx, cy, rx, ry):
    return f"M{cx - rx},{cy} A{rx},{ry} 0 1 1 {cx + rx},{cy} A{rx},{ry} 0 1 1 {cx - rx},{cy} Z"


def fur_path(cx, cy, rx, ry, n=13):
    """A shaggy ellipse."""
    pts = []
    for k in range(n * 2):
        a, q = k * math.pi / n, 1.12 if k % 2 == 0 else .78
        pts.append((cx + math.cos(a) * rx * q, cy + math.sin(a) * ry * q))
    return curve(pts)


def sparkle(x, y, r, color="#fff", op=1):
    k = r * 0.14
    return (f'<path d="M{x},{y - r} Q{x + k},{y - k} {x + r},{y} Q{x + k},{y + k} {x},{y + r} '
            f'Q{x - k},{y + k} {x - r},{y} Q{x - k},{y - k} {x},{y - r} Z" fill="{color}" opacity="{op}"/>')


def eye(cx, cy, side, iris, dark, light, h1=30, h2=36, low=30, slant=0, gaze=(0, 0), lash=1.0, ink="#2a1a24",
        rx=17, ry=23, scale=1.0, squash=1.0, flick=1, crease=True):
    """One anime eye. side: -1 = left in the picture, 1 = right. h1 / h2: how high the lid arches (inner / outer)."""
    s = side
    X = lambda v: v * s
    scl = (f"M{X(-26)},6 C{X(-20)},{-h1} {X(14)},{-h2} {X(29)},{-2 + slant} "
           f"C{X(29)},14 {X(22)},{low - 3} {X(8)},{low} C{X(-6)},{low + 2} {X(-21)},{low - 7} {X(-26)},6 Z")
    cid = uid("e")
    gx, gy = gaze
    ix, iy = 1 * s + gx, 3 + gy
    gd, gu = grad([(0, dark), (0.45, iris), (1, light)])
    o = gd + f'<clipPath id="{cid}"><path d="{scl}"/></clipPath>'
    o += f'<path d="{scl}" fill="#fffdfb"/>'
    o += f'<g clip-path="url(#{cid})">'
    o += ell(ix, iy, rx + 1.8, ry + 1.8, dark) + ell(ix, iy, rx, ry, gu)
    o += ell(ix, iy + ry * 0.62, rx * 0.66, ry * 0.3, light, 'opacity="0.75"')
    o += ell(ix, iy + 1, rx * 0.42, ry * 0.46, dark)
    # the lid throws a soft shadow on the eyeball
    o += (f'<path d="M{X(-34)},{-h2 - 10} L{X(40)},{-h2 - 10} L{X(33)},{6 + slant} C{X(16)},{-h2 + 17} {X(-18)},{-h1 + 19} {X(-30)},13 Z" '
          f'fill="{dark}" opacity="0.32"/>')
    o += "</g>"
    o += ell(ix - 7, iy - 9, 6.6, 8, "#fff") + ell(ix + 7, iy + 10, 3.4, 4, "#fff", 'opacity="0.92"')
    t = 8 * lash
    o += (f'<path d="M{X(-30)},{10} C{X(-23)},{-h1 - 3} {X(12)},{-h2 - t} {X(30)},{-6 + slant} '
          f'L{X(30 + 10 * flick)},{-9 + slant - 4 * flick} C{X(34 + 2 * flick)},{2 + slant} {X(31)},{6 + slant} {X(28)},{8 + slant} '
          f'C{X(26)},{-1 + slant} {X(13)},{-h2 + 5} {X(-3)},{-(h1 + h2) / 2 * 0.62} C{X(-17)},{-h1 * 0.42} {X(-24)},2 {X(-30)},10 Z" fill="{ink}"/>')
    if lash > 1.1:
        o += taper(X(26), -12 + slant, X(43), -24 + slant, 0.1 * s, 3, ink)
        o += taper(X(20), -19 + slant, X(33), -34 + slant, 0.1 * s, 2.6, ink)
    o += taper(X(-9), low + 1.5, X(24), low - 9, -0.13 * s, 1.7, ink)
    if crease:
        o += taper(X(-16), -h1 * 0.78 - 9, X(27), -h2 * 0.5 - 13 + slant, 0.2 * s, 1.5, ink, 'opacity="0.55"')
    return g(o, f"translate({cx},{cy}) scale({scale * squash},{scale})")


def brow(x0, y0, x1, y1, b, w, color):
    return taper(x0, y0, x1, y1, b, w, color)


FACE = ("M{l},262 C{l1},335 {l2},374 {l3},408 C{c1},436 {c2},452 {c},453 C{c3},452 {c4},436 {r3},408 "
        "C{r2},374 {r1},335 {r},262 C{r},185 360,150 300,150 C240,150 {l},185 {l},262 Z")


def face_path(turn=0, jaw=0):
    c = 300 + turn * 1.2
    return FACE.format(l=205, l1=204, l2=211 + turn * .3, l3=239 + turn - jaw, c1=c - 34 - jaw, c2=c - 14, c=c, c3=c + 14, c4=c + 34 + jaw,
                       r3=361 + turn + jaw, r2=389 + turn * .3, r1=396, r=395)


def head(turn, bangs, skin="#ffe3d0", shade="#f2b5a0", ink="#5b2a2c", jaw=0, features="", blush=0.5, ears=True, light_side=-1):
    """Face with cel shading: shadow thrown by the bangs and on the side away from the light."""
    fp = face_path(turn, jaw)
    o = ""
    if ears:
        for s in (-1, 1):
            ex = 300 + s * 97
            o += cel([[(ex - s * 4, 305), (ex + s * 17, 303, 0.35 * s), (ex + s * 10, 345, 0.15 * s), (ex - s * 5, 362, 0.2 * s)]], skin, ink,
                     line([(ex + s * 11, 314), (ex + s * 1, 344, .25 * s)], shade, 6), 5)
    sh = "".join(path(b if isinstance(b, str) else curve(b), shade, 'transform="translate(5,15)"') for b in bangs)
    sx = 1 if light_side < 0 else -1
    side = f"M{300 + sx * 110},240 L{300 + sx * 80},290 C{300 + sx * 84},360 {300 + sx * 62 + turn},400 {300 + turn + sx * 14},440 L{300 + turn},470 L{300 + sx * 130},470 Z"
    ins = path(side, shade) + sh
    if blush:
        for s in (-1, 1):
            bx = 300 + turn * 1.6 + s * 62
            ins += ell(bx, 384, 25, 12, "#ff7d7d", f'opacity="{blush * 0.55}"')
            for k in (-9, 0, 9):
                ins += line([(bx + k + 3, 379), (bx + k - 3, 389)], "#e8505a", 2.4, f'opacity="{blush}"')
    o += cel([fp], skin, ink, ins, 5.5)
    return o + features


def nose(turn, ink="#b5655a"):
    x = 300 + turn * 2.1
    return taper(x - 2, 380, x + 5 + (turn < 0) * -10, 391, 0.1, 2.2, ink) + ell(x - 3, 377, 3, 4, "#fff", 'opacity="0.7"')


def neck(skin="#ffe3d0", shade="#f2b5a0", ink="#5b2a2c", w=44, bottom=560):
    return cel([[(300 - w, 400), (300 + w, 400), (300 + w, 480), (300 + w + 34, bottom, -.12), (300 - w - 34, bottom), (300 - w, 480, -.12)]],
               skin, ink, path([(230, 390), (370, 390), (372, 470), (300, 506, .22), (240, 462, .1)], shade), 5.5)


def svg(content):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">{content}</svg>')


def rays(cx, cy, n, color, op, r=700, width=0.5):
    o = ""
    for i in range(n):
        a = i * math.tau / n
        b = a + math.tau / n * width
        o += f'<path d="M{cx},{cy} L{cx + r * math.cos(a):.0f},{cy + r * math.sin(a):.0f} L{cx + r * math.cos(b):.0f},{cy + r * math.sin(b):.0f} Z"/>'
    return f'<g fill="{color}" opacity="{op}">{o}</g>'


def backdrop(top, bottom, glow, extra="", gy=0.42):
    a, b = grad([(0, top), (1, bottom)])
    c, d = grad([(0, glow, 0.95), (0.55, glow, 0.35), (1, glow, 0)], kind="radial", extra=f'cx="0.5" cy="{gy}" r="0.62"')
    return a + c + f'<rect width="{W}" height="{H}" fill="{b}"/><rect width="{W}" height="{H}" fill="{d}"/>' + extra

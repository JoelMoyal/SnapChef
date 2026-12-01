"""Generates SnapChef's icons, splash images and in-app logo from one source.

The logo is drawn here as vector shapes, so every size stays sharp. It
follows the brand sheet's app icon (a chef's hat with a camera lens and two
leaves on an orange gradient), cleaned up: one smooth hat outline, a lens
that reads as a camera, leaves that sprout from the hat and a soft shadow.
Run from the repository root after changing the logo or colors:

    python3 branding/generate.py

Needs Python 3 with Pillow (`pip3 install pillow`) and Google Chrome, which
renders the SVGs. It rewrites:

- branding/*.svg                       the logo sources, for design tools
- assets/branding/                     in-app logo (Flutter)
- ios/Runner/Assets.xcassets/          app icon and launch image
- android/app/src/main/res/            launcher icons and launch image
"""

import math
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

# Brand palette (brand sheet). The icon's background is a gradient around
# the primary orange.
PRIMARY = "#FF7A00"
SPLASH_BACKGROUND = "#F57326"  # middle of the icon gradient
ORANGE_TOP, ORANGE_MID, ORANGE_BOTTOM = "#FFA035", SPLASH_BACKGROUND, "#E2481C"
HAT_TOP, HAT_BOTTOM = "#FFFFFF", "#FFF4EA"  # a faint warm shade towards the band
SHADOW = "#A8300A"  # the hat's drop shadow, a deep orange
IRIS = "#8A2A05"  # darker glass inside the lens
# Each leaf is split along its midrib into a light and a dark half.
LEAF_A = ("#B5D86A", "#97C75A")
LEAF_B = ("#A6D263", "#8DC45A")

# --- Logo geometry -----------------------------------------------------------
# Units are pixels of the brand sheet's large app icon, an 876 px square
# whose top-left corner is at (19, 7).

CX = 441  # the hat's centre line

SIDE_PUFF = ((262, 422), 122)  # left one; the right one is its mirror image
MIDDLE_PUFF = ((441, 368), 162)
BODY_TOP, BODY_TOP_HALF_WIDTH = 430, 222
BODY_BOTTOM, BODY_BOTTOM_HALF_WIDTH = 700, 178  # where the sides would end
GAP_TOP = 611  # top of the curved gap between the body and the band
BAND_HALF_WIDTH, BAND_TOP, BAND_BOTTOM = 176, 636, 708
CURVE = 560  # radius of the gap and band curves
# Corner rounding where the puffs meet each other and the body, and at the
# body's bottom corners.
PUFF_FILLET, SIDE_FILLET, BOTTOM_FILLET = 16, 14, 16

LENS = ((441, 470), 84)
IRIS_RADIUS = 56
HIGHLIGHT = ((410, 441), 22)
# The viewfinder: four rounded corners around the lens.
FRAME_HALF_WIDTH, FRAME_TOP, FRAME_BOTTOM = 128, 352, 586
FRAME_ARM, FRAME_RADIUS, FRAME_STROKE = 44, 16, 26

# (base, tip, half-width, colours). The bases sit behind the right puff, so
# the leaves grow out of the hat.
LEAVES = [
    ((648, 306), (604, 162), 70, LEAF_A),
    ((656, 310), (780, 226), 58, LEAF_B),
]


# Small 2-D vector helpers; points are (x, y) tuples.
def add(a, b):
    return (a[0] + b[0], a[1] + b[1])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def scale(a, k):
    return (a[0] * k, a[1] * k)


def unit(a):
    length = math.hypot(*a)
    return (a[0] / length, a[1] / length)


def pt(p):
    return f"{p[0]:.1f},{p[1]:.1f}"


def circles_meet(p, r, q, s, pick):
    """The intersection of circles (p, r) and (q, s) chosen by `pick`."""
    d = math.hypot(*sub(q, p))
    a = (r * r - s * s + d * d) / (2 * d)
    h = math.sqrt(max(r * r - a * a, 0))
    u = unit(sub(q, p))
    base, perp = add(p, scale(u, a)), (-u[1], u[0])
    return pick([add(base, scale(perp, h)), add(base, scale(perp, -h))])


def line_meets_circle(a, b, p, r, pick):
    """The intersection of the line through a and b with circle (p, r)."""
    d, f = sub(b, a), sub(a, p)
    qa = d[0] ** 2 + d[1] ** 2
    qb = 2 * (f[0] * d[0] + f[1] * d[1])
    qc = f[0] ** 2 + f[1] ** 2 - r * r
    root = math.sqrt(qb * qb - 4 * qa * qc)
    return pick([add(a, scale(d, (-qb + sign * root) / (2 * qa))) for sign in (-1, 1)])


def fillet_circles(p, r, q, s, f, pick):
    """Where a circle of radius f, outside both circles, touches each: the
    rounded inner corner where two puffs meet."""
    c = circles_meet(p, r + f, q, s + f, pick)
    return add(p, scale(unit(sub(c, p)), r)), add(q, scale(unit(sub(c, q)), s))


def fillet_line_circle(a, b, normal, p, r, f, pick):
    """Where a circle of radius f, on the `normal` side of line a-b and
    outside circle (p, r), touches the line and the circle."""
    shifted = add(a, scale(normal, f)), add(b, scale(normal, f))
    c = line_meets_circle(*shifted, p, r + f, pick)
    return sub(c, scale(normal, f)), add(p, scale(unit(sub(c, p)), r))


def arc_y(x, top, r=CURVE):
    """y of a shallow arc that peaks at (CX, top) and dips towards the sides."""
    return top + r - math.sqrt(r * r - (x - CX) ** 2)


def hat_outline():
    """The hat's puffs and tapered body as one smooth outline, ending at the
    curved gap above the band."""
    (lc, pr), (mc, mr) = SIDE_PUFF, MIDDLE_PUFF
    rc = (2 * CX - lc[0], lc[1])
    left = (CX - BODY_TOP_HALF_WIDTH, BODY_TOP), (CX - BODY_BOTTOM_HALF_WIDTH, BODY_BOTTOM)
    right = (CX + BODY_TOP_HALF_WIDTH, BODY_TOP), (CX + BODY_BOTTOM_HALF_WIDTH, BODY_BOTTOM)
    (ax, ay), (bx, by) = left
    out_left = unit((-(by - ay), bx - ax))  # points away from the body
    out_right = (-out_left[0], out_left[1])
    gap = ((CX, GAP_TOP + CURVE), CURVE)

    lowest = lambda points: max(points, key=lambda p: p[1])
    highest = lambda points: min(points, key=lambda p: p[1])
    nearest = lambda x: lambda points: min(points, key=lambda p: abs(p[0] - x))

    side_l = fillet_line_circle(*left, out_left, lc, pr, SIDE_FILLET, lowest)
    side_r = fillet_line_circle(*right, out_right, rc, pr, SIDE_FILLET, lowest)
    top_l = fillet_circles(lc, pr, mc, mr, PUFF_FILLET, highest)
    top_r = fillet_circles(mc, mr, rc, pr, PUFF_FILLET, highest)
    # The bottom corners are outside the gap's circle and inside the body.
    bottom_l = fillet_line_circle(
        *left, scale(out_left, -1), *gap, BOTTOM_FILLET, nearest(bx)
    )
    bottom_r = fillet_line_circle(
        *right, scale(out_right, -1), *gap, BOTTOM_FILLET, nearest(2 * CX - bx)
    )

    def arc(r, end, sweep, centre=None, start=None):
        large = 0
        if centre:  # puffs can wrap more than halfway round
            t1 = math.atan2(start[1] - centre[1], start[0] - centre[0])
            t2 = math.atan2(end[1] - centre[1], end[0] - centre[0])
            large = int((t2 - t1) % (2 * math.pi) > math.pi)
        return f"A{r},{r} 0 {large} {sweep} {pt(end)}"

    return " ".join([
        f"M{pt(bottom_l[0])} L{pt(side_l[0])}",
        arc(SIDE_FILLET, side_l[1], 0),
        arc(pr, top_l[0], 1, lc, side_l[1]),
        arc(PUFF_FILLET, top_l[1], 0),
        arc(mr, top_r[0], 1, mc, top_l[1]),
        arc(PUFF_FILLET, top_r[1], 0),
        arc(pr, side_r[1], 1, rc, top_r[1]),
        arc(SIDE_FILLET, side_r[0], 0),
        f"L{pt(bottom_r[0])}",
        arc(BOTTOM_FILLET, bottom_r[1], 1),
        arc(CURVE, bottom_l[1], 0),
        arc(BOTTOM_FILLET, bottom_l[0], 1),
        "Z",
    ])


def band_path(inset):
    """The hat band, shrunk by `inset` so a round-joined stroke of twice
    that width gives it rounded corners."""
    xl, xr = CX - BAND_HALF_WIDTH + inset, CX + BAND_HALF_WIDTH - inset
    top, bottom = BAND_TOP + inset, BAND_BOTTOM - inset
    return (
        f"M{xl},{arc_y(xl, top):.1f} A{CURVE},{CURVE} 0 0 1 {xr},{arc_y(xr, top):.1f} "
        f"L{xr},{arc_y(xr, bottom):.1f} A{CURVE},{CURVE} 0 0 0 {xl},{arc_y(xl, bottom):.1f} Z"
    )


def frame_paths():
    """The viewfinder's four corners, as open paths to stroke."""
    x0, x1 = CX - FRAME_HALF_WIDTH, CX + FRAME_HALF_WIDTH
    y0, y1, arm, r = FRAME_TOP, FRAME_BOTTOM, FRAME_ARM, FRAME_RADIUS
    return [
        f"M{x0},{y0 + arm} V{y0 + r} Q{x0},{y0} {x0 + r},{y0} H{x0 + arm}",
        f"M{x1 - arm},{y0} H{x1 - r} Q{x1},{y0} {x1},{y0 + r} V{y0 + arm}",
        f"M{x0},{y1 - arm} V{y1 - r} Q{x0},{y1} {x0 + r},{y1} H{x0 + arm}",
        f"M{x1 - arm},{y1} H{x1 - r} Q{x1},{y1} {x1},{y1 - r} V{y1 - arm}",
    ]


def leaf_halves(base, tip, width):
    """A leaf as its two halves, split along a straight midrib."""
    (bx, by), (tx, ty) = base, tip
    mx, my = (bx + tx) / 2, (by + ty) / 2
    length = math.hypot(tx - bx, ty - by)
    px, py = -(ty - by) / length * width, (tx - bx) / length * width
    return (
        f"M{bx},{by} Q{mx + px:.1f},{my + py:.1f} {tx},{ty} Z",
        f"M{bx},{by} L{tx},{ty} Q{mx - px:.1f},{my - py:.1f} {bx},{by} Z",
    )


# Bounding box of the hat and leaves, without the shadow.
MARK_BOX = (139, 162, 780, 731)


def hat(mono=None):
    """The chef's hat with the camera lens, viewfinder and band gap cut out,
    so whatever is behind it shows through, plus the two leaves. `mono`
    draws everything in that one colour, without shading or shadow."""
    inset = 18
    fill = mono or "url(#hat)"
    frame = "".join(f'<path d="{d}"/>' for d in frame_paths())
    (lx, ly), lr = LENS
    (hx, hy), hr = HIGHLIGHT
    leaves = ""
    for base, tip, width, (light, dark) in LEAVES:
        first, second = leaf_halves(base, tip, width)
        leaves += f'<path d="{first}" fill="{mono or light}"/><path d="{second}" fill="{mono or dark}"/>'
    iris = "" if mono else f'<circle cx="{lx}" cy="{ly}" r="{IRIS_RADIUS}" fill="{IRIS}" fill-opacity="0.22"/>'
    shadow = "" if mono else ' filter="url(#lift)"'
    return f"""
  <mask id="cutouts" maskUnits="userSpaceOnUse" x="0" y="0" width="1000" height="1000">
    <rect width="1000" height="1000" fill="white"/>
    <circle cx="{lx}" cy="{ly}" r="{lr}" fill="black"/>
    <g fill="none" stroke="black" stroke-width="{FRAME_STROKE}" stroke-linecap="round">{frame}</g>
  </mask>
  <g{shadow}>
  {leaves}
  <g fill="{fill}" mask="url(#cutouts)">
    <path d="{hat_outline()}"/>
    <path d="{band_path(inset)}" stroke="{fill}" stroke-width="{2 * inset}" stroke-linejoin="round"/>
  </g>
  {iris}
  <circle cx="{hx}" cy="{hy}" r="{hr}" fill="{mono or HAT_TOP}"/>
  </g>"""


DEFS = f"""<defs>
  <linearGradient id="background" x1="0" y1="0" x2="0.18" y2="1">
    <stop offset="0" stop-color="{ORANGE_TOP}"/>
    <stop offset="0.5" stop-color="{ORANGE_MID}"/>
    <stop offset="1" stop-color="{ORANGE_BOTTOM}"/>
  </linearGradient>
  <radialGradient id="glow" cx="0.22" cy="0.08" r="0.75">
    <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.13"/>
    <stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/>
  </radialGradient>
  <linearGradient id="hat" x1="0" y1="210" x2="0" y2="720" gradientUnits="userSpaceOnUse">
    <stop offset="0" stop-color="{HAT_TOP}"/><stop offset="1" stop-color="{HAT_BOTTOM}"/>
  </linearGradient>
  <filter id="lift" x="-20%" y="-20%" width="140%" height="150%">
    <feDropShadow dx="0" dy="14" stdDeviation="16" flood-color="{SHADOW}" flood-opacity="0.32"/>
  </filter>
</defs>"""

SCALE = 1024 / 876


def svg(body):
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" '
        f'width="1024" height="1024">\n{DEFS}\n{body}\n</svg>\n'
    )


def background(corner_radius):
    rx = f' rx="{corner_radius}"' if corner_radius else ""
    return (
        f'<rect width="1024" height="1024"{rx} fill="url(#background)"/>\n'
        f'<rect width="1024" height="1024"{rx} fill="url(#glow)"/>'
    )


def icon(corner_radius):
    """The app icon: hat on the orange gradient, lit softly from the top left."""
    t = f"translate({-19 * SCALE:.3f},{-7 * SCALE:.3f}) scale({SCALE:.6f})"
    return svg(f'{background(corner_radius)}\n<g transform="{t}">{hat()}\n</g>')


def centered_mark(size, **hat_args):
    """The hat and leaves centred on a transparent canvas, `size` times the
    width they have in the app icon."""
    x0, y0, x1, y1 = MARK_BOX
    s = SCALE * size
    t = f"translate({512 - (x0 + x1) / 2 * s:.3f},{512 - (y0 + y1) / 2 * s:.3f}) scale({s:.6f})"
    return svg(f'<g transform="{t}">{hat(**hat_args)}\n</g>')


def mark_only():
    """The hat and leaves cropped tight, with room for the shadow, for the
    splash screen."""
    x0, y0, x1, y1 = MARK_BOX
    pad, shadow = 8, 40
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" '
        f'viewBox="{x0 - pad} {y0 - pad} {x1 - x0 + 2 * pad} {y1 - y0 + 2 * pad + shadow}">\n'
        f"{DEFS}\n{hat()}\n</svg>\n"
    )


# --- Rendering ---------------------------------------------------------------


def screenshot(html, png, width, height, scale=1.0):
    """Renders an HTML page to a PNG with headless Chrome. width and height
    are CSS pixels; the PNG is `scale` times larger."""
    png.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        page = Path(tmp) / "page.html"
        page.write_text(
            '<html><body style="margin:0;background:transparent;overflow:hidden">'
            f"{html}</body></html>"
        )
        subprocess.run(
            [
                CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                f"--force-device-scale-factor={scale}",
                "--default-background-color=00000000",
                f"--user-data-dir={tmp}/profile", "--allow-file-access-from-files",
                f"--window-size={width},{height}", f"--screenshot={png}",
                page.as_uri(),
            ],
            check=True, capture_output=True, timeout=120,
        )


def render(svg_file, png, size, opaque=False):
    screenshot(
        f'<img src="{svg_file.as_uri()}" style="display:block;width:{size}px;height:{size}px">',
        png, size, size,
    )
    if opaque:  # App Store icons must not have an alpha channel.
        Image.open(png).convert("RGB").save(png)


def splash_html(hat_svg):
    """Hat over the white wordmark, as on the brand sheet's splash screen."""
    return (
        '<div style="width:220px;height:200px;display:flex;flex-direction:column;'
        'align-items:center;justify-content:center;gap:14px">'
        f'<img src="{hat_svg.as_uri()}" style="width:150px">'
        '<div style="font:700 38px system-ui,BlinkMacSystemFont,sans-serif;'
        'color:white;letter-spacing:-0.5px">SnapChef</div></div>'
    )


def main():
    out = ROOT / "branding"
    sources = {
        "snapchef_icon.svg": icon(corner_radius=185),
        "app_icon.svg": icon(corner_radius=0),
        # Android adaptive icons only show the middle 72 of 108 dp; 0.92
        # keeps the leaf tips inside the safe circle.
        "android_foreground.svg": centered_mark(72 / 108 * 0.92),
        "android_monochrome.svg": centered_mark(72 / 108 * 0.92, mono="black"),
        "android_background.svg": svg('<rect width="1024" height="1024" fill="url(#background)"/>'),
        "snapchef_mark.svg": mark_only(),
    }
    for name, text in sources.items():
        (out / name).write_text(text)

    # Flutter: the logo shown in the app.
    render(out / "snapchef_icon.svg", ROOT / "assets/branding/snapchef_icon.png", 512)

    # iOS app icon. Sizes come from the icon set's Contents.json.
    ios_icons = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for png in sorted(ios_icons.glob("Icon-App-*.png")):
        points, scale = png.stem.removeprefix("Icon-App-").split("@")
        size = round(float(points.split("x")[0]) * int(scale.removesuffix("x")))
        render(out / "app_icon.svg", png, size, opaque=True)

    # iOS launch image.
    launch = ROOT / "ios/Runner/Assets.xcassets/LaunchImage.imageset"
    for scale, suffix in [(1, ""), (2, "@2x"), (3, "@3x")]:
        screenshot(splash_html(out / "snapchef_mark.svg"), launch / f"LaunchImage{suffix}.png", 220, 200, scale)

    # Android launcher icons and launch image.
    res = ROOT / "android/app/src/main/res"
    for density, scale in [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)]:
        mipmap = res / f"mipmap-{density}"
        render(out / "snapchef_icon.svg", mipmap / "ic_launcher.png", round(48 * scale))
        for layer in ["foreground", "background", "monochrome"]:
            render(out / f"android_{layer}.svg", mipmap / f"ic_launcher_{layer}.png", round(108 * scale))
        screenshot(
            splash_html(out / "snapchef_mark.svg"),
            res / f"drawable-{density}/splash_logo.png", 220, 200, scale,
        )


if __name__ == "__main__":
    main()

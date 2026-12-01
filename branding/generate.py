"""Generates SnapChef's icons, splash images and in-app logo from one source.

The logo is drawn here as vector shapes, traced from the brand sheet's app
icon, so every size stays sharp. Run from the repository root after changing
the logo or colors:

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
ORANGE_TOP, ORANGE_MID, ORANGE_BOTTOM = "#FD9A2B", SPLASH_BACKGROUND, "#DF4A1B"
HAT = "#FFFDFA"
LEAF_A = ("#B3D264", "#9CC95D")
LEAF_B = ("#9DCC60", "#86C257")

# --- Logo geometry -----------------------------------------------------------
# Units are pixels of the brand sheet's large app icon, an 876 px square
# whose top-left corner is at (19, 7).

CX = 441  # the hat's centre line


def arc_y(x, top, r=560):
    """y of a shallow arc that peaks at (CX, top) and dips towards the sides."""
    return top + r - math.sqrt(r * r - (x - CX) ** 2)


def body_path():
    """The hat's tapered body, ending at the curved gap above the band."""

    def half_width(y):
        return 196.5 - (y - 560) * 0.22

    top = 430

    def bottom_corner(sign):
        x = CX + sign * half_width(640)
        for _ in range(20):
            x = CX + sign * half_width(arc_y(x, 611))
        return x, arc_y(x, 611)

    (xr, yr), (xl, yl) = bottom_corner(1), bottom_corner(-1)
    return (
        f"M{CX - half_width(top):.1f},{top} L{CX + half_width(top):.1f},{top} "
        f"L{xr:.1f},{yr:.1f} A560,560 0 0 0 {xl:.1f},{yl:.1f} Z"
    )


def band_path(inset):
    """The hat band, shrunk by `inset` so a round-joined stroke of twice
    that width gives it rounded corners."""
    xl, xr = 268 + inset, 614 - inset
    top, bottom = 635 + inset, 706 - inset
    return (
        f"M{xl},{arc_y(xl, top):.1f} A560,560 0 0 1 {xr},{arc_y(xr, top):.1f} "
        f"L{xr},{arc_y(xr, bottom):.1f} A560,560 0 0 0 {xl},{arc_y(xl, bottom):.1f} Z"
    )


def leaf(base, tip, width):
    (bx, by), (tx, ty) = base, tip
    mx, my = (bx + tx) / 2, (by + ty) / 2
    length = math.hypot(tx - bx, ty - by)
    px, py = -(ty - by) / length * width, (tx - bx) / length * width
    return (
        f"M{bx},{by} Q{mx + px:.1f},{my + py:.1f} {tx},{ty} "
        f"Q{mx - px:.1f},{my - py:.1f} {bx},{by} Z"
    )


BRACKETS = [
    "M307.5,398 V363 Q307.5,349 321.5,349 H361",
    "M520,349 H559 Q573,349 573,363 V398",
    "M307.5,524 V558.5 Q307.5,572.5 321.5,572.5 H361",
    "M520,572.5 H559 Q573,572.5 573,558.5 V524",
]

# Bounding box of the hat and leaves.
MARK_BOX = (136, 151, 777, 724)


def hat(fill=HAT, leaf_fill=None):
    """The chef's hat with the camera lens, viewfinder and band gap cut out,
    so whatever is behind it shows through, plus the two leaves."""
    inset = 18
    brackets = "".join(f'<path d="{d}"/>' for d in BRACKETS)
    highlight = f'<circle cx="412" cy="442" r="21" fill="{fill}"/>'
    return f"""
  <mask id="cutouts" maskUnits="userSpaceOnUse" x="0" y="0" width="1000" height="1000">
    <rect width="1000" height="1000" fill="white"/>
    <circle cx="441" cy="468" r="81" fill="black"/>
    <g fill="none" stroke="black" stroke-width="24" stroke-linecap="round">{brackets}</g>
  </mask>
  <g fill="{fill}" mask="url(#cutouts)">
    <circle cx="262" cy="417" r="125.5"/>
    <circle cx="441" cy="372" r="165"/>
    <circle cx="620" cy="417" r="125.5"/>
    <path d="{body_path()}"/>
    <path d="{band_path(inset)}" stroke="{fill}" stroke-width="{2 * inset}" stroke-linejoin="round"/>
  </g>
  {highlight}
  <path d="{leaf((640, 279), (603, 151), 76)}" fill="{leaf_fill or 'url(#leafA)'}"/>
  <path d="{leaf((665, 285), (777, 218), 62)}" fill="{leaf_fill or 'url(#leafB)'}"/>"""


DEFS = f"""<defs>
  <linearGradient id="background" x1="0" y1="0" x2="0.18" y2="1">
    <stop offset="0" stop-color="{ORANGE_TOP}"/>
    <stop offset="0.5" stop-color="{ORANGE_MID}"/>
    <stop offset="1" stop-color="{ORANGE_BOTTOM}"/>
  </linearGradient>
  <linearGradient id="leafA" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="{LEAF_A[0]}"/><stop offset="1" stop-color="{LEAF_A[1]}"/>
  </linearGradient>
  <linearGradient id="leafB" x1="0" y1="0" x2="1" y2="0">
    <stop offset="0" stop-color="{LEAF_B[1]}"/><stop offset="1" stop-color="{LEAF_B[0]}"/>
  </linearGradient>
</defs>"""

SCALE = 1024 / 876


def svg(body):
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" '
        f'width="1024" height="1024">\n{DEFS}\n{body}\n</svg>\n'
    )


def icon(corner_radius):
    """The app icon: hat on the orange gradient, as on the brand sheet."""
    rx = f' rx="{corner_radius}"' if corner_radius else ""
    t = f"translate({-19 * SCALE:.3f},{-7 * SCALE:.3f}) scale({SCALE:.6f})"
    return svg(
        f'<rect width="1024" height="1024"{rx} fill="url(#background)"/>\n'
        f'<g transform="{t}">{hat()}\n</g>'
    )


def centered_mark(size, **hat_args):
    """The hat and leaves centred on a transparent canvas, `size` times the
    width they have in the app icon."""
    x0, y0, x1, y1 = MARK_BOX
    s = SCALE * size
    t = f"translate({512 - (x0 + x1) / 2 * s:.3f},{512 - (y0 + y1) / 2 * s:.3f}) scale({s:.6f})"
    return svg(f'<g transform="{t}">{hat(**hat_args)}\n</g>')


def mark_only():
    """The hat and leaves cropped tight, for the splash screen."""
    x0, y0, x1, y1 = MARK_BOX
    pad = 4
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" '
        f'viewBox="{x0 - pad} {y0 - pad} {x1 - x0 + 2 * pad} {y1 - y0 + 2 * pad}">\n'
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
        "android_monochrome.svg": centered_mark(72 / 108 * 0.92, fill="black", leaf_fill="black"),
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

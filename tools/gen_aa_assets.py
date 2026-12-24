"""Regenerate Midnight-Cyan's bitmap assets with true 8x supersampling.

Why this exists
---------------
The Forerunner 165 panel treats PNG alpha as a 1-bit mask: grayscale-alpha edge
pixels collapse to either opaque or transparent.  The previous generator ran
Floyd-Steinberg error diffusion on the alpha channel, which still leaves a
dithered, stair-stepped edge on every glyph and icon.

This script uses the same rendering method as the other FR165 watch faces:

* every shape is rendered at 8x and reduced with Lanczos;
* the anti-aliased coverage is baked into the RGB values of the few edge
  pixels that are opaque, blending each edge against the background under it;
* pixels outside the shape stay fully transparent, so the real background is
  never covered by a rectangle;
* larger flat areas keep their original flat palette / gradient.

The panel therefore receives a normal 8-bit-looking anti-aliased edge and only
ever sees alpha 0 or 255.

Run from the project root:
    python tools/gen_aa_assets.py
"""

from __future__ import annotations

import math
import os
import shutil
import subprocess
import sys
import tempfile
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT = os.path.join(ROOT, "resources", "drawables")
SRC = os.path.join(ROOT, "source")
SS = 8
LANCZOS = Image.Resampling.LANCZOS
THRESH = 0.28          # minimum coverage that becomes an opaque edge pixel
TINY_THRESH = 0.06     # 13px type needs faint edge pixels for smooth AA

# ---------------------------------------------------------------------------
#  Palette / background formula (mirrors FR165WatchView.bgAt and makebg.ps1)
# ---------------------------------------------------------------------------
CX = 195
CY = 195
BG_CX = 109.0
BG_CY = 70.0
BG_R = 426.0
VIG_PX = 34.0
VIG_A = 0.55

C_INK = (0xF2, 0xFA, 0xFC)
THEMES = [
    dict(
        name="0",
        label="Midnight Cyan",
        stops=(
            (0.00, (0x0D, 0x3A, 0x4E)),
            (0.32, (0x0A, 0x2C, 0x3E)),
            (0.68, (0x07, 0x14, 0x26)),
            (1.00, (0x02, 0x07, 0x0E)),
        ),
        accent=(0x7E, 0xE9, 0xF8),
        colon=(0x6C, 0xE6, 0xF5),
    ),
    dict(
        name="1",
        label="Sunset Amber",
        stops=(
            (0.00, (0x5A, 0x24, 0x38)),
            (0.32, (0x3D, 0x19, 0x2A)),
            (0.68, (0x1F, 0x0E, 0x1B)),
            (1.00, (0x0D, 0x07, 0x10)),
        ),
        accent=(0xFF, 0xB8, 0x6B),
        colon=(0xFF, 0xB8, 0x6B),
    ),
    dict(
        name="2",
        label="Aurora Green",
        stops=(
            (0.00, (0x12, 0x3F, 0x35)),
            (0.32, (0x0C, 0x2E, 0x29)),
            (0.68, (0x07, 0x1C, 0x1A)),
            (1.00, (0x03, 0x0B, 0x0B)),
        ),
        accent=(0x7E, 0xF7, 0xB0),
        colon=(0x7E, 0xF7, 0xB0),
    ),
]


def lerp(a, b, t):
    if t < 0.0:
        t = 0.0
    if t > 1.0:
        t = 1.0
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def radial(theme, d):
    t = d / BG_R
    if t > 1.0:
        t = 1.0
    stops = theme["stops"]
    if t <= 0.32:
        return lerp(stops[0][1], stops[1][1], t / 0.32)
    if t <= 0.68:
        return lerp(stops[1][1], stops[2][1], (t - 0.32) / 0.36)
    return lerp(stops[2][1], stops[3][1], (t - 0.68) / 0.32)


def bg_at(theme, x, y):
    """Runtime bgAt(): ideal radial colour + inset vignette."""
    dx = x - BG_CX
    dy = y - BG_CY
    c = radial(theme, math.hypot(dx, dy))
    edge = min(x, 389.0 - x, y, 389.0 - y)
    if edge < VIG_PX:
        f = edge / VIG_PX
        inner = 1.0 - f
        scale = 1.0 - VIG_A * inner * inner
        c = tuple(int(v * scale) for v in c)
    return c


def ink_over(bg, ink, a):
    return lerp(bg, ink, a)


def rgb_hex(c):
    return "#%02X%02X%02X" % c


# ---------------------------------------------------------------------------
#  Fonts / Chrome
# ---------------------------------------------------------------------------
FONT_DIR = r"C:\Windows\Fonts"
TINY_FONT = os.path.join(FONT_DIR, "segoeuib.ttf")
CHROME_CANDIDATES = [
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
]
CHROME = next((p for p in CHROME_CANDIDATES if os.path.exists(p)), None)
SCALE = 1.3369863
TMP = tempfile.mkdtemp(prefix="mc_aa_", dir=os.path.join(os.environ.get("TEMP", "."), "opencode"))
XML_ROWS = []
ASSET_IDS = {}         # array name -> nested list of resource ids (strings)
_uid = 0


def register(asset_id, filename, group_path):
    """Write a resource entry and remember its id under a nested array path."""
    XML_ROWS.append('    <bitmap id="%s" filename="%s" />' % (asset_id, filename))
    node = ASSET_IDS
    for key in group_path[:-1]:
        node = node.setdefault(key, {})
    node.setdefault(group_path[-1], []).append(asset_id)
    return asset_id


def add_flat(node, key, value):
    node[key] = value


# ---------------------------------------------------------------------------
#  Supersampled coverage helpers
# ---------------------------------------------------------------------------
def coverage_canvas(w, h):
    return Image.new("L", (w * SS, h * SS), 0)


def finish_cov(hi):
    return hi.resize((hi.width // SS, hi.height // SS), LANCZOS)


def cov_values(cov_img):
    """Return a flat list of 0..1 coverage floats for a target-size L image."""
    return [v / 255.0 for v in cov_img.get_flattened_data()] if hasattr(cov_img, "get_flattened_data") else [v / 255.0 for v in cov_img.getdata()]


def save_masked(width, height, cov, ink, bg_fn, asset_id, filename, group_path,
                ink_alpha=1.0, thresh=THRESH):
    """Bake supersampled coverage into opaque RGB edge pixels (alpha 0/255)."""
    px = bytearray()
    t = thresh
    ia = ink_alpha
    for iy in range(height):
        row = iy * width
        for ix in range(width):
            a = cov[row + ix]
            if a >= t:
                bg = bg_fn(ix, iy)
                f = a * ia
                if f > 1.0:
                    f = 1.0
                r = int(round(bg[0] + (ink[0] - bg[0]) * f))
                g = int(round(bg[1] + (ink[1] - bg[1]) * f))
                b = int(round(bg[2] + (ink[2] - bg[2]) * f))
                px += bytes((r, g, b, 255))
            else:
                px += b"\x00\x00\x00\x00"
    out = Image.frombytes("RGBA", (width, height), bytes(px))
    out.save(os.path.join(OUT, filename), "PNG", optimize=True)
    register(asset_id, filename, group_path)
    return asset_id


def save_solid_rgba(width, height, rgb_img, mask_cov, asset_id, filename, group_path,
                    thresh=THRESH):
    """Save a supersampled solid-colour image over transparent corners.

    rgb_img is already downsampled RGB (with edges blended over bg_ref);
    mask_cov is the matching downsampled coverage of the shape.
    """
    data = bytearray()
    for iy in range(height):
        for ix in range(width):
            if mask_cov[iy * width + ix] >= thresh:
                r, g, b = rgb_img.getpixel((ix, iy))
                data += bytes((r, g, b, 255))
            else:
                data += b"\x00\x00\x00\x00"
    Image.frombytes("RGBA", (width, height), bytes(data)).save(
        os.path.join(OUT, filename), "PNG", optimize=True)
    register(asset_id, filename, group_path)
    return asset_id


# ---------------------------------------------------------------------------
#  Headless Chrome strips (same CSS geometry as makeglyphs.ps1, 8x density)
# ---------------------------------------------------------------------------
def chrome_strip(chars, step_css, font_css, top_css, scale_x=1.0, width_css=None):
    global _uid
    if CHROME is None:
        raise RuntimeError("chrome.exe not found; needed for Chrome UI glyphs")
    n = len(chars)
    if width_css is None:
        width_css = int(math.ceil((10 + n * step_css) * SCALE)) + 20
    _uid += 1
    html_path = os.path.join(TMP, "strip_%03d.html" % _uid)
    png_path = os.path.join(TMP, "strip_%03d.png" % _uid)
    cells = []
    for i, ch in enumerate(chars):
        safe = ch.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
        cells.append('<div class="g" style="left:%gpx">%s</div>' % (10 + i * step_css, safe))
    html = (
        "<!DOCTYPE html><html><head><meta charset='utf-8'><style>"
        "*{margin:0;padding:0;box-sizing:border-box}"
        "html,body{background:#000;overflow:hidden;width:%dpx;height:120px}"
        ".wrap{position:absolute;left:0;top:0;width:%dpx;height:120px;"
        "transform:scale(%g);transform-origin:top left}"
        ".g{position:absolute;top:%gpx;font:%s;letter-spacing:-3px;color:#fff;"
        "line-height:1;white-space:nowrap;transform:scaleX(%g);transform-origin:left top}"
        "</style></head><body><div class='wrap'>%s</div></body></html>"
        % (width_css, width_css, SCALE, top_css, font_css, scale_x, "".join(cells))
    )
    with open(html_path, "w", encoding="utf-8") as fp:
        fp.write(html)
    url = "file:///" + html_path.replace("\\", "/")
    subprocess.run(
        [CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars",
         "--force-device-scale-factor=%d" % SS,
         "--window-size=%d,120" % width_css, "--screenshot=" + png_path, url],
        check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    im = Image.open(png_path).convert("L")
    im = im.resize((width_css, 120), LANCZOS)
    return im


def chrome_ink_top(im, pen_x, next_pen_x):
    px = im.load()
    w, h = im.size
    limit = min(w - 1, next_pen_x - 2)
    for y in range(h):
        for x in range(max(0, pen_x - 3), limit + 1):
            if px[x, y] > 8:
                return y
    raise RuntimeError("Chrome strip ink top not found")


def extract_glyph(im, pen_x, next_pen_x, base_y, cell_w, cell_h):
    """Same window/alignment as makeglyphs.ps1 Save-ChromeGlyph."""
    px = im.load()
    w, h = im.size
    limit = min(w - 1, next_pen_x - 2)
    min_x, max_x, min_y, max_y = 10 ** 9, -1, 10 ** 9, -1
    for y in range(h):
        for x in range(max(0, pen_x - 3), limit + 1):
            if px[x, y] > 8:
                if x < min_x: min_x = x
                if x > max_x: max_x = x
                if y < min_y: min_y = y
                if y > max_y: max_y = y
    if max_x < 0:
        raise RuntimeError("Chrome glyph window is blank")
    cov = [0.0] * (cell_w * cell_h)
    for y in range(min_y, max_y + 1):
        dy = 2 + (y - base_y)
        if dy < 0 or dy >= cell_h:
            continue
        for x in range(min_x, max_x + 1):
            dx = x - pen_x
            if dx < 0 or dx >= cell_w:
                continue
            v = px[x, y]
            if v > 0:
                if v / 255.0 > cov[dy * cell_w + dx]:
                    cov[dy * cell_w + dx] = v / 255.0
    return cov


def extract_run(im, pen_x, next_pen_x, cell_w=93, cell_h=58):
    """Same centring as makeglyphs.ps1 Save-ChromeRun."""
    px = im.load()
    w, h = im.size
    limit = min(w - 1, next_pen_x - 2)
    min_x, max_x, min_y, max_y = 10 ** 9, -1, 10 ** 9, -1
    for y in range(h):
        for x in range(max(0, pen_x - 3), limit + 1):
            if px[x, y] > 8:
                if x < min_x: min_x = x
                if x > max_x: max_x = x
                if y < min_y: min_y = y
                if y > max_y: max_y = y
    if max_x < 0:
        raise RuntimeError("Chrome clock run window is blank")
    ink_w = max_x - min_x + 1
    ink_h = max_y - min_y + 1
    if ink_w > cell_w - 2:
        raise RuntimeError("clock run ink %d too wide" % ink_w)
    if ink_h > cell_h:
        raise RuntimeError("clock run ink %d too tall" % ink_h)
    cov = [0.0] * (cell_w * cell_h)
    dx_base = (cell_w - ink_w) // 2
    dy_base = (cell_h - ink_h) // 2
    for y in range(min_y, max_y + 1):
        dy = dy_base + (y - min_y)
        for x in range(min_x, max_x + 1):
            dx = dx_base + (x - min_x)
            v = px[x, y]
            if v > 0:
                cov[dy * cell_w + dx] = max(cov[dy * cell_w + dx], v / 255.0)
    return cov


# ---------------------------------------------------------------------------
#  Text sets
# ---------------------------------------------------------------------------
GLYPH_CHARS = list("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789") + ["%", " ", ".", ",", "-", ":", "°"]
GLYPH_NAMES = list("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789") + ["Pct", "Space", "Dot", "Comma", "Dash", "Colon", "Deg"]
VAL_CHARS = list("0123456789") + [",", ".", "K", "-", "Y", "E", "S", "N", "O", "%"]
VAL_NAMES = list("0123456789") + ["Comma", "Dot", "K", "Dash", "Y", "E", "S", "N", "O", "Pct"]

CLOCK_X0 = 92
CLOCK_MIN_X = 205
CLOCK_Y0 = 117
CLOCK_W = 93
CLOCK_H = 58
CARD_XS = [111, 195, 279]
BATTERY_Y = 68
DATE_Y = 356
CARD_VALUE_Y = 263
VALUE_TOP = CARD_VALUE_Y - 2
CARD_FOOT_Y = 289
TINY_ADVANCE = 9
MINI_LANE_Y = 205
MINI_LEFT_X = 132
MINI_RIGHT_X = 258
MINI_CHIP_W = 74
CHIP_H = 18
CHIP_TOP = MINI_LANE_Y - 9
CARD_ICON_Y = 242
COLON_X = 187
COLON_Y = 128
COLON_W = 16
COLON_H = 36

# groups that become generated Monkey C arrays
G_CHIP_GLYPH = "GL_CHIP"
G_UNIT = "UNIT"
G_LG_BAT = "LG_BAT"
G_LG_DATE = "LG_DATE"
G_BAT_ICON = "BAT_ICON"
G_VAL = "VAL"
G_HOUR = "HOUR"
G_MIN = "MIN"
G_ICON = "CARD_ICON"
G_CARD_BAT = "CARD_BAT"
G_PULSE = "PULSE"
G_CHIP = "CHIP_BG"
G_COLON = "COLON"

UNIT_TEXTS = ["KM", "KCAL", "FLOORS", "MIN", "%", "°C"]

ASSET_IDS = {}
for _group in ("GL_CHIP", "UNIT", "LG_BAT", "LG_DATE", "BAT_ICON", "VAL", "HOUR",
               "MIN", "CARD_ICON", "CARD_BAT", "PULSE", "CHIP_BG", "COLON"):
    ASSET_IDS[_group] = {}


def chip_fill_color(theme, cx):
    return ink_over(bg_at(theme, cx, MINI_LANE_Y), C_INK, 0.10)


def chip_border_color(theme, cx):
    return ink_over(bg_at(theme, cx, MINI_LANE_Y), C_INK, 0.28)


def ch_glyph_cov(font, ch, cw, ch_h):
    """Render one 13px glyph into a cw x ch_h cell without clipping it.

    Pillow renders at 8x into a generous canvas; any glyph wider than the
    7 px ink budget (M, W, %) is squeezed horizontally rather than clipped,
    then the whole cell is reduced with Lanczos.  Vertical alignment comes
    from the shared anchor so every glyph keeps the same baseline.
    """
    if ch == " ":
        return [0.0] * (cw * ch_h)
    pad_x = 16
    hi_w = (cw + pad_x * 2) * SS
    hi_h = (ch_h + 8) * SS
    hi = Image.new("L", (hi_w, hi_h), 0)
    d = ImageDraw.Draw(hi)
    d.text((hi_w / 2.0, hi_h / 2.0), ch, font=font, fill=255, anchor="mm")
    bbox = hi.getbbox()
    if bbox is None:
        return [0.0] * (cw * ch_h)
    ink = hi.crop(bbox)
    max_w = int((cw - 1) * SS)       # keep at least 1 px margin in the cell
    max_h = int((ch_h - 1) * SS)
    if ink.width > max_w:
        ink = ink.resize((max_w, ink.height), LANCZOS)
    if ink.height > max_h:
        ink = ink.resize((ink.width, max_h), LANCZOS)
    cell = Image.new("L", (cw * SS, ch_h * SS), 0)
    cell_top = (hi_h - ch_h * SS) // 2
    px = (cw * SS - ink.width) // 2
    py = bbox[1] - cell_top
    cell.paste(ink, (px, py))
    return cov_values(finish_cov(cell))


def gen_tiny_glyphs():
    """8x12 tiny atlas for mini chips plus whole unit strips for card feet."""
    font_px = int(round(13.0 * SS))
    font = ImageFont.truetype(TINY_FONT, font_px)
    cw, ch_h = 8, 12
    covs = []
    for chchar in GLYPH_CHARS:
        covs.append(ch_glyph_cov(font, chchar, cw, ch_h))
    cov_by_char = dict(zip(GLYPH_CHARS, covs))

    for t_idx, theme in enumerate(THEMES):
        # chip context: glyph is drawn over the chip's flat 10% ink fill.
        chip_bg = chip_fill_color(theme, CX)
        for ch, name, cov in zip(GLYPH_CHARS, GLYPH_NAMES, covs):
            aid = "GlChip%s_%s" % (theme["name"], name)
            fn = aid.lower() + ".png"
            save_masked(cw, ch_h, cov, C_INK, lambda lx, ly, c=chip_bg: c,
                        aid, fn, (G_CHIP_GLYPH, "t%d" % t_idx),
                        thresh=TINY_THRESH)

        # Whole unit strings, baked at each card slot's exact foot position.
        # One strip per unit keeps spacing between letters smooth and avoids
        # any clipped 8 px cell around wide letters such as M in "KM".
        for slot, cc in enumerate(CARD_XS):
            for uit, text in enumerate(UNIT_TEXTS):
                n = len(text)
                total_w = n * TINY_ADVANCE - 1
                cov = [0.0] * (total_w * ch_h)
                for i, ch in enumerate(text):
                    g = cov_by_char[ch]
                    for gy in range(ch_h):
                        grow = gy * cw
                        drow = gy * total_w + i * TINY_ADVANCE
                        for gx in range(cw):
                            a = g[grow + gx]
                            if a > cov[drow + gx]:
                                cov[drow + gx] = a
                safe = text.replace("%", "Pct").replace("°", "Deg")
                aid = "Unit%s%d_%s" % (theme["name"], slot, safe)
                save_masked(
                    total_w, ch_h, cov, C_INK,
                    lambda lx, ly, tt=theme, cx0=cc, w=total_w:
                        bg_at(tt, cx0 - w / 2.0 + lx, CARD_FOOT_Y - 6 + ly),
                    aid, aid.lower() + ".png",
                    (G_UNIT, "t%d" % t_idx, "s%d" % slot),
                    thresh=TINY_THRESH)


def gen_large_glyphs():
    """Chrome 700 13px system-ui, 12x14 cells (% is 18x14)."""
    strip = chrome_strip(GLYPH_CHARS, 12, "700 13px system-ui", 8, scale_x=0.98)
    base_y = chrome_ink_top(strip, int(round(10 * SCALE)), int(round(22 * SCALE)))
    glyphs = []
    for i, chchar in enumerate(GLYPH_CHARS):
        pen_x = int(round((10 + i * 12) * SCALE))
        next_x = int(round((10 + (i + 1) * 12) * SCALE)) if i + 1 < len(GLYPH_CHARS) else strip.width
        cw = 18 if chchar == "%" else 12
        glyphs.append((chchar, cw, extract_glyph(strip, pen_x, next_x, base_y, cw, 14)))

    for t_idx, theme in enumerate(THEMES):
        for chchar, cw, cov in glyphs:
            baseName = GLYPH_NAMES[GLYPH_CHARS.index(chchar)]
            # Battery header text.
            aid = "LgBat%s_%s" % (theme["name"], baseName)
            save_masked(cw, 14, cov, C_INK,
                        lambda lx, ly, tt=theme, w=cw:
                            bg_at(tt, CX + lx - w / 2.0, BATTERY_Y - 7 + ly),
                        aid, aid.lower() + ".png", (G_LG_BAT, "t%d" % t_idx),
                        thresh=TINY_THRESH)
            # Date: drawn at y = DATE_Y - 7, blended at 90% ink like the face.
            aid = "LgDate%s_%s" % (theme["name"], baseName)
            save_masked(cw, 14, cov, C_INK,
                        lambda lx, ly, tt=theme, w=cw:
                            bg_at(tt, CX + lx - w / 2.0, DATE_Y - 7 + ly),
                        aid, aid.lower() + ".png", (G_LG_DATE, "t%d" % t_idx),
                        ink_alpha=0.90, thresh=TINY_THRESH)


def blit_cov(dst, dw, dh, src, sw, sh, ox, oy):
    for y in range(sh):
        ty = oy + y
        if ty < 0 or ty >= dh:
            continue
        for x in range(sw):
            tx = ox + x
            if tx < 0 or tx >= dw:
                continue
            a = src[y * sw + x]
            if a > dst[ty * dw + tx]:
                dst[ty * dw + tx] = a


def battery_icon_cov(fill):
    """20x12 icon coverage: 19 px battery body + terminal, live fill level."""
    hi = Image.new("L", (20 * SS, 12 * SS), 0)
    d = ImageDraw.Draw(hi)
    body = [SS, SS, 16 * SS - 1, 11 * SS - 1]
    d.rounded_rectangle(body, radius=3 * SS, outline=255, width=2 * SS)
    d.rectangle([16 * SS, int(2.5 * SS), 19 * SS - 1, int(8.5 * SS)],
                fill=255)
    if fill > 0:
        d.rectangle([2 * SS, 2 * SS, (2 + fill) * SS - 1, 9 * SS - 1],
                    fill=255)
    return cov_values(finish_cov(hi))


def gen_battery_icons():
    """Header battery icon at its three horizontal centres and fill levels.

    Icon x depends on the percentage's digit count: one digit -> 169,
    two -> 163, 100% -> 157; the fill is 12 * pct / 100 (0..12).
    """
    icon_xs = [CX - 26, CX - 32, CX - 38]
    for t_idx, theme in enumerate(THEMES):
        for pos, x0 in enumerate(icon_xs):
            for fill in range(13):
                cov = battery_icon_cov(fill)
                aid = "BatIco%s%d_%02d" % (theme["name"], pos, fill)
                save_masked(20, 12, cov, C_INK,
                            lambda lx, ly, tt=theme, xx=x0:
                                bg_at(tt, xx + lx, BATTERY_Y - 6 + ly),
                            aid, aid.lower() + ".png",
                            (G_BAT_ICON, "t%d" % t_idx, "p%d" % pos),
                            thresh=TINY_THRESH)


def gen_card_battery():
    """Live card battery gauge: 12 fill levels per theme and card slot."""
    for t_idx, theme in enumerate(THEMES):
        accent = theme["accent"]
        for slot, cx in enumerate(CARD_XS):
            sx, sy = cx - 12, CARD_ICON_Y - 12
            for fill in range(1, 12):
                hi = Image.new("L", (24 * SS, 24 * SS), 0)
                d = ImageDraw.Draw(hi)
                d.rounded_rectangle([4 * SS, 6 * SS, 19 * SS - 1,
                                     18 * SS - 1], radius=2 * SS, outline=255,
                                    width=SS)
                d.rectangle([19 * SS, 9 * SS, 21 * SS - 1,
                             15 * SS - 1], fill=255)
                d.rectangle([6 * SS, 8 * SS, (6 + fill) * SS - 1,
                             16 * SS - 1], fill=255)
                cov = cov_values(finish_cov(hi))
                aid = "CardBat%s%d_%02d" % (theme["name"], slot, fill)
                save_masked(24, 24, cov, accent,
                            lambda lx, ly, tt=theme, xx=sx, yy=sy:
                                bg_at(tt, xx + lx, yy + ly),
                            aid, aid.lower() + ".png",
                            (G_CARD_BAT, "t%d" % t_idx, "s%d" % slot),
                            thresh=TINY_THRESH)


def gen_value_glyphs():
    """Chrome 700 19px system-ui, 20x24 cells, one set per card column."""
    strip = chrome_strip(VAL_CHARS, 50, "700 19px system-ui", 20)
    base_y = chrome_ink_top(strip, int(round(10 * SCALE)), int(round(60 * SCALE)))
    glyphs = []
    for i, chchar in enumerate(VAL_CHARS):
        pen_x = int(round((10 + i * 50) * SCALE))
        next_x = int(round((10 + (i + 1) * 50) * SCALE)) if i + 1 < len(VAL_CHARS) else strip.width
        glyphs.append((VAL_NAMES[i], extract_glyph(strip, pen_x, next_x, base_y, 20, 24)))

    for t_idx, theme in enumerate(THEMES):
        per_slot = []
        for slot, cx in enumerate(CARD_XS):
            for name, cov in glyphs:
                aid = "Val%s%d_%s" % (theme["name"], slot, name)
                save_masked(20, 24, cov, C_INK,
                            lambda lx, ly, tt=theme, cc=cx: bg_at(tt, cc + lx - 10, VALUE_TOP + ly),
                            aid, aid.lower() + ".png", (G_VAL, "t%d" % t_idx, "s%d" % slot))
            per_slot.append(slot)
    # VAL nested ordering needs [theme][slot] leaves, already appended that way


def gen_clock_runs():
    """Chrome 800 57px system-ui whole-run sprites, one set per theme."""
    def make_runs(strings, prefix, group, origin_x):
        all_covs = []
        batch = 8
        for start in range(0, len(strings), batch):
            part = strings[start:start + batch]
            strip = chrome_strip(part, 140, "800 57px system-ui", 10)
            for j, text in enumerate(part):
                pen_x = int(round((10 + j * 140) * SCALE))
                next_x = (int(round((10 + (j + 1) * 140) * SCALE))
                          if j + 1 < len(part) else strip.width)
                all_covs.append((start + j, extract_run(strip, pen_x, next_x, CLOCK_W, CLOCK_H)))
        for t_idx, theme in enumerate(THEMES):
            for idx, cov in all_covs:
                aid = "%s%s_%s" % (prefix, theme["name"], strings[idx])
                aid = aid.replace(" ", "")
                save_masked(CLOCK_W, CLOCK_H, cov, C_INK,
                            lambda lx, ly, tt=theme, ox=origin_x: bg_at(tt, ox + lx, CLOCK_Y0 + ly),
                            aid, aid.lower() + ".png", (group, "t%d" % t_idx))

    hours = [str(h) for h in range(24)]
    minutes = ["%02d" % m for m in range(60)]
    make_runs(hours, "ClkH", G_HOUR, CLOCK_X0)
    make_runs(minutes, "ClkM", G_MIN, CLOCK_MIN_X)


# ---------------------------------------------------------------------------
#  Vector icons / pulse / chips / colon
# ---------------------------------------------------------------------------
def fill_circle_hi(d, ss, cx, cy, r, fill):
    d.ellipse([(cx - r) * ss, (cy - r) * ss, (cx + r) * ss, (cy + r) * ss], fill=fill)


def draw_heart_hi(d, ss, cx, cy, half_w, height, fill=255):
    """Two upper lobes + a pointed lower body, rendered as a continuous shape."""
    # lobe centres around the cleft; geometry scaled from the old vector heart
    lobe_r = half_w * 0.50
    lobe_x = half_w * 0.40
    lobe_y = cy - height * 0.16
    fill_circle_hi(d, ss, cx - lobe_x, lobe_y, lobe_r, fill)
    fill_circle_hi(d, ss, cx + lobe_x, lobe_y, lobe_r, fill)
    # lower body: rounded triangle from the lobe equator down to the point
    left = cx - half_w
    right = cx + half_w
    top = cy - height * 0.27
    tip = cy + height * 0.50
    def pt(x, y):
        return (x * ss, y * ss)
    # polygon covers the V between lobe centres and down to the point
    d.polygon([pt(cx - half_w * 0.92, cy - height * 0.08),
               pt(cx + half_w * 0.92, cy - height * 0.08),
               pt(cx + half_w * 0.74, cy + height * 0.18),
               pt(cx, tip),
               pt(cx - half_w * 0.74, cy + height * 0.18)], fill=fill)
    # smooth shoulder join to the tip
    fill_circle_hi(d, ss, cx - half_w * 0.40, cy + height * 0.13, half_w * 0.42, fill)
    fill_circle_hi(d, ss, cx + half_w * 0.40, cy + height * 0.13, half_w * 0.42, fill)


def render_icon_on_bg(theme, sx, sy, w, h, draw_rgb, draw_mask):
    """Render a fixed-position icon at (sx,sy) with 8x supersampling.

    Returns (rgb_downsampled, cov_downsampled).  The RGB canvas is painted over
    the ideal background so the Lanczos edge pixels already carry the correct
    blend; only pixels with coverage >= THRESH become opaque.
    """
    W, H = w * SS, h * SS
    base = Image.new("RGB", (W, H))
    bp = base.load()
    for y in range(H):
        syy = sy + (y + 0.5) / SS
        for x in range(W):
            sxx = sx + (x + 0.5) / SS
            bp[x, y] = bg_at(theme, sxx, syy)
    rgb = base.copy()
    dr = ImageDraw.Draw(rgb)
    mask = Image.new("L", (W, H), 0)
    dm = ImageDraw.Draw(mask)
    draw_rgb(dr, SS, base)
    draw_mask(dm, SS)
    return rgb.resize((w, h), LANCZOS), finish_cov(mask)


def save_fixed_icon(theme, sx, sy, w, h, draw_rgb, draw_mask, aid, group_path):
    rgb, cov = render_icon_on_bg(theme, sx, sy, w, h, draw_rgb, draw_mask)
    cov_list = cov_values(cov)
    save_solid_rgba(w, h, rgb, cov_list, aid, aid.lower() + ".png", group_path)


def gen_card_icons():
    """24x24 card icons, per theme / card slot / metric id 0..11."""
    # Metric constants in FR165WatchView: 0 steps, 1 dist, 2 hr, 3 cal,
    # 4 floors, 5 active, 6 battery, 7 app, 8 stress, 9 body battery,
    # 10 sleep score, 11 weather. The live battery card icon uses the
    # CARD_BAT fill sprites generated by gen_card_battery().
    for t_idx, theme in enumerate(THEMES):
        accent = theme["accent"]
        for slot, cx in enumerate(CARD_XS):
            sx, sy = cx - 12, CARD_ICON_Y - 12
            for metric in range(12):
                def mk_shape(metric):
                    def draw_rgb(dr, ss, base):
                        ocx, ocy = 12, 12
                        def fc(x, y, r, col):
                            dr.ellipse([(x - r) * ss, (y - r) * ss, (x + r) * ss, (y + r) * ss], fill=col)
                        def line(x0, y0, x1, y1, width, col):
                            dr.line([(x0 * ss, y0 * ss), (x1 * ss, y1 * ss)], fill=col, width=int(round(width * ss)))
                        def ring(x, y, r, width, col):
                            dr.ellipse([(x - r) * ss, (y - r) * ss, (x + r) * ss, (y + r) * ss], outline=col, width=int(round(width * ss)))
                        if metric == 0:      # steps: half-filled disc + outline
                            fc(ocx, ocy, 7, accent)
                            # erase top half back to the background sampled per subpixel
                            bp = base.load()
                            for yy in range(int((ocy - 8) * ss), int((ocy) * ss)):
                                for xx in range(int((ocx - 8) * ss), int((ocx + 8) * ss)):
                                    if 0 <= xx < base.width and 0 <= yy < base.height:
                                        dr.point((xx, yy), fill=bp[xx, yy])
                            ring(ocx, ocy, 7, 1, accent)
                        elif metric == 1:    # distance crosshair
                            ring(ocx, ocy, 7, 1, accent)
                            line(ocx - 8.5, ocy, ocx + 8.5, ocy, 1, accent)
                            line(ocx, ocy - 8.5, ocx, ocy + 8.5, 1, accent)
                            fc(ocx, ocy, 2, accent)
                        elif metric == 2:    # heart
                            draw_heart_hi(dr, ss, ocx, ocy, 8.5, 16.5, accent)
                        elif metric == 3:    # flame
                            fc(ocx, ocy + 2, 7, accent)
                            dr.rectangle([(ocx - 4) * ss, (ocy - 9) * ss, (ocx + 4) * ss, (ocy + 3) * ss], fill=accent)
                            inner = ink_over(bg_at(theme, cx, CARD_ICON_Y + 3), C_INK, 0.45)
                            fc(ocx, ocy + 3, 3, inner)
                        elif metric == 4:    # stairs
                            for i in range(3):
                                yy = ocy + 7 - i * 5
                                xx = ocx - 8 + i * 6
                                line(xx, yy, xx + 6, yy, 2, accent)
                                line(xx + 6, yy, xx + 6, yy - 5, 2, accent)
                        elif metric == 5:    # active minutes clock
                            ring(ocx, ocy, 8, 2, accent)
                            line(ocx, ocy, ocx, ocy - 5, 2, accent)
                            line(ocx, ocy, ocx + 4, ocy + 2, 2, accent)
                        elif metric == 6:    # static battery placeholder
                            dr.rounded_rectangle([(ocx - 8) * ss, (ocy - 6) * ss, (ocx + 7) * ss, (ocy + 6) * ss],
                                                 radius=2 * ss, outline=accent, width=ss)
                            dr.rectangle([(ocx + 7) * ss, (ocy - 3) * ss, (ocx + 9) * ss, (ocy + 3) * ss], fill=accent)
                            dr.rectangle([(ocx - 6) * ss, (ocy - 4) * ss, (ocx + 1) * ss, (ocy + 4) * ss], fill=accent)
                        elif metric == 7:    # app check device + dot
                            dr.rounded_rectangle([(ocx - 7) * ss, (ocy - 8) * ss, (ocx + 7) * ss, (ocy + 8) * ss],
                                                 radius=3 * ss, outline=accent, width=2 * ss)
                            fc(ocx, ocy + 6, 1.2, accent)
                        elif metric == 8:    # stress: lightning bolt
                            dr.polygon([(14 * ss, 3 * ss), (7 * ss, 13 * ss),
                                        (12 * ss, 13 * ss), (10 * ss, 21 * ss),
                                        (18 * ss, 10 * ss), (13 * ss, 10 * ss)],
                                       fill=accent)
                        elif metric == 9:    # body battery: battery + pulse
                            dr.rounded_rectangle([(4 * ss, 7 * ss), (19 * ss, 17 * ss)],
                                                 radius=2 * ss, outline=accent, width=ss)
                            dr.rectangle([(19 * ss, 10 * ss), (21 * ss, 14 * ss)], fill=accent)
                            dr.line([(6 * ss, 12 * ss), (9 * ss, 12 * ss),
                                     (10.5 * ss, 9.5 * ss), (12.5 * ss, 14.5 * ss),
                                     (14 * ss, 12 * ss), (17 * ss, 12 * ss)],
                                    fill=accent, width=int(round(1.5 * ss)), joint="curve")
                        elif metric == 10:   # sleep: crescent moon + star
                            fc(ocx - 1, ocy + 1, 8, accent)
                            bp = base.load()
                            ex, ey, er = ocx + 3, ocy - 3, 7
                            for yy in range(int((ey - er) * ss), int((ey + er) * ss)):
                                for xx in range(int((ex - er) * ss), int((ex + er) * ss)):
                                    if 0 <= xx < base.width and 0 <= yy < base.height:
                                        if ((xx / ss - ex) ** 2 + (yy / ss - ey) ** 2) <= er * er:
                                            dr.point((xx, yy), fill=bp[xx, yy])
                            fc(ocx + 7, ocy - 6, 1.3, accent)
                        elif metric == 11:   # weather: sun + cloud
                            wx, wy = 7.5, 7.5
                            fc(wx, wy, 3.2, accent)
                            for ang in range(0, 360, 45):
                                rad = math.radians(ang)
                                line(wx + 4.5 * math.cos(rad), wy + 4.5 * math.sin(rad),
                                     wx + 6.0 * math.cos(rad), wy + 6.0 * math.sin(rad),
                                     1.2, accent)
                            fc(11, 15.5, 3.5, accent)
                            fc(15, 13, 4.5, accent)
                            fc(18, 15.5, 3.2, accent)
                            dr.rectangle([(11 * ss, 15.5 * ss), (18 * ss, 19 * ss)], fill=accent)
                    return draw_rgb

                def draw_mask(dm, ss, metric=metric):
                    ocx, ocy = 12, 12
                    def fc(x, y, r, col=255):
                        dm.ellipse([(x - r) * ss, (y - r) * ss, (x + r) * ss, (y + r) * ss], fill=col)
                    def line(x0, y0, x1, y1, width, col=255):
                        dm.line([(x0 * ss, y0 * ss), (x1 * ss, y1 * ss)], fill=col, width=int(round(width * ss)))
                    def ring(x, y, r, width, col=255):
                        dm.ellipse([(x - r) * ss, (y - r) * ss, (x + r) * ss, (y + r) * ss], outline=col, width=int(round(width * ss)))
                    if metric == 0:
                        fc(ocx, ocy, 7)
                        dm.rectangle([(ocx - 8) * ss, (ocy - 8) * ss, (ocx + 8) * ss, ocy * ss], fill=0)
                        ring(ocx, ocy, 7, 1)
                    elif metric == 1:
                        ring(ocx, ocy, 7, 1)
                        line(ocx - 8.5, ocy, ocx + 8.5, ocy, 1)
                        line(ocx, ocy - 8.5, ocx, ocy + 8.5, 1)
                        fc(ocx, ocy, 2)
                    elif metric == 2:
                        draw_heart_hi(dm, ss, ocx, ocy, 8.5, 16.5, 255)
                    elif metric == 3:
                        fc(ocx, ocy + 2, 7)
                        dm.rectangle([(ocx - 4) * ss, (ocy - 9) * ss, (ocx + 4) * ss, (ocy + 3) * ss], fill=255)
                    elif metric == 4:
                        for i in range(3):
                            yy = ocy + 7 - i * 5
                            xx = ocx - 8 + i * 6
                            line(xx, yy, xx + 6, yy, 2)
                            line(xx + 6, yy, xx + 6, yy - 5, 2)
                    elif metric == 5:
                        ring(ocx, ocy, 8, 2)
                        line(ocx, ocy, ocx, ocy - 5, 2)
                        line(ocx, ocy, ocx + 4, ocy + 2, 2)
                    elif metric == 6:
                        dm.rounded_rectangle([(ocx - 8) * ss, (ocy - 6) * ss, (ocx + 7) * ss, (ocy + 6) * ss],
                                             radius=2 * ss, outline=255, width=ss)
                        dm.rectangle([(ocx + 7) * ss, (ocy - 3) * ss, (ocx + 9) * ss, (ocy + 3) * ss], fill=255)
                        dm.rectangle([(ocx - 6) * ss, (ocy - 4) * ss, (ocx + 1) * ss, (ocy + 4) * ss], fill=255)
                    elif metric == 7:
                        dm.rounded_rectangle([(ocx - 7) * ss, (ocy - 8) * ss, (ocx + 7) * ss, (ocy + 8) * ss],
                                             radius=3 * ss, outline=255, width=2 * ss)
                        fc(ocx, ocy + 6, 1.2)
                    elif metric == 8:
                        dm.polygon([(14 * ss, 3 * ss), (7 * ss, 13 * ss),
                                    (12 * ss, 13 * ss), (10 * ss, 21 * ss),
                                    (18 * ss, 10 * ss), (13 * ss, 10 * ss)], fill=255)
                    elif metric == 9:
                        dm.rounded_rectangle([(4 * ss, 7 * ss), (19 * ss, 17 * ss)],
                                             radius=2 * ss, outline=255, width=ss)
                        dm.rectangle([(19 * ss, 10 * ss), (21 * ss, 14 * ss)], fill=255)
                        dm.line([(6 * ss, 12 * ss), (9 * ss, 12 * ss),
                                 (10.5 * ss, 9.5 * ss), (12.5 * ss, 14.5 * ss),
                                 (14 * ss, 12 * ss), (17 * ss, 12 * ss)],
                                fill=255, width=int(round(1.5 * ss)), joint="curve")
                    elif metric == 10:
                        fc(ocx - 1, ocy + 1, 8)
                        ex, ey, er = ocx + 3, ocy - 3, 7
                        dm.ellipse([(ex - er) * ss, (ey - er) * ss,
                                    (ex + er) * ss, (ey + er) * ss], fill=0)
                        fc(ocx + 7, ocy - 6, 1.3)
                    elif metric == 11:
                        wx, wy = 7.5, 7.5
                        fc(wx, wy, 3.2)
                        for ang in range(0, 360, 45):
                            rad = math.radians(ang)
                            line(wx + 4.5 * math.cos(rad), wy + 4.5 * math.sin(rad),
                                 wx + 6.0 * math.cos(rad), wy + 6.0 * math.sin(rad), 1.2)
                        fc(11, 15.5, 3.5)
                        fc(15, 13, 4.5)
                        fc(18, 15.5, 3.2)
                        dm.rectangle([(11 * ss, 15.5 * ss), (18 * ss, 19 * ss)], fill=255)

                aid = "Ico%s%d_%d" % (theme["name"], slot, metric)
                save_fixed_icon(theme, sx, sy, 24, 24, mk_shape(metric), draw_mask,
                                aid, (G_ICON, "t%d" % t_idx, "s%d" % slot))


def gen_pulse_frames():
    """Four smooth heart frames for the mini lane: rest, contract, flare, settle."""
    scales = [(8.3, 16.4), (7.4, 14.6), (9.1, 18.0), (8.1, 16.0)]
    sx, sy = CX - 12, MINI_LANE_Y - 12
    for t_idx, theme in enumerate(THEMES):
        accent = theme["accent"]
        for frame, (hw, hh) in enumerate(scales):
            def draw_rgb(dr, ss, base, hw=hw, hh=hh, accent=accent):
                draw_heart_hi(dr, ss, 12, 12, hw, hh, accent)
            def draw_mask(dm, ss, hw=hw, hh=hh):
                draw_heart_hi(dm, ss, 12, 12, hw, hh, 255)
            aid = "Pulse%s_%d" % (theme["name"], frame)
            save_fixed_icon(theme, sx, sy, 24, 24, draw_rgb, draw_mask, aid,
                            (G_PULSE, "t%d" % t_idx))


def gen_chip_backgrounds():
    """Native rounded chips baked over the gradient at their fixed spots."""
    # chip geometry: x = cx - 37, y = 196, w=74, h=18, r=5
    for t_idx, theme in enumerate(THEMES):
        for side, cx in enumerate([MINI_LEFT_X, MINI_RIGHT_X]):
            sx, sy = cx - (MINI_CHIP_W // 2), CHIP_TOP
            fill_c = chip_fill_color(theme, cx)
            border_c = chip_border_color(theme, cx)

            def draw_rgb(dr, ss, base, fill_c=fill_c, border_c=border_c):
                dr.rounded_rectangle([0, 0, MINI_CHIP_W * ss - 1, CHIP_H * ss - 1],
                                     radius=5 * ss, fill=fill_c, outline=border_c, width=ss)

            def draw_mask(dm, ss):
                dm.rounded_rectangle([0, 0, MINI_CHIP_W * ss - 1, CHIP_H * ss - 1],
                                     radius=5 * ss, fill=255, outline=255, width=ss)

            # Own bg canvas: exact screen coords for the chip corners.
            W, H = MINI_CHIP_W * SS, CHIP_H * SS
            base = Image.new("RGB", (W, H))
            bp = base.load()
            for y in range(H):
                for x in range(W):
                    bp[x, y] = bg_at(theme, sx + (x + 0.5) / SS, sy + (y + 0.5) / SS)
            rgb = base.copy()
            dr = ImageDraw.Draw(rgb)
            draw_rgb(dr, SS, base)
            mask = Image.new("L", (W, H), 0)
            draw_mask(ImageDraw.Draw(mask), SS)
            rgb_s = rgb.resize((MINI_CHIP_W, CHIP_H), LANCZOS)
            cov_s = cov_values(finish_cov(mask))
            aid = "Chip%s_%s" % (theme["name"], "L" if side == 0 else "R")
            save_solid_rgba(MINI_CHIP_W, CHIP_H, rgb_s, cov_s, aid,
                            aid.lower() + ".png", (G_CHIP, "t%d" % t_idx))


def gen_colon():
    """Two colon dots (soft accent glow + solid core) at fixed clock centre."""
    for t_idx, theme in enumerate(THEMES):
        accent = theme["accent"]
        colon = theme["colon"]
        # dot cells: top-left 187,128; dots at local (8,7) and (8,29)
        sx, sy = COLON_X, COLON_Y

        def draw_rgb(dr, ss, base):
            for ly in (7, 29):
                base_bg = bg_at(theme, sx + 8, sy + ly)
                glow = ink_over(base_bg, accent, 0.24)
                dr.ellipse([(8 - 3) * ss, (ly - 3) * ss, (8 + 3) * ss, (ly + 3) * ss], fill=glow)
                dr.ellipse([(8 - 2) * ss, (ly - 2) * ss, (8 + 2) * ss, (ly + 2) * ss], fill=colon)

        def draw_mask(dm, ss):
            for ly in (7, 29):
                dm.ellipse([(8 - 3) * ss, (ly - 3) * ss, (8 + 3) * ss, (ly + 3) * ss], fill=255)

        aid = "Colon%s" % theme["name"]
        save_fixed_icon(theme, sx, sy, COLON_W, COLON_H, draw_rgb, draw_mask, aid,
                        (G_COLON, "t%d" % t_idx))


# ---------------------------------------------------------------------------
#  Emit XML + generated Monkey C source
# ---------------------------------------------------------------------------
def array_literal(node):
    if isinstance(node, dict):
        keys = sorted(node.keys(), key=lambda k: int(k[1:]) if k[1:].isdigit() else k)
        return "[" + ", ".join(array_literal(node[k]) for k in keys) + "]"
    return "[" + ", ".join("Rez.Drawables.%s" % i for i in node) + "]"


def write_assets():
    xml = ['<drawables>',
           '    <bitmap id="LauncherIcon" filename="launcher_icon.png" />',
           '    <!-- 390x390 ordered-dithered radial backgrounds (16-bit panel). -->',
           '    <bitmap id="BgRadial" filename="bg_radial.png" />',
           '    <bitmap id="BgRadialSunset" filename="bg_radial_sunset.png" />',
           '    <bitmap id="BgRadialAurora" filename="bg_radial_aurora.png" />',
           '    <!-- Generated anti-aliased assets: coverage is baked into RGB on',
           '         opaque edge pixels, binary alpha only. Regenerate with',
           '         tools/gen_aa_assets.py. -->']
    xml.extend(XML_ROWS)
    xml.append("</drawables>")
    with open(os.path.join(OUT, "drawables.xml"), "w", encoding="utf-8", newline="\n") as fp:
        fp.write("\n".join(xml) + "\n")

    lines = [
        "// Generated by tools/gen_aa_assets.py - do not edit by hand.",
        "// Arrays are indexed [theme][slot][metric/glyph/run].",
        "import Toybox.WatchUi;",
        "",
        "module MoAssets {",
    ]
    order = ["GL_CHIP", "UNIT", "LG_BAT", "LG_DATE", "BAT_ICON", "VAL", "HOUR",
             "MIN", "CARD_ICON", "CARD_BAT", "PULSE", "CHIP_BG", "COLON"]
    # Reorder lists held in dicts by key; for keys appended per-slot with
    # multiple leaf names, ASSET_IDS may be flat for the leaf group.  Build
    # nested structure deterministically from XML order (already generation
    # order) is easier: we stored nested dicts with "tN" / "sN" and leaf lists.
    for name in order:
        node = ASSET_IDS[name]
        lines.append("    public const %s = %s;" % (name, array_literal(node)))
    lines.append("}")
    lines.append("")
    with open(os.path.join(SRC, "MoAssets.mc"), "w", encoding="utf-8", newline="\n") as fp:
        fp.write("\n".join(lines))


def main():
    os.makedirs(OUT, exist_ok=True)
    keep = {"bg_radial.png", "bg_radial_sunset.png", "bg_radial_aurora.png", "launcher_icon.png"}
    for fn in os.listdir(OUT):
        if fn.endswith(".png") and fn not in keep:
            os.remove(os.path.join(OUT, fn))
    for fn in ("drawables.xml",):
        p = os.path.join(OUT, fn)
        if os.path.exists(p):
            os.remove(p)
    print("Generating tiny glyphs...")
    gen_tiny_glyphs()
    print("Generating large glyphs...")
    gen_large_glyphs()
    print("Generating battery icons...")
    gen_battery_icons()
    print("Generating card battery gauges...")
    gen_card_battery()
    print("Generating value glyphs...")
    gen_value_glyphs()
    print("Generating clock runs...")
    gen_clock_runs()
    print("Generating card icons...")
    gen_card_icons()
    print("Generating pulse frames...")
    gen_pulse_frames()
    print("Generating chip backgrounds...")
    gen_chip_backgrounds()
    print("Generating colon...")
    gen_colon()
    write_assets()
    shutil.rmtree(TMP, ignore_errors=True)
    print("Done: %d new drawables" % len(XML_ROWS))


if __name__ == "__main__":
    main()

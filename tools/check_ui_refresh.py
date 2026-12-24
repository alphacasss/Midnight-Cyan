"""Verify Midnight-Cyan's generated opaque RGB assets, runtime wiring and docs.

Run from the project root (or via tools/check-ui-refresh.ps1):
    python tools/check_ui_refresh.py
"""
from __future__ import annotations

import os
import re
import sys

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DRAW = os.path.join(ROOT, "resources", "drawables")


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as fp:
        return fp.read()


def get_body(text, name):
    start = text.find("function " + name)
    if start < 0:
        return ""
    brace = text.find("{", start)
    if brace < 0:
        return ""
    depth = 0
    for i in range(brace, len(text)):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                return text[start:i + 1]
    return ""


def need(cond, msg):
    if not cond:
        raise AssertionError(msg)


src = read("source/FR165WatchView.mc")
app = read("source/FR165WatchApp.mc")
settings = read("source/FR165Settings.mc")
gen = read("tools/gen_aa_assets.py")
xml = read("resources/drawables/drawables.xml")
readme = read("README.md")
manifest = read("manifest.xml")
mo = read("source/MoAssets.mc")
makeglyphs = read("tools/makeglyphs.ps1")
properties_xml = read("resources/settings/properties.xml")
settings_xml = read("resources/settings/settings.xml")
strings_xml = read("resources/strings/strings.xml")

# ---------------------------------------------------------------------------
# Build metadata and generator architecture
# ---------------------------------------------------------------------------
need('version="1.2.0"' in manifest, "manifest version is not 1.2.0")
need('id="ComplicationSubscriber"' in manifest,
     "manifest lacks ComplicationSubscriber for Body Battery / Sleep")
need("gen_aa_assets.py" in makeglyphs, "makeglyphs.ps1 no longer calls gen_aa_assets.py")
need(not os.path.exists(os.path.join(ROOT, "tools", "glyph-alpha.ps1")),
     "obsolete glyph-alpha.ps1 still present")
need("SS = 8" in gen, "generator supersampling is not 8x")
need("LANCZOS" in gen, "generator does not downsample with LANCZOS")
need("TINY_THRESH = 0.06" in gen, "tiny type threshold not 0.06")
need("def ch_glyph_cov" in gen, "tiny glyph fitter missing")
need("def gen_battery_icons" in gen, "battery header icon generator missing")
need("def gen_card_battery" in gen, "card battery gauge generator missing")
need("ClkH" in gen and "ClkM" in gen, "per-theme clock run generator missing")
need("800 57px system-ui" in gen, "clock run CSS font changed")
need("700 19px system-ui" in gen, "value glyph CSS font changed")
need("700 13px system-ui" in gen, "large glyph CSS font changed")
need("TINY_ADVANCE = 9" in gen, "tiny advance changed")

# ---------------------------------------------------------------------------
# Declared assets match PNG files on disk and all alpha is binary 0/255
# ---------------------------------------------------------------------------
declared = {}
for asset_id, filename in re.findall(r'<bitmap\s+id="([^"]+)"\s+filename="([^"]+)"\s*/>', xml):
    need(asset_id not in declared, "duplicate drawable id " + asset_id)
    declared[asset_id] = filename
pngs = sorted(f for f in os.listdir(DRAW) if f.lower().endswith(".png"))
need(len(pngs) == 1222, "expected 1222 PNGs, found %d" % len(pngs))
need(len(declared) == len(pngs), "drawables.xml count does not match PNG count")
need(set(declared.values()) == set(pngs), "drawables.xml and PNG files disagree")
need(not any(f.startswith(("glunit", "hdr")) for f in pngs),
     "obsolete GL_UNIT or HEADER sprites still on disk")
need(not re.search(r'id="(GlA|Gl0|H0|M00|GlUnit|Hdr)', xml),
     "obsolete atlas drawable still declared")

ALPHA_OK = (0, 255)
for fn in pngs:
    im = Image.open(os.path.join(DRAW, fn)).convert("RGBA")
    extrema = im.getchannel("A").getextrema()
    if extrema not in ((0, 255), (255, 255), (0, 0)):
        need(False, fn + " has partial alpha %r" % (extrema,))


def bbox(fn):
    im = Image.open(os.path.join(DRAW, fn)).convert("RGBA")
    return im.size, im.getchannel("A").getbbox(), im


# ---------------------------------------------------------------------------
# Backgrounds, pulses, clock runs
# ---------------------------------------------------------------------------
for fn, drawable in (("bg_radial.png", "BgRadial"),
                     ("bg_radial_sunset.png", "BgRadialSunset"),
                     ("bg_radial_aurora.png", "BgRadialAurora")):
    size, _, im = bbox(fn)
    need(size == (390, 390), fn + " is not 390x390")
    need(os.path.getsize(os.path.join(DRAW, fn)) > 10000, fn + " lost its dither")
    need('id="%s" filename="%s"' % (drawable, fn) in xml, fn + " not declared")

for theme, ink in ((0, (0x7E, 0xE9, 0xF8)),
                   (1, (0xFF, 0xB8, 0x6B)),
                   (2, (0x7E, 0xF7, 0xB0))):
    for frame in range(4):
        fn = "pulse%d_%d.png" % (theme, frame)
        size, box, im = bbox(fn)
        need(size == (24, 24) and box is not None, fn + " bad pulse cell")
        need(any(im.getpixel((x, y))[:3] == ink
                 for y in range(24) for x in range(24) if im.getpixel((x, y))[3]),
             fn + " missing theme ink")

for theme in range(3):
    for hour in range(24):
        fn = "clkh%d_%d.png" % (theme, hour)
        size, box, _ = bbox(fn)
        need(size == (93, 58), fn + " cell is not 93x58")
        need(box is not None and box[2] - box[0] >= 10 and box[3] - box[1] >= 53,
             fn + " ink is missing or too short")
    for minute in range(60):
        fn = "clkm%d_%02d.png" % (theme, minute)
        size, box, _ = bbox(fn)
        need(size == (93, 58), fn + " cell is not 93x58")
        need(box is not None and box[2] - box[0] >= 10 and box[3] - box[1] >= 53,
             fn + " ink is missing or too short")

# ---------------------------------------------------------------------------
# Full-string unit sprites, including the previously clipped KM / M glyph
# ---------------------------------------------------------------------------
UNIT_W = {"km": 17, "kcal": 35, "floors": 53, "min": 26, "pct": 8, "degc": 17}
for theme in range(3):
    for slot in range(3):
        for name, width in UNIT_W.items():
            fn = "unit%d%d_%s.png" % (theme, slot, name)
            size, box, _ = bbox(fn)
            need(size == (width, 12), fn + " changed from %dx12" % width)
            need(box is not None and box[2] - box[0] >= width - 2 and box[3] - box[1] >= 9,
                 fn + " ink is missing or squeezed away")
        fn = "unit%d%d_km.png" % (theme, slot)
        _, box, _ = bbox(fn)
        need(box[2] - box[0] >= 15 and box[3] - box[1] >= 9,
             fn + " KM no longer fills its full 17x12 strip")

for theme in range(3):
    for glyph in ("m", "w"):
        fn = "glchip%d_%s.png" % (theme, glyph)
        size, box, _ = bbox(fn)
        need(size == (8, 12), fn + " changed cell size")
        need(box is not None and box[2] - box[0] >= 6 and box[3] - box[1] >= 9,
             fn + " wide tiny glyph is clipped")

# New metric icons: stress, Body Battery, sleep score and weather.
for theme in range(3):
    for slot in range(3):
        for metric in range(8, 12):
            fn = "ico%d%d_%d.png" % (theme, slot, metric)
            size, box, _ = bbox(fn)
            need(size == (24, 24) and box is not None,
                 fn + " bad metric icon")

# ---------------------------------------------------------------------------
# Battery header icon, header label glyphs and card battery gauge sprites
# ---------------------------------------------------------------------------
for theme in range(3):
    for pos in range(3):
        counts = []
        for fill in range(13):
            fn = "batico%d%d_%02d.png" % (theme, pos, fill)
            size, box, im = bbox(fn)
            need(size == (20, 12), fn + " changed from 20x12")
            need(box is not None, fn + " is blank")
            counts.append(sum(1 for a in im.getchannel("A").get_flattened_data() if a))
        need(counts[12] > counts[0], "header battery fill does not grow with percentage")
        for glyph in ("0", "5", "pct", "a"):
            fn = "lgbat%d_%s.png" % (theme, glyph)
            size, box, _ = bbox(fn)
            need(size == ((18, 14) if glyph == "pct" else (12, 14)),
                 fn + " wrong battery label cell")
            need(box is not None, fn + " has no ink")

for theme in range(3):
    for slot in range(3):
        for fill in range(1, 12):
            fn = "cardbat%d%d_%02d.png" % (theme, slot, fill)
            size, box, _ = bbox(fn)
            need(size == (24, 24) and box is not None, fn + " bad gauge cell")
            need(box[0] >= 2 and box[1] >= 2 and box[2] <= 22 and box[3] <= 22,
                 fn + " gauge ink touches its cell edge")
        _, _, low = bbox("cardbat%d%d_01.png" % (theme, slot))
        _, _, high = bbox("cardbat%d%d_11.png" % (theme, slot))
        low_ink = sum(1 for a in low.getchannel("A").get_flattened_data() if a)
        high_ink = sum(1 for a in high.getchannel("A").get_flattened_data() if a)
        need(high_ink > low_ink, "card battery fill sprites do not grow")

# Value glyphs, date glyphs, chips, colon and pulse asset shapes.
for theme in range(3):
    for slot in range(3):
        for name in ("0", "pct", "k"):
            fn = "val%d%d_%s.png" % (theme, slot, name)
            size, box, _ = bbox(fn)
            need(size == (20, 24) and box is not None, fn + " bad value cell")
    for letter in ("a", "pct"):
        fn = "lgdate%d_%s.png" % (theme, letter)
        size, _, _ = bbox(fn)
        need(size == ((18, 14) if letter == "pct" else (12, 14)), fn + " bad date cell")
    for side in ("l", "r"):
        size, _, _ = bbox("chip%d_%s.png" % (theme, side))
        need(size == (74, 18), "chip background size changed")
    size, _, _ = bbox("colon%d.png" % theme)
    need(size == (16, 36), "colon sprite size changed")

# ---------------------------------------------------------------------------
# Generated MoAssets arrays and runtime wiring
# ---------------------------------------------------------------------------
for name in ("GL_CHIP", "UNIT", "LG_BAT", "LG_DATE", "BAT_ICON", "VAL", "HOUR",
             "MIN", "CARD_ICON", "CARD_BAT", "PULSE", "CHIP_BG", "COLON"):
    need(re.search(r"public const %s\s*=" % name, mo), "MoAssets.%s missing" % name)
need(not re.search(r"public const (HEADER|GL_UNIT)\s*=", mo),
     "obsolete MoAssets array still generated")
mo_refs = set(re.findall(r"Rez\.Drawables\.([A-Za-z0-9_]+)", mo))
need(len(mo_refs) == 1218, "MoAssets should reference 1218 generated drawables")
need(mo_refs <= set(declared), "MoAssets references an undeclared drawable")

need("MoAssets.UNIT[themeIndex()][slot][idx]" in src, "unit drawing does not use UNIT sprites")
draw_unit = get_body(src, "drawUnitText")
need("MoAssets.UNIT" in draw_unit and "TINY_ADVANCE" in draw_unit,
     "drawUnitText lost the full-string sprite path")
need("MoAssets.GL_UNIT" not in src, "source still references removed GL_UNIT")
need("MoAssets.HEADER" not in src, "source still references removed HEADER")
need("return \"KM\"" in src, "metricUnit no longer returns KM")

draw_header = get_body(src, "drawHeader")
need("MoAssets.BAT_ICON[themeIndex()][pos][fill]" in draw_header,
     "header battery icon sprite not drawn")
need("MoAssets.LG_BAT[themeIndex()]" in draw_header,
     "header battery label glyphs not drawn")
need("batteryPct = _battery.toNumber()" in draw_header,
     "header battery percent not truncated once")
need("batteryPct <= 20" in draw_header, "low battery rule threshold changed")
need("batteryPct < 0" in draw_header and "batteryPct > 100" in draw_header,
     "header battery clamp missing")

draw_card = get_body(src, "drawDataCard")
need("MoAssets.CARD_BAT[themeIndex()][slot][fill - 1]" in draw_card,
     "card battery gauge does not use CARD_BAT sprites")
need("drawCardBatteryIcon(dc, x, CARD_ICON_Y)" in draw_card,
     "card battery procedural fallback missing")
need(src.count("dc.drawText(") >= 1, "system font fallbacks removed")
need(src.count("FONT_XTINY") >= 2, "FONT_XTINY fallback removed")

# Core layout and behavior invariants retained from earlier reviews.
for needle, msg in (
    ("const CX = 195", "centre X changed"),
    ("const BATTERY_Y = 68", "battery Y changed"),
    ("const CARD_ICON_Y = 242", "card icon Y changed"),
    ("const CARD_VALUE_Y = 263", "card value Y changed"),
    ("const CARD_FOOT_Y = 289", "card foot Y changed"),
    ("const DATE_Y = 356", "date Y changed"),
    ("const CARD_LEFT_X = 111", "left card X changed"),
    ("const CARD_RIGHT_X = 279", "right card X changed"),
    ("const RUN_CELL_W = 93", "clock cell width changed"),
    ("const RUN_CELL_H = 58", "clock cell height changed"),
    ("BgRadialSunset", "Sunset background not loaded"),
    ("BgRadialAurora", "Aurora background not loaded"),
    ("BG_VIGNETTE_PX = 34", "vignette width missing"),
    ("BG_VIGNETTE_A = 0.55", "vignette strength missing"),
    ("const RING_A0 = 100", "ring HR lane changed"),
    ("const RING_B1 = 381", "ring battery lane changed"),
    ("for (var d = 0; d < 360; d += 30)", "12-tick index loop missing"),
    ("drawAodClock(dc);", "thin AOD clock missing"),
    ("startAnimationTimer();", "pulse animation timer not started"),
    ("_animTimer.stop();", "pulse timer not stopped on sleep/hide"),
    ("MoAssets.PULSE[themeIndex()][_animFrame]", "pulse uses theme frames"),
):
    need(needle in src, msg)

app_settings = get_body(app, "onSettingsChanged")
need("_view != null" in app_settings and "reloadSettings();" in app_settings
     and "WatchUi.requestUpdate();" in app_settings,
     "AppBase.onSettingsChanged theme sync wiring missing")
need("function reloadSettings() as Void" in src, "view reloadSettings missing")
app_get_settings = get_body(app, "getSettingsView")
need("new FR165DataMenu()" in app_get_settings
     and "new FR165DataMenuDelegate(menu)" in app_get_settings,
     "getSettingsView does not open the data menu directly")
need("FR165SettingsView" not in settings and "FR165SettingsDelegate" not in settings,
     "obsolete MENU landing screen still present")
sync_theme = get_body(src, "syncTheme")
need("_theme = fr165Theme();" in sync_theme,
     "syncTheme does not re-read the stored theme on redraw")

# ---------------------------------------------------------------------------
# 1.2.0: Properties settings, AOD clock, new metrics, goal ring and chart goal
# ---------------------------------------------------------------------------
on_update = get_body(src, "onUpdate")
need("drawAodClock(dc);" in on_update and "_sleeping" in on_update,
     "AOD branch does not draw the thin clock")
aod = get_body(src, "drawAodClock")
need("AOD_SEGMENTS" in src and "System.getClockTime()" in aod,
     "AOD clock is not a dim seven-segment time")
on_sleep = get_body(src, "onEnterSleep")
need("_animTimer.stop();" in on_sleep, "pulse timer not stopped on AOD entry")
need("import Toybox.Complications;" in src and "ComplicationSubscriber" in manifest,
     "native complication support missing")
need("COMPLICATION_TYPE_BODY_BATTERY" in src
     and "COMPLICATION_TYPE_STRESS" in src
     and "registerComplicationChangeCallback" in src
     and "onComplicationChanged" in src
     and "getBodyBatteryHistory" in src,
     "Body Battery / Stress complication and history wiring missing")
need("isSleepMode" in src, "sleep mode state not read")
need("import Toybox.Weather;" in src and "Weather.getCurrentConditions()" in src,
     "weather conditions not read")
need("mon.stressScore" in src and "mon.stepGoal" in src
     and "mon.floorsClimbedGoal" in src and "mon.activeMinutesWeekGoal" in src,
     "stress or user goals not read from ActivityMonitor")
need("drawGoalRing(dc);" in get_body(src, "drawOuterGauges")
     and "drawAccentRingBand" in src and "goalFor(" in src,
     "goal ring not drawn")
week_chart = get_body(src, "drawWeekChart")
need("goalFor(_chartMetric)" in week_chart and "scaleMax" in week_chart,
     "weekly chart lacks a goal line")
need("UNIT_TEXTS = [\"KM\", \"KCAL\", \"FLOORS\", \"MIN\", \"%\", \"°C\"]" in src,
     "weather degree-C unit missing")
for needle in ("METRIC_STRESS = 8", "METRIC_BODY_BATTERY = 9",
               "METRIC_SLEEP = 10", "METRIC_WEATHER = 11"):
    need(needle in settings, "new metric id missing: " + needle)
for name in ("Stress", "Body Battery", "Sleep", "Weather"):
    need(name in settings, "metric name missing: " + name)
for needle in ("import Toybox.Application.Properties;",
               "Properties.getValue(key)", "Properties.setValue(key, value)",
               "function fr165MigrateStorage()", "function fr165SetNumber("):
    need(needle in settings, "Properties settings wiring missing: " + needle)

prop_ids = set(re.findall(r'<property id="([^"]+)"', properties_xml))
expected_ids = {"dataCenter", "dataLeft", "dataRight", "dataChart",
                "showDateBottom", "colorTheme", "miniLeft", "miniRight", "appCheck"}
need(prop_ids == expected_ids, "properties.xml ids changed")
setting_keys = set(re.findall(r'propertyKey="@Properties\.([^"]+)"', settings_xml))
need(setting_keys == expected_ids, "settings.xml keys do not match properties.xml")
for key in expected_ids:
    need('SET_KEY_' in settings or key in settings, "setting key missing")
for string_id in ("CenterTitle", "LeftTitle", "RightTitle", "ChartTitle",
                  "DateTitle", "ThemeTitle", "MiniLeftTitle", "MiniRightTitle",
                  "AppTitle", "MetricStress", "MetricBodyBattery", "MetricSleep",
                  "MetricWeather"):
    need('id="%s"' % string_id in strings_xml, "strings.xml lacks " + string_id)

# Settings coverage for themes, mini slots, battery and app check.
for pattern, msg in (
    (r'SET_KEY_THEME\s*=\s*"colorTheme"', "theme setting key missing"),
    (r'SET_KEY_MINI_LEFT\s*=\s*"miniLeft"', "mini left setting key missing"),
    (r'SET_KEY_MINI_RIGHT\s*=\s*"miniRight"', "mini right setting key missing"),
    (r'SET_ID_THEME\s*=\s*6', "theme setting id missing"),
    (r'SET_ID_MINI_LEFT\s*=\s*7', "mini left setting id missing"),
    (r'SET_ID_MINI_RIGHT\s*=\s*8', "mini right setting id missing"),
    (r'SET_THEME_AURORA\s*=\s*2', "Aurora id missing"),
    (r'SET_KEY_APP\s*=\s*"appCheck"', "app check key missing"),
    (r'SET_ID_APP\s*=\s*9', "app check setting id missing"),
    (r'METRIC_BATTERY\s*=\s*6', "battery metric id missing"),
    (r'METRIC_APP\s*=\s*7', "app check metric id missing"),
    (r'MenuItem\("App check"', "app check menu row missing"),
    (r'METRIC_BATTERY', "battery option missing"),
    (r'METRIC_APP', "app check option missing"),
    (r'Readiness\+', "Readiness+ app check target missing"),
):
    need(re.search(pattern, settings), msg)
need("if (slot == SET_ID_LEFT)   { return METRIC_HR; }" in settings,
     "default left card changed")
need("if (slot == SET_ID_RIGHT)  { return METRIC_DIST; }" in settings,
     "default right card changed")
need("fr165MiniMetric(SET_KEY_MINI_LEFT, METRIC_FLOORS)" in src,
     "mini left default not floors")
need("fr165MiniMetric(SET_KEY_MINI_RIGHT, METRIC_ACTIVE)" in src,
     "mini right default not active minutes")

# ---------------------------------------------------------------------------
# Docs, previews and project layout
# ---------------------------------------------------------------------------
for needle, msg in (
    ("bg_radial.png", "README omits radial background asset"),
    ("radial", "README omits radial gradient"),
    ("conic ring", "README omits conic ring"),
    ("12 ticks", "README omits 12-tick index"),
    ("Aurora Green", "README omits Aurora Green"),
    ("App check", "README omits App check"),
    ("8x supersampling", "README omits 8x supersampling"),
    ("opaque RGB sprites", "README omits opaque RGB sprite architecture"),
    ("binary 0/255 alpha", "README omits binary alpha rule"),
    ("gen_aa_assets.py", "README omits asset generator"),
    ("1.2.0", "README omits current version"),
    ("Customize", "README omits on-watch Customize flow"),
    ("KM", "README omits full-string unit sprite note"),
    ("CARD_BAT", "README omits card battery sprites"),
    ("BAT_ICON", "README omits header battery icon sprites"),
    ("Garmin Connect", "README omits Garmin Connect settings"),
    ("properties.xml", "README omits properties.xml"),
    ("AOD", "README omits always-on clock"),
    ("Stress", "README omits Stress metric"),
    ("Body Battery", "README omits Body Battery metric"),
    ("Sleep mode", "README omits Sleep mode metric"),
    ("Weather", "README omits Weather metric"),
    ("goal ring", "README omits goal ring"),
    ("goal line", "README omits weekly goal line"),
):
    need(needle in readme, msg)
for stale in ("glyph-alpha.ps1", "error-diffused", "error diffusion",
              "Floyd–Steinberg", "bg_dither.png", "49-blit"):
    need(stale not in readme, "README still mentions old approach: " + stale)
need("64 MB" in readme, "README does not state the PRG filespace budget")
for fn in ("preview.png", "preview-sunset.png", "preview-aurora.png"):
    path = os.path.join(ROOT, "docs", fn)
    need(os.path.exists(path), "missing docs/" + fn)
    im = Image.open(path)
    need(im.size == (390, 390), "docs/%s is not 390x390" % fn)

print("UI refresh checks PASS")

import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.System;
import Toybox.Lang;
import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Time;
import Toybox.Timer;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;

// ---------------------------------------------------------------------------
//  Layout constants - Garmin Forerunner 165 / 165 Music (390 x 390 AMOLED)
// ---------------------------------------------------------------------------
const CX = 195;
const CY = 195;

const RING_RADIUS = 183;

// Mockup A's conic ring, in screen degrees (0 = 3 o'clock, clockwise):
// two lit lanes, dim remainder, and one transparent gap at the upper right.
const RING_A0 = 100;            // heart-rate lane start, lower left
const RING_A1 = 179;            // heart-rate lane end
const RING_GAP0 = 280;          // transparent gap start
const RING_GAP1 = 294;          // battery lane start, upper right
const RING_B1 = 381;            // battery lane end, wraps to 21

// Type sizes matter as much as positions: Mockup A's clock ink is 171x54 px and
// its date ink 54x9 px at 390. The old full-size clock/date overran the ring and
// each other even after the positions were remapped. See tools/makeglyphs.ps1.
const TIME_CY = 146;            // clock ink centre, Mockup A y119..172
const BATTERY_Y = 68;           // battery ink centre, Mockup A y63..73
const BAR_BASE_Y = 339;         // bars baseline, Mockup A 254/292 scaled to 390
const BAR_MAX_H = 56;           // Mockup A 42/292 scaled to 390
const DATE_Y = 356;             // date ink centre, Mockup A y352..360

// Side cards: a small icon, one big value, then a quiet foot row. The icons
// carry the meaning, so the cards need no "HR" / "DIST" / "BPM" captions.
const CARD_ICON_Y = 242;        // Mockup A icon ink y237..249 after scaling
const CARD_VALUE_Y = 263;       // Mockup A 197/292 scaled to 390
const CARD_FOOT_Y = 289;        // value ink ends at y280; foot ink starts at y284

// B1: pull the side cards inward so their icons clear the outer ring while the
// Mockup A type sizes and foot row stay untouched.
const CARD_LEFT_X = 111;
const CARD_RIGHT_X = 279;

// Mini lane sits in the open band between the clock and the card icons. The
// two chip centres leave 14 px gaps either side of the 24 px HR pulse.
const MINI_LANE_Y = 205;
const MINI_LEFT_X = 132;
const MINI_RIGHT_X = 258;
const MINI_CHIP_W = 74;

// Tiny alpha glyphs for the date, battery label and units. Mockup A's date is
// 54x9 px at 390; FONT_XTINY renders ~19 px here, so the built-in font cannot
// match. Regenerate the PNGs with tools/makeglyphs.ps1.
const TINY_ADVANCE = 9;
const GLYPH_CHARS = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J",
                     "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T",
                     "U", "V", "W", "X", "Y", "Z",
                     "0", "1", "2", "3", "4", "5", "6", "7", "8", "9",
                     "%", " ", ".", ",", "-", ":"];
const GLYPH_IDS = [Rez.Drawables.GlA, Rez.Drawables.GlB, Rez.Drawables.GlC,
                   Rez.Drawables.GlD, Rez.Drawables.GlE, Rez.Drawables.GlF,
                   Rez.Drawables.GlG, Rez.Drawables.GlH, Rez.Drawables.GlI,
                   Rez.Drawables.GlJ, Rez.Drawables.GlK, Rez.Drawables.GlL,
                   Rez.Drawables.GlM, Rez.Drawables.GlN, Rez.Drawables.GlO,
                   Rez.Drawables.GlP, Rez.Drawables.GlQ, Rez.Drawables.GlR,
                   Rez.Drawables.GlS, Rez.Drawables.GlT, Rez.Drawables.GlU,
                   Rez.Drawables.GlV, Rez.Drawables.GlW, Rez.Drawables.GlX,
                   Rez.Drawables.GlY, Rez.Drawables.GlZ,
                   Rez.Drawables.Gl0, Rez.Drawables.Gl1, Rez.Drawables.Gl2,
                   Rez.Drawables.Gl3, Rez.Drawables.Gl4, Rez.Drawables.Gl5,
                   Rez.Drawables.Gl6, Rez.Drawables.Gl7, Rez.Drawables.Gl8,
                   Rez.Drawables.Gl9, Rez.Drawables.GlPct,
                   Rez.Drawables.GlSpace, Rez.Drawables.GlDot,
                   Rez.Drawables.GlComma, Rez.Drawables.GlDash,
                   Rez.Drawables.GlColon];

// A second, larger atlas for the two pieces of type the wearer asked to make
// easier to read: the battery percentage and the bottom date. Same characters
// and Chrome raster as GLYPH_IDS, but 12x14 cells on a 12 px advance. '%' is
// the one exception: both reference atlases give it a wider xadvance, so it
// uses an 18x14 cell on LARGE_PCT_ADV to avoid clipping its 15 px source ink.
const LARGE_ADVANCE = 12;
const LARGE_PCT_ADV = 18;
const LARGE_GLYPH_IDS = [
    Rez.Drawables.LgA, Rez.Drawables.LgB, Rez.Drawables.LgC,
    Rez.Drawables.LgD, Rez.Drawables.LgE, Rez.Drawables.LgF,
    Rez.Drawables.LgG, Rez.Drawables.LgH, Rez.Drawables.LgI,
    Rez.Drawables.LgJ, Rez.Drawables.LgK, Rez.Drawables.LgL,
    Rez.Drawables.LgM, Rez.Drawables.LgN, Rez.Drawables.LgO,
    Rez.Drawables.LgP, Rez.Drawables.LgQ, Rez.Drawables.LgR,
    Rez.Drawables.LgS, Rez.Drawables.LgT, Rez.Drawables.LgU,
    Rez.Drawables.LgV, Rez.Drawables.LgW, Rez.Drawables.LgX,
    Rez.Drawables.LgY, Rez.Drawables.LgZ,
    Rez.Drawables.Lg0, Rez.Drawables.Lg1, Rez.Drawables.Lg2,
    Rez.Drawables.Lg3, Rez.Drawables.Lg4, Rez.Drawables.Lg5,
    Rez.Drawables.Lg6, Rez.Drawables.Lg7, Rez.Drawables.Lg8,
    Rez.Drawables.Lg9, Rez.Drawables.LgPct,
    Rez.Drawables.LgSpace, Rez.Drawables.LgDot,
    Rez.Drawables.LgComma, Rez.Drawables.LgDash,
    Rez.Drawables.LgColon];

// ---------------------------------------------------------------------------
//  Palette - three baked backgrounds share one ink colour and one vignette.
//  Midnight Cyan keeps Mockup A's radial ramp from #0D3A4E through #0A2C3E and
//  #071426 into #02070E. Sunset Amber uses #5A2438, #3D192A, #1F0E1B and
//  #0D0710. Aurora Green uses #123F35, #0C2E29, #071C1A and #030B0B. Only the
//  background, accent, colon and pulse ink change; text stays near-white C_INK.
//
//  bgAt(x, y) mirrors tools/makebg.ps1 exactly so every pre-blended mark uses
//  the colour actually under it, not the colour on the centre row.
// ---------------------------------------------------------------------------
const C_BG = 0x000000;

const BG_CX = 109;              // radial centre, 28% of 390
const BG_CY = 70;               // radial centre, 18% of 390
const BG_R = 426;               // farthest-corner radius
const BG_VIGNETTE_PX = 34;
const BG_VIGNETTE_A = 0.55;

const THEME_MIDNIGHT = 0;
const THEME_SUNSET = 1;
const THEME_AURORA = 2;

// Index 0 = Midnight Cyan, 1 = Sunset Amber, 2 = Aurora Green. These values
// must stay in parity with the stops in tools/makebg.ps1.
const THEME_BG0 = [0x0D3A4E, 0x5A2438, 0x123F35];
const THEME_BG1 = [0x0A2C3E, 0x3D192A, 0x0C2E29];
const THEME_BG2 = [0x071426, 0x1F0E1B, 0x071C1A];
const THEME_BG3 = [0x02070E, 0x0D0710, 0x030B0B];
const THEME_ACCENT = [0x7EE9F8, 0xFFB86B, 0x7EF7B0];
const THEME_COLON = [0x6CE6F5, 0xFFB86B, 0x7EF7B0];

const C_INK = 0xF2FAFC;         // near-white, cool: reads on every stop

//! Full-screen watch face for the Forerunner 165.
//!
//! Marks are drawn procedurally in onUpdate() over one of three full-screen
//! pre-dithered radial bitmaps on the 390x390 round AMOLED panel. The PRG size
//! is the accepted trade for matching Mockup A exactly in three switchable
//! themes; both targets build and load without a warning.
class FR165WatchView extends WatchUi.WatchFace {

    // ---- live data -------------------------------------------------------
    private var _battery as Float = 0.0;
    private var _charging as Boolean = false;
    private var _steps as Number = 0;
    private var _distM as Number = 0;          // today's distance, metres
    private var _hr as Number = 0;
    private var _hrSeries as Array<Number> = [];
    private var _maxHr as Number = 190;
    private var _calories as Number = 0;
    private var _floors as Number = 0;
    private var _activeMin as Number = 0;

    // ---- wearer-selected data fields --------------------------------------
    private var _centerMetric as Number = METRIC_STEPS;
    private var _leftMetric as Number = METRIC_HR;
    private var _rightMetric as Number = METRIC_DIST;
    private var _chartMetric as Number = METRIC_DIST;
    private var _showDate as Boolean = true;
    private var _miniLeft as Number = METRIC_FLOORS;
    private var _miniRight as Number = METRIC_ACTIVE;
    private var _appTarget as Number = 0;
    private var _appInstalled as Boolean = false;

    // ---- seven day history (index 0 = Monday ... 6 = Sunday) --------------
    private var _weekV as Array<Number> = [0, 0, 0, 0, 0, 0, 0];
    private var _weekKey as Number = 0;        // yyyymmdd of the stored day
    private var _weekCol as Number = 6;        // column of "today"

    private var _sleeping as Boolean = false;

    // ---- colour theme -----------------------------------------------------
    private var _theme as Number = THEME_MIDNIGHT;
    private var _loadedTheme as Number = -1;

    // ---- awake-only heart animation --------------------------------------
    // Timer ticks only request a redraw; they do not re-read sensors. The frame
    // advances in the draw path, and only while HR is actually available.
    private var _animTimer as Timer.Timer? = null;
    private var _animFrame as Number = 0;
    private var _animationTick as Boolean = false;

    // ---- pre-dithered background tile (see resources/drawables) ----------
    private var _bgTile as WatchUi.BitmapResource or Null;

    function initialize() {
        WatchFace.initialize();
        loadSettings();
        loadWeek();
        loadMaxHr();
    }

    //! Read the field choices made in the on-device settings view.
    private function loadSettings() as Void {
        _centerMetric = fr165StoredNumber(SET_KEY_CENTER, METRIC_STEPS);
        _leftMetric = fr165StoredNumber(SET_KEY_LEFT, METRIC_HR);
        _rightMetric = fr165StoredNumber(SET_KEY_RIGHT, METRIC_DIST);
        _chartMetric = fr165StoredNumber(SET_KEY_CHART, METRIC_DIST);
        _showDate = fr165ShowDate();
        _theme = fr165Theme();
        _miniLeft = fr165MiniMetric(SET_KEY_MINI_LEFT, METRIC_FLOORS);
        _miniRight = fr165MiniMetric(SET_KEY_MINI_RIGHT, METRIC_ACTIVE);
        _appTarget = fr165AppTarget();
        _appInstalled = checkAppInstalled();
    }

    //! Ask the system only about the app chosen in the customize menu. A bad or
    //! missing target fails closed; the face never guesses that an app exists.
    private function checkAppInstalled() as Boolean {
        try {
            return System.isAppInstalled(fr165AppUri(_appTarget));
        } catch (e) {
            return false;
        }
    }

    // -----------------------------------------------------------------------
    //  Lifecycle
    // -----------------------------------------------------------------------
    function onLayout(dc as Graphics.Dc) as Void {
        // The face is drawn procedurally - no XML layout required. Load the
        // background for the stored theme here and refresh it in onUpdate().
        syncTheme();
    }

    function onShow() as Void {
        loadSettings();
        loadWeek();
        startAnimationTimer();
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(C_BG, C_BG);
        dc.clear();

        // Always-on display is deliberately blank. Rather than drawing a dim
        // clock, the face clears to black so AOD has nothing to burn in.
        if (_sleeping) {
            return;
        }

        // A theme change must apply without a watch restart: the settings view
        // stores the new index and asks for a redraw, which reloads the bitmap.
        syncTheme();

        // Animation frames reuse the last sensor sample; only full updates
        // (clock tick, wake, settings change) pay for collectData().
        if (!_animationTick) {
            collectData();
        }
        // The flag stays set through the draw so the mini lane can consume one
        // frame advance; drawMiniLane() clears it after the pulse is painted.

        dc.setAntiAlias(true);

        drawBackground(dc);
        drawOuterGauges(dc);
        drawHeader(dc);
        drawClock(dc);
        drawMiniLane(dc);
        // Bars are painted first: a full-height bar starts at y283, inside the
        // card foot band, so drawing it last would cover a unit assigned to the
        // left or centre card (and the HR sparkline) in non-default layouts.
        drawWeekChart(dc);
        drawDataCard(dc, CARD_LEFT_X, _leftMetric, true, true);
        drawDataCard(dc, CX, _centerMetric, false, false);
        drawDataCard(dc, CARD_RIGHT_X, _rightMetric, true, true);
        if (_showDate) { drawDate(dc); }
    }

    //! Called by FR165WatchApp.onSettingsChanged(): SDK 9.3 does not invoke a
    //! settings callback on WatchUi.View. Reload the stored choices so a theme
    //! change made while the app is running applies on the next redraw.
    function reloadSettings() as Void {
        loadSettings();
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        _sleeping = true;
        _animationTick = false;
        if (_animTimer != null) { _animTimer.stop(); }
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _sleeping = false;
        startAnimationTimer();
        WatchUi.requestUpdate();
    }

    function onHide() as Void {
        _animationTick = false;
        if (_animTimer != null) { _animTimer.stop(); }
    }

    private function startAnimationTimer() as Void {
        if (_sleeping) { return; }
        if (_animTimer == null) {
            _animTimer = new Timer.Timer();
        }
        _animTimer.start(method(:onAnimationTick), 300, true);
    }

    function onAnimationTick() as Void {
        if (_sleeping) { return; }
        _animationTick = true;
        WatchUi.requestUpdate();
    }

    // -----------------------------------------------------------------------
    //  Data collection
    // -----------------------------------------------------------------------
    private function collectData() as Void {
        var stats = System.getSystemStats();
        _battery = stats.battery;
        _charging = stats.charging;
        _appInstalled = checkAppInstalled();

        try {
            var mon = ActivityMonitor.getInfo();
            if (mon != null) {
                var s = mon.steps;
                if (s != null) { _steps = s; }
                // ActivityMonitor.Info.distance is reported in centimetres,
                // so convert to metres before it reaches the display or the
                // seven day history (which is stored in metres).
                var d = mon.distance;
                if (d != null) { _distM = (d / 100).toNumber(); }

                var cal = mon.calories;
                if (cal != null) { _calories = cal; }
                var fl = mon.floorsClimbed;
                if (fl != null) { _floors = fl; }
                var active = mon.activeMinutesDay;
                if (active != null && active.total != null) {
                    _activeMin = active.total;
                }
            }
        } catch (e) {
            // Activity monitor unavailable - keep last values.
        }

        var hr = 0;
        try {
            var act = Activity.getActivityInfo();
            if (act != null) {
                var cur = act.currentHeartRate;
                if (cur != null && cur > 0) { hr = cur; }
            }
        } catch (e) {
        }

        _hrSeries = [];
        try {
            var it = ActivityMonitor.getHeartRateHistory(24, false);
            if (it != null) {
                var sample = it.next();
                while (sample != null) {
                    var v = sample.heartRate;
                    if (v != null && v > 25 && v < 240) {
                        _hrSeries.add(v);
                        hr = v;
                    }
                    sample = it.next();
                }
            }
        } catch (e) {
            // No SensorHistory permission or no samples yet.
        }

        if (hr > 0) { _hr = hr; }

        updateWeek();
    }

    // -----------------------------------------------------------------------
    //  Outer ring gauges
    // -----------------------------------------------------------------------
    private function drawOuterGauges(dc as Graphics.Dc) as Void {
        drawTickRing(dc);

        // One quiet conic band, interrupted only by the mockup's upper-right gap.
        drawRingBand(dc, RING_RADIUS, 0, RING_GAP0, 6, 0.14);
        drawRingBand(dc, RING_RADIUS, RING_GAP1, 360, 6, 0.14);

        // Heart rate fills the lower-left lane.
        var hrFrac = hrFraction();
        if (hrFrac > 0.015) {
            var aEnd = RING_A0 + ((RING_A1 - RING_A0) * hrFrac);
            drawRingBand(dc, RING_RADIUS, RING_A0, aEnd.toNumber(), 6, 1.0);
        }

        // Battery fills the upper-right lane, wrapping past 3 o'clock.
        var battFrac = _battery / 100.0;
        if (battFrac > 1.0) { battFrac = 1.0; }
        if (battFrac > 0.015) {
            var bEnd = RING_GAP1 + ((RING_B1 - RING_GAP1) * battFrac);
            drawRingBand(dc, RING_RADIUS, RING_GAP1, bEnd.toNumber(), 6, 1.0);
        }

        dc.setPenWidth(1);
    }

    //! A point on a circle around the face centre, in screen degrees
    //! (0 = 3 o'clock, angles grow clockwise because y points down).
    private function arcPoint(radius as Number, deg as Float) as Array<Number> {
        var rad = deg * Math.PI / 180.0;
        var x = (CX + (radius * Math.cos(rad))).toNumber();
        var y = (CY + (radius * Math.sin(rad))).toNumber();
        var p = [x, y] as Array<Number>;
        return p;
    }

    // -----------------------------------------------------------------------
    //  Small monochrome icons
    // -----------------------------------------------------------------------
    // Four 24x24 pixel frames for the awake-only HR pulse. Frame 0 is the
    // resting heart, so the static face still reads as Mockup A.
    const PULSE_FRAME_COUNT = 4;
    const PULSE_IDS = [[Rez.Drawables.Pulse0, Rez.Drawables.Pulse1,
                        Rez.Drawables.Pulse2, Rez.Drawables.Pulse3],
                       [Rez.Drawables.PulseS0, Rez.Drawables.PulseS1,
                        Rez.Drawables.PulseS2, Rez.Drawables.PulseS3],
                       [Rez.Drawables.PulseG0, Rez.Drawables.PulseG1,
                        Rez.Drawables.PulseG2, Rez.Drawables.PulseG3]];

    //! Static heart for the HR card. Two lobes plus a point, in the theme accent.
    //! Only the mini lane pulses; the card keeps Mockup A's resting silhouette.
    private function drawStaticHeart(dc as Graphics.Dc, cx as Number,
                                     cy as Number) as Void {
        var s = 8;
        dc.setColor(accentColor(), Graphics.COLOR_TRANSPARENT);
        var r = (s * 0.50).toNumber();
        var lobe = (s * 0.48).toNumber();
        var up = (s * 0.14).toNumber();
        dc.fillCircle(cx - lobe, cy - up, r);
        dc.fillCircle(cx + lobe, cy - up, r);
        dc.fillPolygon([[cx - s, cy], [cx + s, cy], [cx, cy + s]]);
    }

    //! Blit the mini lane's current frame. The vector heart is the fallback if
    //! a sprite resource is missing. Resetting frame 0 is owned by the caller.
    private function drawMiniPulse(dc as Graphics.Dc, cx as Number,
                                   cy as Number) as Void {
        if (_animFrame < 0 || _animFrame >= PULSE_FRAME_COUNT) {
            _animFrame = 0;
        }
        try {
            var bmp = WatchUi.loadResource(PULSE_IDS[_theme][_animFrame])
                      as WatchUi.BitmapResource;
            dc.drawBitmap(cx - 12, cy - 12, bmp);
        } catch (e) {
            drawStaticHeart(dc, cx, cy);
        }
    }

    //! Steps: a half-filled disc (mockup ◒ U+25D2, lower half black). Lower
    //! half solid, full outline.
    private function drawStepsGlyph(dc as Graphics.Dc, cx as Number,
                                   cy as Number) as Void {
        dc.setColor(accentColor(), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, 7);
        dc.setColor(bgAt(cx, cy - 4), Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(cx - 7, cy - 7, 14, 7);   // uncover the top half
        dc.setColor(accentColor(), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawCircle(cx, cy, 7);
        dc.setPenWidth(1);
    }

    //! Distance: a crosshair target (mockup ⌖). Ring, cross, centre dot.
    private function drawDistGlyph(dc as Graphics.Dc, cx as Number,
                                  cy as Number) as Void {
        dc.setColor(accentColor(), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawCircle(cx, cy, 7);
        dc.drawLine(cx - 8, cy, cx + 8, cy);
        dc.drawLine(cx, cy - 8, cx, cy + 8);
        dc.fillCircle(cx, cy, 2);
    }

    //! Fine index marks around the outside of the gauges, like the minute track
    //! on a dial. Sitting just outside the ring keeps them clear of every text
    //! band: the header, clock and cards all sit further in.
    private function drawTickRing(dc as Graphics.Dc) as Void {
        for (var d = 0; d < 360; d += 30) {
            var p0 = arcPoint(188, d.toFloat());
            var p1 = arcPoint(192, d.toFloat());
            dc.setPenWidth(1);
            dc.setColor(inkOver(bgAt(p0[0], p0[1]), 0.24),
                        Graphics.COLOR_TRANSPARENT);
            dc.drawLine(p0[0], p0[1], p1[0], p1[1]);
        }
        dc.setPenWidth(1);
    }

    //! Draw an arc from startDeg to endDeg clockwise in *screen* degrees,
    //! where 0 = 3 o'clock and angles grow clockwise (y points down).
    //!
    //! Graphics.drawArc uses its own convention: 0 = 3 o'clock but angles grow
    //! counter-clockwise, i.e. 90 = 12 o'clock and 270 = 6 o'clock. The mapping
    //! is therefore api = 360 - screen, and a clockwise screen sweep becomes an
    //! increasing (counter-clockwise) api sweep of the same size.
    private function drawRingArc(dc as Graphics.Dc, radius as Number,
                                 color as Number, startDeg as Number,
                                 endDeg as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);

        var s = startDeg.toNumber();
        var e = endDeg.toNumber();
        var sweep = e - s;
        if (sweep <= 0) { return; }
        if (sweep >= 359) {
            dc.drawArc(CX, CY, radius, Graphics.ARC_CLOCKWISE, 0, 360);
            return;
        }

        // api start = mirror of the screen *end*, then sweep forwards (ccw).
        var apiStart = 360 - e;
        while (apiStart < 0) { apiStart += 360; }
        dc.drawArc(CX, CY, radius, Graphics.ARC_COUNTER_CLOCKWISE,
                   apiStart, apiStart + sweep);
    }

    // -----------------------------------------------------------------------
    //  Background gradient
    // -----------------------------------------------------------------------
    //! Mockup A's radial ramp, pre-dithered into a single 390x390 PNG. The panel
    //! is 16-bit (RGB565), so a plain ramp bands badly; tools/makebg.ps1 picks
    //! the nearest two panel levels per pixel and every 8x8 block averages back
    //! to the exact colour. One blit replaces the old forty nine tile blits.
    private function drawBackground(dc as Graphics.Dc) as Void {
        if (_bgTile != null) {
            var tile = _bgTile as WatchUi.BitmapResource;
            dc.drawBitmap(0, 0, tile);
            return;
        }

        // Fallback for a missing resource: broad concentric rings. They are not
        // dithered, but they keep the face dark and readable.
        for (var r = 620; r > 0; r -= 8) {
            var c = radialColor(r.toFloat());
            dc.setColor(c, c);
            dc.fillCircle(CX, CY, r);
        }
    }

    //! Clamp a stored theme index to the three palettes compiled into the PRG.
    private function themeIndex() as Number {
        if (_theme == THEME_SUNSET) { return THEME_SUNSET; }
        if (_theme == THEME_AURORA) { return THEME_AURORA; }
        return THEME_MIDNIGHT;
    }

    private function currentBackgroundResource() as Lang.ResourceId {
        var idx = themeIndex();
        if (idx == THEME_SUNSET) {
            return Rez.Drawables.BgRadialSunset;
        }
        if (idx == THEME_AURORA) {
            return Rez.Drawables.BgRadialAurora;
        }
        return Rez.Drawables.BgRadial;
    }

    //! Reload the baked background when the stored theme changes. The bitmap is
    //! cached so ordinary 300 ms animation redraws do not reload a resource.
    private function syncTheme() as Void {
        var idx = themeIndex();
        if (_loadedTheme == idx && _bgTile != null) { return; }
        try {
            var tile = WatchUi.loadResource(currentBackgroundResource())
                       as WatchUi.BitmapResource;
            if (tile != null) {
                _bgTile = tile;
                _loadedTheme = idx;
            }
        } catch (e) {
            // Fall back to the procedural radial rings in drawBackground().
        }
    }

    //! Sample the selected theme's radial ramp at distance d from the glow.
    private function radialColor(d as Float) as Number {
        var idx = themeIndex();
        var t = d / BG_R.toFloat();
        if (t > 1.0) { t = 1.0; }
        if (t <= 0.32) {
            return lerpColor(THEME_BG0[idx], THEME_BG1[idx], t / 0.32);
        }
        if (t <= 0.68) {
            return lerpColor(THEME_BG1[idx], THEME_BG2[idx], (t - 0.32) / 0.36);
        }
        return lerpColor(THEME_BG2[idx], THEME_BG3[idx], (t - 0.68) / 0.32);
    }

    //! Multiply a colour's channels by f, clamped to the RGB byte range.
    private function scaleColor(c as Number, f as Float) as Number {
        var r = ((((c >> 16) & 0xFF).toFloat() * f).toNumber());
        var g = ((((c >> 8) & 0xFF).toFloat() * f).toNumber());
        var b = (((c & 0xFF).toFloat() * f).toNumber());
        if (r > 255) { r = 255; }
        if (g > 255) { g = 255; }
        if (b > 255) { b = 255; }
        return (r << 16) | (g << 8) | b;
    }

    //! Background colour underneath a point. Mirrors tools/makebg.ps1.
    private function bgAt(x as Number, y as Number) as Number {
        var dx = (x - BG_CX).toFloat();
        var dy = (y - BG_CY).toFloat();
        var d = Math.sqrt((dx * dx) + (dy * dy));
        var c = radialColor(d);
        var edge = x;
        if ((389 - x) < edge) { edge = 389 - x; }
        if (y < edge) { edge = y; }
        if ((389 - y) < edge) { edge = 389 - y; }
        if (edge < BG_VIGNETTE_PX) {
            var f = edge.toFloat() / BG_VIGNETTE_PX.toFloat();
            var inner = 1.0 - f;
            return scaleColor(c, 1.0 - (BG_VIGNETTE_A * inner * inner));
        }
        return c;
    }

    //! Ink at partial strength over whatever background colour sits beneath it.
    //! a = 1 is solid ink, a = 0 leaves the background untouched.
    private function inkOver(bg as Number, a as Float) as Number {
        return lerpColor(bg, C_INK, a);
    }

    //! Theme accent and clock separator colours.
    private function accentColor() as Number {
        return THEME_ACCENT[themeIndex()];
    }

    private function colonColor() as Number {
        return THEME_COLON[themeIndex()];
    }

    //! Accent at partial strength over the radial background.
    private function accentOver(bg as Number, a as Float) as Number {
        return lerpColor(bg, accentColor(), a);
    }

    //! Linear interpolation between two 0xRRGGBB colours; t is clamped 0..1.
    private function lerpColor(a as Number, b as Number, t as Float) as Number {
        var f = t;
        if (f < 0.0) { f = 0.0; }
        if (f > 1.0) { f = 1.0; }
        var ar = (a >> 16) & 0xFF;
        var ag = (a >> 8) & 0xFF;
        var ab = a & 0xFF;
        var br = (b >> 16) & 0xFF;
        var bg = (b >> 8) & 0xFF;
        var bb = b & 0xFF;
        var r = (ar + ((br - ar) * f)).toNumber();
        var g = (ag + ((bg - ag) * f)).toNumber();
        var bl = (ab + ((bb - ab) * f)).toNumber();
        return ((r << 16) | (g << 8) | bl);
    }

    //! A blended band around the conic ring. The blend is sampled per segment
    //! because the radial background changes around the circle.
    private function drawRingBand(dc as Graphics.Dc, radius as Number,
                                 startDeg as Number, endDeg as Number,
                                 width as Number, alpha as Float) as Void {
        var steps = 30;
        var stepF = (endDeg - startDeg).toFloat() / steps.toFloat();
        var a0 = startDeg.toFloat();
        dc.setPenWidth(width);
        for (var i = 0; i < steps; i++) {
            var a1 = a0 + stepF;
            var mid = (a0 + a1) / 2.0;
            var px = CX + (radius.toFloat() *
                           Math.cos(mid * Math.PI / 180.0));
            var py = CY + (radius.toFloat() *
                           Math.sin(mid * Math.PI / 180.0));
            drawRingArc(dc, radius, inkOver(bgAt(px.toNumber(), py.toNumber()), alpha),
                        a0.toNumber(), a1.toNumber());
            a0 = a1;
        }
        dc.setPenWidth(1);
    }

    private function hrFraction() as Float {
        if (_hr <= 0) { return 0.0; }
        var lo = 50.0;
        var hi = _maxHr.toFloat();
        if (hi < 120.0) { hi = 190.0; }
        var f = (_hr.toFloat() - lo) / (hi - lo);
        if (f < 0.0) { f = 0.0; }
        if (f > 1.0) { f = 1.0; }
        return f;
    }

    // -----------------------------------------------------------------------
    //  Tiny alpha glyph text (date, battery label, units)
    // -----------------------------------------------------------------------
    private function glyphIndex(ch as String) as Number {
        for (var i = 0; i < GLYPH_CHARS.size(); i++) {
            if (GLYPH_CHARS[i].equals(ch)) { return i; }
        }
        return 37;                      // space
    }

    private function drawTinyText(dc as Graphics.Dc, x as Number, cy as Number,
                                  text as String, centered as Boolean) as Void {
        var n = text.length();
        var totalW = n * TINY_ADVANCE - 1;
        var start = centered ? (x - (totalW / 2)) : x;
        for (var i = 0; i < n; i++) {
            var idx = glyphIndex(text.substring(i, i + 1));
            try {
                dc.drawBitmap(start + i * TINY_ADVANCE, cy - 6,
                              WatchUi.loadResource(GLYPH_IDS[idx]) as WatchUi.BitmapResource);
            } catch (e) {
                // A missing glyph must never blank the whole face.
            }
        }
    }

    // -----------------------------------------------------------------------
    //! Per-glyph advance for the enlarged atlas. Digits stay on LARGE_ADVANCE;
    //! '%' uses LARGE_PCT_ADV, matching the reference .fnt xadvance discipline.
    private function largeAdv(ch as String) as Number {
        if (ch.equals("%")) { return LARGE_PCT_ADV; }
        return LARGE_ADVANCE;
    }

    //! Measured width used for both centring and the low-battery underline, so
    //! the rule ends with the '%' ink instead of a guessed cell count.
    private function measureLargeText(text as String) as Number {
        var total = 0;
        for (var i = 0; i < text.length(); i++) {
            total += largeAdv(text.substring(i, i + 1));
        }
        return total - 1;
    }

    //! The enlarged battery/date atlas uses the same glyph order, with a 14 px
    //! cell whose ink top sits two rows down. Cell widths come from largeAdv().
    private function drawLargeTinyText(dc as Graphics.Dc, x as Number, cy as Number,
                                        text as String, centered as Boolean) as Void {
        var totalW = measureLargeText(text);
        var start = centered ? (x - (totalW / 2)) : x;
        var pen = start;
        for (var i = 0; i < text.length(); i++) {
            var ch = text.substring(i, i + 1);
            var idx = glyphIndex(ch);
            try {
                dc.drawBitmap(pen, cy - 7,
                              WatchUi.loadResource(LARGE_GLYPH_IDS[idx]) as WatchUi.BitmapResource);
            } catch (e) {
                // A missing glyph must never blank the whole face.
            }
            pen += largeAdv(ch);
        }
    }

    //  Header: battery only
    // -----------------------------------------------------------------------
    private function drawHeader(dc as Graphics.Dc) as Void {
        var batteryPct = _battery.toNumber();
        var label = batteryPct.toString() + "%";
        var iconW = 19;
        var gap = 4;
        var textW = measureLargeText(label);
        var totalW = iconW + gap + textW;
        var x = CX - (totalW / 2);

        drawBatteryIcon(dc, x, BATTERY_Y, iconW, 11);
        drawLargeTinyText(dc, x + iconW + gap, BATTERY_Y, label, false);

        // Low battery gets a rule under the percentage: with a monochrome ink
        // there is no red to fall back on, so the warning is a mark not a hue.
        if (!_charging && batteryPct <= 20) {
            dc.setPenWidth(1);
            dc.drawLine(x + iconW + gap, BATTERY_Y + 10,
                        x + iconW + gap + textW, BATTERY_Y + 10);
        }
    }

    private function drawBatteryIcon(dc as Graphics.Dc, x as Number, cy as Number,
                                     w as Number, h as Number) as Void {
        var y = cy - (h / 2);
        dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(x, y, w - 3, h, 3);
        dc.fillRectangle(x + w - 3, cy - 3, 3, 6);
        dc.setPenWidth(1);

        var innerW = w - 7;
        var fillW = ((innerW * _battery.toNumber()) / 100);
        if (fillW > innerW) { fillW = innerW; }
        if (fillW > 0) {
            dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x + 2, y + 2, fillW, h - 4);
        }
    }

    // -----------------------------------------------------------------------
    //  Clock
    // -----------------------------------------------------------------------
    //! The clock runs are whole-hour / whole-minute alpha bitmaps rather than
    //! a bitmap font: both the SDK font converter and PNG alpha collapse to a
    //! 1-bit mask on this panel (a 341-pixel grayscale-alpha probe produced no
    //! extra on-screen greys). Coverage is spread with Floyd-Steinberg diffusion
    //! across the whole run before the PNG is saved, and Chrome's own letter
    //! spacing is baked into the sprite, so no pair of digits can collide.
    //! The runs are rendered by headless Chrome with Mockup A's own font family
    //! (system-ui 800 at 57px, scaled 292 -> 390). Regenerate with
    //! tools/makeglyphs.ps1.
    const RUN_CELL_W = 93;
    const RUN_CELL_H = 58;
    const COLON_SLOT = 20;

    //! H0..H23 cover 24-hour mode; 12-hour mode reuses H1..H12.
    const HOUR_IDS = [
        Rez.Drawables.H0,  Rez.Drawables.H1,  Rez.Drawables.H2,  Rez.Drawables.H3,
        Rez.Drawables.H4,  Rez.Drawables.H5,  Rez.Drawables.H6,  Rez.Drawables.H7,
        Rez.Drawables.H8,  Rez.Drawables.H9,  Rez.Drawables.H10, Rez.Drawables.H11,
        Rez.Drawables.H12, Rez.Drawables.H13, Rez.Drawables.H14, Rez.Drawables.H15,
        Rez.Drawables.H16, Rez.Drawables.H17, Rez.Drawables.H18, Rez.Drawables.H19,
        Rez.Drawables.H20, Rez.Drawables.H21, Rez.Drawables.H22, Rez.Drawables.H23
    ];
    //! M00..M59 cover every valid minute in both modes.
    const MIN_IDS = [
        Rez.Drawables.M00, Rez.Drawables.M01, Rez.Drawables.M02, Rez.Drawables.M03,
        Rez.Drawables.M04, Rez.Drawables.M05, Rez.Drawables.M06, Rez.Drawables.M07,
        Rez.Drawables.M08, Rez.Drawables.M09, Rez.Drawables.M10, Rez.Drawables.M11,
        Rez.Drawables.M12, Rez.Drawables.M13, Rez.Drawables.M14, Rez.Drawables.M15,
        Rez.Drawables.M16, Rez.Drawables.M17, Rez.Drawables.M18, Rez.Drawables.M19,
        Rez.Drawables.M20, Rez.Drawables.M21, Rez.Drawables.M22, Rez.Drawables.M23,
        Rez.Drawables.M24, Rez.Drawables.M25, Rez.Drawables.M26, Rez.Drawables.M27,
        Rez.Drawables.M28, Rez.Drawables.M29, Rez.Drawables.M30, Rez.Drawables.M31,
        Rez.Drawables.M32, Rez.Drawables.M33, Rez.Drawables.M34, Rez.Drawables.M35,
        Rez.Drawables.M36, Rez.Drawables.M37, Rez.Drawables.M38, Rez.Drawables.M39,
        Rez.Drawables.M40, Rez.Drawables.M41, Rez.Drawables.M42, Rez.Drawables.M43,
        Rez.Drawables.M44, Rez.Drawables.M45, Rez.Drawables.M46, Rez.Drawables.M47,
        Rez.Drawables.M48, Rez.Drawables.M49, Rez.Drawables.M50, Rez.Drawables.M51,
        Rez.Drawables.M52, Rez.Drawables.M53, Rez.Drawables.M54, Rez.Drawables.M55,
        Rez.Drawables.M56, Rez.Drawables.M57, Rez.Drawables.M58, Rez.Drawables.M59
    ];

    //! Draw one pre-rasterised run at x, vertically centred on cy. If the
    //! sprite cannot be loaded, fall back to the SDK's medium number font.
    private function drawClockRun(dc as Graphics.Dc, x as Number, cy as Number,
                                  ids as Array, index as Number, text as String) as Void {
        if (index < 0 || index >= ids.size()) { return; }
        try {
            var bmp = WatchUi.loadResource(ids[index]) as WatchUi.BitmapResource;
            dc.drawBitmap(x, cy - RUN_CELL_H / 2, bmp);
        } catch (e) {
            dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, cy, Graphics.FONT_NUMBER_MEDIUM, text,
                        Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    //! Both cells are RUN_CELL_W wide, so the colon stays exactly on CX and the
    //! whole clock stays centred for every time value. The hour is not zero
    //! padded; the AM/PM suffix is deliberately not drawn.
    private function drawClock(dc as Graphics.Dc) as Void {
        var t = System.getClockTime();
        var is24 = System.getDeviceSettings().is24Hour;

        var hi;
        if (is24) {
            hi = t.hour;
        } else {
            hi = t.hour % 12;
            if (hi == 0) { hi = 12; }
        }
        var hourText = hi.format("%d");
        var mi = t.min;
        var minText = mi.format("%02d");

        var totalW = 2 * RUN_CELL_W + COLON_SLOT;
        var x0 = CX - (totalW / 2);

        drawClockRun(dc, x0, TIME_CY, HOUR_IDS, hi, hourText);

        // colon: a soft shadow with a solid core, so it reads as an accent
        // rather than a piece of type
        var dotX = x0 + RUN_CELL_W + (COLON_SLOT / 2);
        dc.setColor(accentOver(bgAt(dotX, TIME_CY), 0.24), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(dotX, TIME_CY - 11, 3);
        dc.fillCircle(dotX, TIME_CY + 11, 3);
        dc.setColor(colonColor(), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(dotX, TIME_CY - 11, 2);
        dc.fillCircle(dotX, TIME_CY + 11, 2);

        drawClockRun(dc, x0 + RUN_CELL_W + COLON_SLOT, TIME_CY, MIN_IDS, mi, minText);
    }

    // -----------------------------------------------------------------------
    //  Configurable data cards
    // -----------------------------------------------------------------------
    //! Card values use the same Chrome rasteriser as the mockup: system-ui 700
    //! at 16px scaled to the panel, with 15px digit ink. FONT_SMALL rendered
    //! ~27px tall here, so its ink started at y250 and touched the icon at
    //! y249. Anchoring the new glyph ink at y263 restores the mockup's 13px
    //! gap and keeps the value inside its card.
    const VALUE_CELL_H = 24;
    const VALUE_INK_OFFSET = 2;          // cell rows above the glyph ink
    const VALUE_IDS = [
        Rez.Drawables.Val0, Rez.Drawables.Val1, Rez.Drawables.Val2,
        Rez.Drawables.Val3, Rez.Drawables.Val4, Rez.Drawables.Val5,
        Rez.Drawables.Val6, Rez.Drawables.Val7, Rez.Drawables.Val8,
        Rez.Drawables.Val9
    ];
    const VALUE_COMMA_ID = Rez.Drawables.ValComma;
    const VALUE_DOT_ID = Rez.Drawables.ValDot;
    const VALUE_K_ID = Rez.Drawables.ValK;
    const VALUE_DASH_ID = Rez.Drawables.ValDash;
    const VALUE_EXTRA_CHARS = ["Y", "E", "S", "N", "O", "%"];
    const VALUE_EXTRA_IDS = [
        Rez.Drawables.ValY, Rez.Drawables.ValE, Rez.Drawables.ValS,
        Rez.Drawables.ValN, Rez.Drawables.ValO, Rez.Drawables.ValPct
    ];
    // Measured from each Val* PNG's rightmost ink pixel, plus at least 2 px
    // before the next cell starts. The old uniform 12 px advance let wide
    // glyphs such as Val0 (ink to x13) touch the following glyph.
    const VALUE_ADV_DIGITS = [15, 12, 14, 14, 16, 14, 16, 15, 15, 15];

    //! Advances measured from the Chrome raster's ink boxes, not guesses.
    private function valueAdv(ch as String) as Number {
        if (ch.equals(",")) { return 6; }
        if (ch.equals(".")) { return 7; }
        if (ch.equals("K")) { return 17; }
        if (ch.equals("-")) { return 10; }
        if (ch.equals("%")) { return 22; }
        if (ch.equals("Y")) { return 17; }
        if (ch.equals("E")) { return 14; }
        if (ch.equals("S")) { return 15; }
        if (ch.equals("N")) { return 19; }
        if (ch.equals("O")) { return 20; }
        var d = ch.toNumber();
        if (d >= 0 && d < 10) { return VALUE_ADV_DIGITS[d]; }
        return 14;
    }

    private function valueId(ch as String) as Lang.ResourceId or Null {
        if (ch.equals(",")) { return VALUE_COMMA_ID; }
        if (ch.equals(".")) { return VALUE_DOT_ID; }
        if (ch.equals("K")) { return VALUE_K_ID; }
        if (ch.equals("-")) { return VALUE_DASH_ID; }
        for (var i = 0; i < VALUE_EXTRA_CHARS.size(); i++) {
            if (ch.equals(VALUE_EXTRA_CHARS[i])) { return VALUE_EXTRA_IDS[i]; }
        }
        var d = ch.toNumber();
        if (d >= 0 && d < 10) { return VALUE_IDS[d]; }
        return null;
    }

    //! Draw a centred metric value with its ink top at inkTop. The comma, dot
    //! and dash sprites keep their natural baseline offset inside the cell.
    private function drawValueText(dc as Graphics.Dc, cx as Number, inkTop as Number,
                                   s as String) as Void {
        var total = 0;
        var n = s.length();
        for (var i = 0; i < n; i++) {
            total += valueAdv(s.substring(i, i + 1));
        }
        var x = cx - (total / 2);
        var y = inkTop - VALUE_INK_OFFSET;
        for (var i = 0; i < n; i++) {
            var ch = s.substring(i, i + 1);
            var id = valueId(ch);
            if (id != null) {
                try {
                    dc.drawBitmap(x, y, WatchUi.loadResource(id) as WatchUi.BitmapResource);
                } catch (e) {
                    dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
                    dc.drawText(x, inkTop + 5, Graphics.FONT_TINY, ch,
                                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                }
            }
            x += valueAdv(ch);
        }
    }

    //! One card: an icon that names the metric, the value, and a quiet foot row.
    //! The foot is a heart-rate sparkline for HR, a short unit for the others.
    private function drawDataCard(dc as Graphics.Dc, x as Number, metric as Number,
                                  large as Boolean, showFoot as Boolean) as Void {
        if (metric == METRIC_NONE) {
            return;
        }

        drawMetricIcon(dc, x, CARD_ICON_Y, metric);

        drawValueText(dc, x, CARD_VALUE_Y, metricText(metric));

        if (!showFoot) {
            return;
        }
        if (metric == METRIC_HR) {
            // Narrow, side-aware sparkline keeps the trace beside the value.
            // Week bars are painted before the cards, so a tall outer bar can
            // no longer cover this foot even where their x ranges overlap.
            var sparkX = (x < CX) ? (x - 28) : (x - 10);
            // The HR value's ink ends at y277; the mockup's trace begins at
            // y280. Starting the line any higher draws it through the number.
            drawSparkline(dc, sparkX, CARD_FOOT_Y - 5, 38, 14);
            return;
        }

        var unit = metricUnit(metric);
        if (unit != null) {
            drawTinyText(dc, x, CARD_FOOT_Y, unit, true);
        }
    }

    private function drawMetricIcon(dc as Graphics.Dc, cx as Number, cy as Number,
                                    metric as Number) as Void {
        if (metric == METRIC_HR)     { drawStaticHeart(dc, cx, cy); }
        if (metric == METRIC_STEPS)  { drawStepsGlyph(dc, cx, cy); }
        if (metric == METRIC_DIST)   { drawDistGlyph(dc, cx, cy); }
        if (metric == METRIC_CAL)    { drawFlame(dc, cx, cy); }
        if (metric == METRIC_FLOORS) { drawStairs(dc, cx, cy); }
        if (metric == METRIC_ACTIVE) { drawMiniClock(dc, cx, cy); }
        if (metric == METRIC_BATTERY) { drawCardBatteryIcon(dc, cx, cy); }
        if (metric == METRIC_APP) { drawAppIcon(dc, cx, cy); }
    }

    private function metricText(metric as Number) as String {
        if (metric == METRIC_STEPS)  { return stepString(); }
        if (metric == METRIC_DIST)   { return distanceText(); }
        if (metric == METRIC_HR)     { return _hr > 0 ? _hr.format("%d") : "--"; }
        if (metric == METRIC_CAL)    { return thousands(_calories); }
        if (metric == METRIC_FLOORS) { return _floors.format("%d"); }
        if (metric == METRIC_ACTIVE) { return _activeMin.format("%d"); }
        if (metric == METRIC_BATTERY) { return _battery.toNumber().format("%d"); }
        if (metric == METRIC_APP) { return _appInstalled ? "YES" : "NO"; }
        return "--";
    }

    private function metricUnit(metric as Number) as String or Null {
        // Uppercase: the tiny glyph atlas is uppercase-only (Mockup A shows "KM").
        if (metric == METRIC_DIST)   { return "KM"; }
        if (metric == METRIC_CAL)    { return "KCAL"; }
        if (metric == METRIC_FLOORS) { return "FLOORS"; }
        if (metric == METRIC_ACTIVE) { return "MIN"; }
        if (metric == METRIC_BATTERY) { return "%"; }
        return null;
    }

    // -----------------------------------------------------------------------
    //  Mini data lane
    // -----------------------------------------------------------------------
    //! Compact labels use only the uppercase glyph atlas, so every chip fits
    //! MINI_CHIP_W (74 px) at TINY_ADVANCE (9 px).
    private function miniText(metric as Number) as String {
        if (metric == METRIC_NONE) { return ""; }
        if (metric == METRIC_STEPS) { return "STP " + compactCount(_steps); }
        if (metric == METRIC_DIST) {
            var km = _distM.toFloat() / 1000.0;
            if (km >= 100.0) { return "DST " + km.format("%.0f"); }
            return "DST " + km.format("%.1f");
        }
        if (metric == METRIC_HR) {
            return "HR " + (_hr > 0 ? _hr.format("%d") : "--");
        }
        if (metric == METRIC_CAL) { return "CAL " + compactCount(_calories); }
        if (metric == METRIC_FLOORS) { return "FLR " + _floors.format("%d"); }
        if (metric == METRIC_ACTIVE) { return "ACT " + _activeMin.format("%d"); }
        if (metric == METRIC_BATTERY) {
            return "BAT " + _battery.toNumber().format("%d") + "%";
        }
        if (metric == METRIC_APP) { return _appInstalled ? "APP Y" : "APP N"; }
        return "";
    }

    //! At most four characters: 8.4K below ten thousand, then rounded K.
    private function compactCount(v as Number) as String {
        if (v >= 1000) {
            if (v >= 9500) { return (v.toFloat() / 1000.0).format("%.0f") + "K"; }
            return (v.toFloat() / 1000.0).format("%.1f") + "K";
        }
        return v.format("%d");
    }

    private function drawMiniChip(dc as Graphics.Dc, cx as Number,
                                  text as String) as Void {
        var y = MINI_LANE_Y - 9;
        var bg = bgAt(cx, MINI_LANE_Y);
        dc.setColor(inkOver(bg, 0.10), Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(cx - (MINI_CHIP_W / 2), y,
                                MINI_CHIP_W, 18, 5);
        dc.setColor(inkOver(bg, 0.28), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawRoundedRectangle(cx - (MINI_CHIP_W / 2), y,
                                MINI_CHIP_W, 18, 5);
        drawTinyText(dc, cx, MINI_LANE_Y, text, true);
    }

    //! Two configurable chips flank the one moving heart. The frame advances at
    //! most once per 300 ms tick and only when HR is available; otherwise it
    //! resets to the resting frame so the face never animates a stale reading.
    private function drawMiniLane(dc as Graphics.Dc) as Void {
        var leftText = miniText(_miniLeft);
        var rightText = miniText(_miniRight);
        if (leftText.length() > 0) {
            drawMiniChip(dc, MINI_LEFT_X, leftText);
        }
        if (rightText.length() > 0) {
            drawMiniChip(dc, MINI_RIGHT_X, rightText);
        }

        if (_hr <= 0) {
            _animFrame = 0;
            _animationTick = false;
        } else if (_animationTick && _hr > 0) {
            _animFrame = (_animFrame + 1) % PULSE_FRAME_COUNT;
            _animationTick = false;
        }
        drawMiniPulse(dc, CX, MINI_LANE_Y);
    }

    private function distanceText() as String {
        var km = _distM.toFloat() / 1000.0;
        if (km >= 100.0) { return km.format("%.0f"); }
        if (km >= 10.0)  { return km.format("%.1f"); }
        return km.format("%.2f");
    }

    private function drawFlame(dc as Graphics.Dc, cx as Number, cy as Number) as Void {
        dc.setColor(accentColor(), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy + 2, 7);
        dc.fillRectangle(cx - 4, cy - 9, 8, 12);
        dc.setColor(inkOver(bgAt(cx, cy + 3), 0.45), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy + 3, 3);
    }

    private function drawStairs(dc as Graphics.Dc, cx as Number, cy as Number) as Void {
        dc.setColor(accentColor(), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        for (var i = 0; i < 3; i++) {
            var y = cy + 7 - (i * 5);
            var x = cx - 8 + (i * 6);
            dc.drawLine(x, y, x + 6, y);
            dc.drawLine(x + 6, y, x + 6, y - 5);
        }
        dc.setPenWidth(1);
    }

    private function drawMiniClock(dc as Graphics.Dc, cx as Number, cy as Number) as Void {
        dc.setColor(accentColor(), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawCircle(cx, cy, 8);
        dc.drawLine(cx, cy, cx, cy - 5);
        dc.drawLine(cx, cy, cx + 4, cy + 2);
        dc.setPenWidth(1);
    }

    //! Card-sized battery: a small gauge filled to the live percentage.
    private function drawCardBatteryIcon(dc as Graphics.Dc, cx as Number,
                                         cy as Number) as Void {
        dc.setColor(accentColor(), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawRoundedRectangle(cx - 8, cy - 6, 15, 12, 2);
        dc.fillRectangle(cx + 7, cy - 3, 2, 6);
        var fill = (_battery.toNumber() * 11) / 100;
        if (fill < 1) { fill = 1; }
        if (fill > 11) { fill = 11; }
        dc.fillRectangle(cx - 6, cy - 4, fill, 8);
    }

    //! Card-sized app check: a simple device outline with a status dot.
    private function drawAppIcon(dc as Graphics.Dc, cx as Number,
                                 cy as Number) as Void {
        dc.setColor(accentColor(), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(cx - 7, cy - 8, 14, 16, 3);
        dc.fillCircle(cx, cy + 6, 1);
        dc.setPenWidth(1);
    }

    private function drawSparkline(dc as Graphics.Dc, x as Number, y as Number,
                                   w as Number, h as Number) as Void {
        var n = _hrSeries.size();
        if (n < 2) {
            dc.setPenWidth(1);
            dc.setColor(accentOver(bgAt(x + (w / 2), y + (h / 2)), 0.35),
                        Graphics.COLOR_TRANSPARENT);
            dc.drawLine(x, y + (h / 2), x + w, y + (h / 2));
            return;
        }

        var mn = _hrSeries[0];
        var mx = _hrSeries[0];
        for (var i = 1; i < n; i++) {
            var v = _hrSeries[i];
            if (v < mn) { mn = v; }
            if (v > mx) { mx = v; }
        }
        var range = mx - mn;
        if (range < 10) { range = 10; }
        var mid = (mx + mn) / 2;

        dc.setPenWidth(2);
        dc.setColor(accentColor(), Graphics.COLOR_TRANSPARENT);

        var prevX = x;
        var prevY = y + (h / 2);
        for (var i = 0; i < n; i++) {
            var v = _hrSeries[i];
            var px = x + ((i * w) / (n - 1));
            var py = y + (h / 2) - (((v - mid) * (h - 4)) / range);
            if (i > 0) {
                dc.drawLine(prevX, prevY, px, py);
            }
            prevX = px;
            prevY = py;
        }

        dc.fillCircle(prevX, prevY, 2);
        dc.setPenWidth(1);
    }

    //! Today's steps in at most five characters, so the value always fits the
    //! gap between the two side cards: "9,999" below ten thousand and "12.4K"
    //! above it.
    private function stepString() as String {
        if (_steps >= 10000) {
            return (_steps.toFloat() / 1000.0).format("%.1f") + "K";
        }
        return thousands(_steps);
    }

    //! Insert thousands separators into a non-negative integer.
    private function thousands(value as Number) as String {
        if (value < 1000) {
            return value.format("%d");
        }
        var s = value.format("%d");
        var out = "";
        var count = 0;
        for (var i = s.length() - 1; i >= 0; i--) {
            out = s.substring(i, i + 1) + out;
            count++;
            if (count == 3 && i > 0) {
                out = "," + out;
                count = 0;
            }
        }
        return out;
    }

    // -----------------------------------------------------------------------
    //  Bottom: seven day chart, date row
    // -----------------------------------------------------------------------
    private function drawWeekChart(dc as Graphics.Dc) as Void {
        if (_chartMetric == METRIC_NONE) {
            return;
        }

        var barW = 15;
        var gap = 11;
        var totalW = (7 * barW) + (6 * gap);
        var x0 = CX - (totalW / 2);

        var maxV = chartFloor();
        for (var i = 0; i < 7; i++) {
            if (_weekV[i] > maxV) { maxV = _weekV[i]; }
        }

        // hairline baseline so the bars read as a chart, not floating pills
        dc.setPenWidth(1);
        dc.setColor(inkOver(bgAt(CX, BAR_BASE_Y), 0.16), Graphics.COLOR_TRANSPARENT);
        dc.drawLine(x0, BAR_BASE_Y, x0 + totalW, BAR_BASE_Y);

        for (var i = 0; i < 7; i++) {
            var v = _weekV[i];
            var h = ((v * BAR_MAX_H) / maxV);
            if (h < 3) { h = 3; }

            var bx = x0 + (i * (barW + gap));
            var by = BAR_BASE_Y - h;
            var isToday = (i == _weekCol);

            // Past days sit back; today gets a soft halo then a solid core.
            if (isToday) {
                dc.setColor(accentOver(bgAt(bx + (barW / 2), by + (h / 2)), 0.14),
                            Graphics.COLOR_TRANSPARENT);
                dc.fillRoundedRectangle(bx - 2, by - 2, barW + 4, h + 2, 4);
            }

            var barC = isToday ? C_INK : inkOver(bgAt(bx + (barW / 2), by + (h / 2)), 0.32);
            dc.setColor(barC, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(bx, by, barW, h, 4);
        }
    }

    private function chartFloor() as Number {
        if (_chartMetric == METRIC_STEPS)  { return 10000; }
        if (_chartMetric == METRIC_CAL)    { return 2000; }
        if (_chartMetric == METRIC_FLOORS) { return 10; }
        if (_chartMetric == METRIC_ACTIVE) { return 60; }
        return 1000;                          // distance: at least 1 km
    }

    private function drawDate(dc as Graphics.Dc) as Void {
        // The lower edge of a round face is much narrower than the centre: a
        // full "MON 23 NOV" line clips into the bezel here. Month + day keeps
        // the date readable inside the safe area without shrinking the type.
        var months = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN",
                      "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var text = months[info.month - 1] + " " + info.day.format("%d");

        dc.setColor(inkOver(bgAt(CX, DATE_Y), 0.90), Graphics.COLOR_TRANSPARENT);
        drawLargeTinyText(dc, CX, DATE_Y, text, true);
    }

    // -----------------------------------------------------------------------
    //  Seven day history persistence
    // -----------------------------------------------------------------------
    private function chartValue() as Number {
        if (_chartMetric == METRIC_STEPS)  { return _steps; }
        if (_chartMetric == METRIC_CAL)    { return _calories; }
        if (_chartMetric == METRIC_FLOORS) { return _floors; }
        if (_chartMetric == METRIC_ACTIVE) { return _activeMin; }
        return _distM;
    }

    //! Keep the original distance keys so an existing install does not lose its
    //! week of data; other metrics get their own small history.
    private function histValuesKey() as String {
        if (_chartMetric == METRIC_DIST) { return "weekM2"; }
        return "histV" + _chartMetric.format("%d");
    }

    private function histDayKey() as String {
        if (_chartMetric == METRIC_DIST) { return "weekKey2"; }
        return "histK" + _chartMetric.format("%d");
    }

    private function updateWeek() as Void {
        if (_chartMetric == METRIC_NONE) {
            return;
        }

        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var key = (info.year * 10000) + (info.month * 100) + info.day;
        // Gregorian day_of_week is 1 = Sunday ... 7 = Saturday.
        var col = info.day_of_week - 2;           // Monday = 0 ... Sunday = 6
        if (col < 0) { col = 6; }
        var value = chartValue();

        if (_weekKey == 0) {
            _weekKey = key;
            _weekCol = col;
            _weekV[col] = value;
            saveWeek();
            return;
        }

        if (key != _weekKey) {
            var days = dayDiff(_weekKey, key);
            if (days <= 0 || days >= 7) {
                for (var i = 0; i < 7; i++) {
                    _weekV[i] = 0;
                }
            } else {
                for (var i = 0; i < 7 - days; i++) {
                    _weekV[i] = _weekV[i + days];
                }
                for (var j = 7 - days; j < 7; j++) {
                    _weekV[j] = 0;
                }
            }
            _weekKey = key;
            _weekCol = col;
            _weekV[col] = value;
            saveWeek();
            return;
        }

        _weekCol = col;
        var delta = value - _weekV[col];
        _weekV[col] = value;
        if (delta > 250 || delta < -250) {
            saveWeek();
        }
    }

    private function dayDiff(oldKey as Number, newKey as Number) as Number {
        var oy = oldKey / 10000;
        var om = (oldKey % 10000) / 100;
        var od = oldKey % 100;
        var ny = newKey / 10000;
        var nm = (newKey % 10000) / 100;
        var nd = newKey % 100;

        var a = Gregorian.moment({:year => oy, :month => om, :day => od});
        var b = Gregorian.moment({:year => ny, :month => nm, :day => nd});
        return (b.value() - a.value()) / 86400;
    }

    private function saveWeek() as Void {
        try {
            Application.Storage.setValue(histValuesKey(), _weekV);
            Application.Storage.setValue(histDayKey(), _weekKey);
        } catch (e) {
        }
    }

    private function loadWeek() as Void {
        for (var i = 0; i < 7; i++) {
            _weekV[i] = 0;
        }
        _weekKey = 0;

        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        _weekCol = info.day_of_week - 2;           // Monday = 0 ... Sunday = 6
        if (_weekCol < 0) { _weekCol = 6; }

        if (_chartMetric == METRIC_NONE) {
            return;
        }

        try {
            var stored = Application.Storage.getValue(histValuesKey());
            if (stored instanceof Lang.Array) {
                var arr = stored as Lang.Array;
                for (var i = 0; i < 7; i++) {
                    if (i < arr.size()) {
                        var v = arr[i];
                        if (v instanceof Lang.Number) {
                            _weekV[i] = v as Number;
                        }
                    }
                }
            }
            var k = Application.Storage.getValue(histDayKey());
            if (k instanceof Lang.Number) {
                _weekKey = k;
            }
        } catch (e) {
        }
    }

    private function loadMaxHr() as Void {
        try {
            var zones = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC);
            if (zones != null && zones.size() >= 6) {
                var m = zones[5];
                if (m != null && m > 120) {
                    _maxHr = m;
                }
            }
        } catch (e) {
        }
    }
}


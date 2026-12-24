import Toybox.Application.Properties;
import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
//  Settings, shared between Garmin Connect and the on-device Customize menu.
//
//  Properties (resources/settings/properties.xml + settings.xml) are the source
//  of truth: Garmin Connect writes them directly, and the on-device menu writes
//  the same keys through Properties.setValue(). Storage mirrors are kept for
//  backwards compatibility with 1.1.x and migrated once on first launch.
// ---------------------------------------------------------------------------

const SET_KEY_CENTER = "dataCenter";
const SET_KEY_LEFT   = "dataLeft";
const SET_KEY_RIGHT  = "dataRight";
const SET_KEY_CHART  = "dataChart";
const SET_KEY_DATE   = "showDateBottom";
const SET_KEY_THEME  = "colorTheme";
const SET_KEY_MINI_LEFT  = "miniLeft";
const SET_KEY_MINI_RIGHT = "miniRight";
const SET_KEY_APP  = "appCheck";
const SET_KEY_MIGRATED = "mcSettingsMigrated";

const SET_ID_CENTER = 1;
const SET_ID_LEFT   = 2;
const SET_ID_RIGHT  = 3;
const SET_ID_CHART  = 4;
const SET_ID_DATE   = 5;
const SET_ID_THEME  = 6;
const SET_ID_MINI_LEFT  = 7;
const SET_ID_MINI_RIGHT = 8;
const SET_ID_APP  = 9;

// These match THEME_MIDNIGHT / THEME_SUNSET / THEME_AURORA in FR165WatchView.mc.
// They use a SET_ prefix here because Monkey C constants are project-wide.
const SET_THEME_MIDNIGHT = 0;
const SET_THEME_SUNSET = 1;
const SET_THEME_AURORA = 2;

const METRIC_NONE   = -1;
const METRIC_STEPS  = 0;
const METRIC_DIST   = 1;
const METRIC_HR     = 2;
const METRIC_CAL    = 3;
const METRIC_FLOORS = 4;
const METRIC_ACTIVE = 5;
const METRIC_BATTERY = 6;
const METRIC_APP = 7;
const METRIC_STRESS = 8;
const METRIC_BODY_BATTERY = 9;
const METRIC_SLEEP = 10;
const METRIC_WEATHER = 11;

// App-check targets are fixed Connect IQ store IDs: SDK 9.3 can test one known
// app with System.isAppInstalled() but cannot enumerate installed apps.
const SET_APP_SPOTIFY = 0;
const SET_APP_READINESS = 1;
const SET_APP_YOUTUBE = 2;
const SET_APP_STRAVA = 3;

// Property ids and defaults must stay in sync with properties.xml.
const SET_KEYS = [SET_KEY_CENTER, SET_KEY_LEFT, SET_KEY_RIGHT, SET_KEY_CHART,
                  SET_KEY_DATE, SET_KEY_THEME, SET_KEY_MINI_LEFT,
                  SET_KEY_MINI_RIGHT, SET_KEY_APP];
const SET_DEFAULTS = [METRIC_STEPS, METRIC_HR, METRIC_DIST, METRIC_DIST,
                      1, SET_THEME_MIDNIGHT, METRIC_FLOORS, METRIC_ACTIVE,
                      SET_APP_SPOTIFY];

//! Copy 1.1.x Storage choices into Properties once. A property that has
//! already been changed in Garmin Connect is never overwritten.
function fr165MigrateStorage() as Void {
    try {
        var done = Storage.getValue(SET_KEY_MIGRATED);
        if (done instanceof Lang.Number && (done as Number) == 1) {
            return;
        }
    } catch (e) {
        return;
    }

    for (var i = 0; i < SET_KEYS.size(); i++) {
        var key = SET_KEYS[i] as String;
        var def = SET_DEFAULTS[i] as Number;
        try {
            var old = Storage.getValue(key);
            if (old instanceof Lang.Number) {
                var current = Properties.getValue(key);
                if (!(current instanceof Lang.Number) || (current as Number) == def) {
                    Properties.setValue(key, old as Number);
                }
            }
        } catch (e) {
            // Missing Storage or property: keep the declared default.
        }
    }

    try {
        Storage.setValue(SET_KEY_MIGRATED, 1);
    } catch (e) {
    }
}

function fr165StoredNumber(key as String, fallback as Number) as Number {
    fr165MigrateStorage();
    try {
        var value = Properties.getValue(key);
        if (value instanceof Lang.Number) {
            return value as Number;
        }
    } catch (e) {
    }
    try {
        var legacy = Storage.getValue(key);
        if (legacy instanceof Lang.Number) {
            return legacy as Number;
        }
    } catch (e) {
    }
    return fallback;
}

//! Write both stores so Garmin Connect and the on-device menu stay aligned.
function fr165SetNumber(key as String, value as Number) as Void {
    try {
        Properties.setValue(key, value);
    } catch (e) {
    }
    try {
        Storage.setValue(key, value);
    } catch (e) {
    }
}

function fr165ShowDate() as Boolean {
    return fr165StoredNumber(SET_KEY_DATE, 1) == 1;
}

//! Stored theme index, clamped to the three palettes compiled into the app.
function fr165Theme() as Number {
    var value = fr165StoredNumber(SET_KEY_THEME, SET_THEME_MIDNIGHT);
    if (value == SET_THEME_SUNSET) { return SET_THEME_SUNSET; }
    if (value == SET_THEME_AURORA) { return SET_THEME_AURORA; }
    return SET_THEME_MIDNIGHT;
}

function fr165ThemeName(theme as Number) as String {
    if (theme == SET_THEME_SUNSET) { return "Sunset"; }
    if (theme == SET_THEME_AURORA) { return "Aurora"; }
    return "Midnight";
}

//! Stored app-check target, clamped to the four store IDs offered in the menu.
function fr165AppTarget() as Number {
    var value = fr165StoredNumber(SET_KEY_APP, SET_APP_SPOTIFY);
    if (value >= SET_APP_SPOTIFY && value <= SET_APP_STRAVA) {
        return value;
    }
    return SET_APP_SPOTIFY;
}

function fr165AppName(target as Number) as String {
    if (target == SET_APP_READINESS) { return "Readiness+"; }
    if (target == SET_APP_YOUTUBE)   { return "YouTube"; }
    if (target == SET_APP_STRAVA)    { return "Strava"; }
    return "Spotify";
}

function fr165AppUri(target as Number) as String {
    if (target == SET_APP_READINESS) {
        return "store-id://5a63426b-1c1e-4923-a287-97a02d7f1045";
    }
    if (target == SET_APP_YOUTUBE) {
        return "store-id://b841615b-6b4c-4425-a912-377827866362";
    }
    if (target == SET_APP_STRAVA) {
        return "store-id://6b53eedd-bf67-4c18-a2d6-af1d59518357";
    }
    return "store-id://30c6c876-ba43-4cbb-b4c7-03583a7cb66b";
}

//! A mini slot accepts any metric used by the main cards, plus Off. Stale or
//! hand-edited property values fall back to the caller's default.
function fr165MiniMetric(key as String, fallback as Number) as Number {
    var value = fr165StoredNumber(key, fallback);
    var options = fr165Options(SET_ID_CENTER);
    for (var i = 0; i < options.size(); i++) {
        if (options[i] == value) { return value; }
    }
    return fallback;
}

function fr165MetricName(metric as Number) as String {
    if (metric == METRIC_STEPS)  { return "Steps"; }
    if (metric == METRIC_DIST)   { return "Distance"; }
    if (metric == METRIC_HR)     { return "Heart rate"; }
    if (metric == METRIC_CAL)    { return "Calories"; }
    if (metric == METRIC_FLOORS) { return "Floors"; }
    if (metric == METRIC_ACTIVE) { return "Active min"; }
    if (metric == METRIC_BATTERY) { return "Battery"; }
    if (metric == METRIC_APP) { return "App check"; }
    if (metric == METRIC_STRESS) { return "Stress"; }
    if (metric == METRIC_BODY_BATTERY) { return "Body Battery"; }
    if (metric == METRIC_SLEEP) { return "Sleep"; }
    if (metric == METRIC_WEATHER) { return "Weather"; }
    return "Off";
}

function fr165SlotKey(slot as Number) as String {
    if (slot == SET_ID_CENTER) { return SET_KEY_CENTER; }
    if (slot == SET_ID_LEFT)   { return SET_KEY_LEFT; }
    if (slot == SET_ID_RIGHT)  { return SET_KEY_RIGHT; }
    if (slot == SET_ID_MINI_LEFT)  { return SET_KEY_MINI_LEFT; }
    if (slot == SET_ID_MINI_RIGHT) { return SET_KEY_MINI_RIGHT; }
    return SET_KEY_CHART;
}

function fr165Options(slot as Number) as Array<Number> {
    if (slot == SET_ID_CHART) {
        return [METRIC_DIST, METRIC_STEPS, METRIC_CAL, METRIC_FLOORS,
                METRIC_ACTIVE, METRIC_NONE];
    }
    return [METRIC_STEPS, METRIC_DIST, METRIC_HR, METRIC_CAL, METRIC_FLOORS,
            METRIC_ACTIVE, METRIC_BATTERY, METRIC_APP, METRIC_STRESS,
            METRIC_BODY_BATTERY, METRIC_SLEEP, METRIC_WEATHER, METRIC_NONE];
}

function fr165DefaultMetric(slot as Number) as Number {
    if (slot == SET_ID_CENTER) { return METRIC_STEPS; }
    if (slot == SET_ID_LEFT)   { return METRIC_HR; }
    if (slot == SET_ID_RIGHT)  { return METRIC_DIST; }
    return METRIC_DIST;
}

function fr165NextMetric(slot as Number, current as Number) as Number {
    var options = fr165Options(slot);
    var count = options.size();
    for (var i = 0; i < count; i++) {
        if (options[i] == current) {
            return options[(i + 1) % count];
        }
    }
    return options[0];
}

function fr165MenuEntry(label as String, metric as Number, id as Number) as WatchUi.MenuItem {
    return new WatchUi.MenuItem(label, fr165MetricName(metric), id, null);
}

//! The customize screen. The Forerunner 165 opens this menu directly from the
//! Watch Face > Customize flow, so there is no extra "press MENU" landing
//! screen between the user and the Theme row.
class FR165DataMenu extends WatchUi.Menu2 {

    function initialize() {
        Menu2.initialize({:title => "Choose data"});

        addItem(fr165MenuEntry("Middle",
            fr165StoredNumber(SET_KEY_CENTER, fr165DefaultMetric(SET_ID_CENTER)),
            SET_ID_CENTER));
        addItem(fr165MenuEntry("Left",
            fr165StoredNumber(SET_KEY_LEFT, fr165DefaultMetric(SET_ID_LEFT)),
            SET_ID_LEFT));
        addItem(fr165MenuEntry("Right",
            fr165StoredNumber(SET_KEY_RIGHT, fr165DefaultMetric(SET_ID_RIGHT)),
            SET_ID_RIGHT));
        addItem(fr165MenuEntry("Week bars",
            fr165StoredNumber(SET_KEY_CHART, fr165DefaultMetric(SET_ID_CHART)),
            SET_ID_CHART));
        addItem(new WatchUi.MenuItem("Date",
            fr165ShowDate() ? "Bottom" : "Off", SET_ID_DATE, null));
        addItem(new WatchUi.MenuItem("Theme",
            fr165ThemeName(fr165Theme()), SET_ID_THEME, null));
        addItem(fr165MenuEntry("Mini left",
            fr165MiniMetric(SET_KEY_MINI_LEFT, METRIC_FLOORS), SET_ID_MINI_LEFT));
        addItem(fr165MenuEntry("Mini right",
            fr165MiniMetric(SET_KEY_MINI_RIGHT, METRIC_ACTIVE), SET_ID_MINI_RIGHT));
        addItem(new WatchUi.MenuItem("App check",
            fr165AppName(fr165AppTarget()), SET_ID_APP, null));
    }
}

class FR165DataMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _menu as WatchUi.Menu2;

    function initialize(menu as WatchUi.Menu2) {
        Menu2InputDelegate.initialize();
        _menu = menu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (!(id instanceof Lang.Number)) {
            return;
        }

        var slot = id as Number;
        var index = _menu.findItemById(slot);
        if (index < 0) {
            return;
        }

        var updated;
        if (slot == SET_ID_THEME) {
            var currentTheme = fr165Theme();
            var nextTheme = currentTheme == SET_THEME_AURORA
                            ? SET_THEME_MIDNIGHT : currentTheme + 1;
            fr165SetNumber(SET_KEY_THEME, nextTheme);
            updated = new WatchUi.MenuItem("Theme", fr165ThemeName(nextTheme),
                                           slot, null);
        } else if (slot == SET_ID_DATE) {
            var show = fr165ShowDate() ? 0 : 1;
            fr165SetNumber(SET_KEY_DATE, show);
            updated = new WatchUi.MenuItem("Date", show == 1 ? "Bottom" : "Off",
                                           slot, null);
        } else if (slot == SET_ID_APP) {
            var nextTarget = (fr165AppTarget() + 1) % 4;
            fr165SetNumber(SET_KEY_APP, nextTarget);
            updated = new WatchUi.MenuItem("App check",
                                           fr165AppName(nextTarget), slot, null);
        } else {
            var key = fr165SlotKey(slot);
            var fallback = fr165DefaultMetric(slot);
            if (slot == SET_ID_MINI_LEFT)  { fallback = METRIC_FLOORS; }
            if (slot == SET_ID_MINI_RIGHT) { fallback = METRIC_ACTIVE; }
            var next = fr165NextMetric(slot, fr165StoredNumber(key, fallback));
            fr165SetNumber(key, next);
            updated = fr165MenuEntry(item.getLabel(), next, slot);
        }

        _menu.updateItem(updated, index);
        _menu.setFocus(index);
        WatchUi.requestUpdate();
    }
}

import Toybox.Application.Storage;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
//  On-device data settings.
//
//  A Connect IQ watch face cannot receive a normal button press or a screen tap:
//  the watch firmware owns those events. It can, however, expose a settings
//  view that the user opens with a long press on the face. These items let the
//  wearer choose what each of the three cards and the weekly chart shows.
// ---------------------------------------------------------------------------

const SET_KEY_CENTER = "dataCenter";
const SET_KEY_LEFT   = "dataLeft";
const SET_KEY_RIGHT  = "dataRight";
const SET_KEY_CHART  = "dataChart";
const SET_KEY_DATE   = "showDateBottom";

const SET_ID_CENTER = 1;
const SET_ID_LEFT   = 2;
const SET_ID_RIGHT  = 3;
const SET_ID_CHART  = 4;
const SET_ID_DATE   = 5;

const METRIC_NONE   = -1;
const METRIC_STEPS  = 0;
const METRIC_DIST   = 1;
const METRIC_HR     = 2;
const METRIC_CAL    = 3;
const METRIC_FLOORS = 4;
const METRIC_ACTIVE = 5;

function fr165StoredNumber(key as String, fallback as Number) as Number {
    try {
        var value = Storage.getValue(key);
        if (value instanceof Lang.Number) {
            return value as Number;
        }
    } catch (e) {
    }
    return fallback;
}

function fr165ShowDate() as Boolean {
    return fr165StoredNumber(SET_KEY_DATE, 1) == 1;
}

function fr165MetricName(metric as Number) as String {
    if (metric == METRIC_STEPS)  { return "Steps"; }
    if (metric == METRIC_DIST)   { return "Distance"; }
    if (metric == METRIC_HR)     { return "Heart rate"; }
    if (metric == METRIC_CAL)    { return "Calories"; }
    if (metric == METRIC_FLOORS) { return "Floors"; }
    if (metric == METRIC_ACTIVE) { return "Active min"; }
    return "Off";
}

function fr165SlotKey(slot as Number) as String {
    if (slot == SET_ID_CENTER) { return SET_KEY_CENTER; }
    if (slot == SET_ID_LEFT)   { return SET_KEY_LEFT; }
    if (slot == SET_ID_RIGHT)  { return SET_KEY_RIGHT; }
    return SET_KEY_CHART;
}

function fr165Options(slot as Number) as Array<Number> {
    if (slot == SET_ID_CHART) {
        return [METRIC_DIST, METRIC_STEPS, METRIC_CAL, METRIC_FLOORS,
                METRIC_ACTIVE, METRIC_NONE];
    }
    return [METRIC_STEPS, METRIC_DIST, METRIC_HR, METRIC_CAL, METRIC_FLOORS,
            METRIC_ACTIVE, METRIC_NONE];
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

//! Simple landing view. On the watch this is reached from the long-press menu.
class FR165SettingsView extends WatchUi.View {

    function initialize() {
        View.initialize();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, (dc.getHeight() / 2) - 16,
                    Graphics.FONT_SMALL, "Face data",
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(dc.getWidth() / 2, (dc.getHeight() / 2) + 20,
                    Graphics.FONT_XTINY, "Press MENU to choose",
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class FR165SettingsDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function openMenu() as Boolean {
        var menu = new FR165DataMenu();
        WatchUi.pushView(menu, new FR165DataMenuDelegate(menu), WatchUi.SLIDE_IMMEDIATE);
        return true;
    }

    function onMenu() as Boolean {
        return openMenu();
    }

    function onSelect() as Boolean {
        return openMenu();
    }
}

//! Selecting an item advances that field to its next option and updates the
//! sub-label in place, so the whole configuration stays on one short screen.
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
        if (slot == SET_ID_DATE) {
            var show = fr165ShowDate() ? 0 : 1;
            Storage.setValue(SET_KEY_DATE, show);
            updated = new WatchUi.MenuItem("Date", show == 1 ? "Bottom" : "Off",
                                           slot, null);
        } else {
            var key = fr165SlotKey(slot);
            var next = fr165NextMetric(slot,
                fr165StoredNumber(key, fr165DefaultMetric(slot)));
            Storage.setValue(key, next);
            updated = fr165MenuEntry(item.getLabel(), next, slot);
        }

        _menu.updateItem(updated, index);
        _menu.setFocus(index);
        WatchUi.requestUpdate();
    }
}

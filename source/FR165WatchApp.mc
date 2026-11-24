import Toybox.Application;
import Toybox.WatchUi;
import Toybox.Lang;

//! Forerunner 165 / 165 Music resource watch face.
class FR165WatchApp extends Application.AppBase {

    private var _view as FR165WatchView or Null;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        _view = new FR165WatchView();
        var view = _view as FR165WatchView;
        return [view];
    }

    //! Long-press settings, where the wearer chooses which data each card shows.
    function getSettingsView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] or Null {
        return [new FR165SettingsView(), new FR165SettingsDelegate()];
    }

    //! SDK 9.3 calls AppBase (not WatchUi.View) when settings change while the
    //! app is running. Reload the retained face so the theme applies immediately.
    function onSettingsChanged() as Void {
        if (_view != null) {
            var view = _view as FR165WatchView;
            view.reloadSettings();
        }
        WatchUi.requestUpdate();
    }
}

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

    //! Customize flow, where the wearer chooses which data each card shows and
    //! cycles the colour theme. Return the data menu directly: the FR165 has no
    //! MENU-labelled button for an intermediate "press MENU" landing screen.
    function getSettingsView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] or Null {
        var menu = new FR165DataMenu();
        return [menu, new FR165DataMenuDelegate(menu)]
               as [WatchUi.Views, WatchUi.InputDelegates];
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

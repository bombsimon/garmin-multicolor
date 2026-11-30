import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! Application entry point, creating the watch face view.
class GarminMulticolorApp extends Application.AppBase {
    //! Creates the application.
    function initialize() {
        AppBase.initialize();
    }

    //! Called when the application starts, nothing to restore.
    function onStart(state as Dictionary?) as Void {}

    //! Called when the application exits, nothing to save.
    function onStop(state as Dictionary?) as Void {}

    //! Returns the watch face view shown on start.
    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new GarminMulticolorView()];
    }
}

//! Returns the running application instance.
function getApp() as GarminMulticolorApp {
    return Application.getApp() as GarminMulticolorApp;
}

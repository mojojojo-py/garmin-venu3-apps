import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class DataFaceApp extends Application.AppBase {

    private var _view as DataFaceView?;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        _view = new DataFaceView();
        return [_view];
    }

    // Called when the user changes the accent colour in Garmin Connect.
    function onSettingsChanged() as Void {
        if (_view != null) {
            _view.loadSettings();
        }
        WatchUi.requestUpdate();
    }
}

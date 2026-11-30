import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Screen positions and sizes in pixels, loaded from the layout JSON of the device's resolution.
//! The same file drives the background generator, so shapes in the bitmap and live drawing line up.
class ScreenLayout {
    var timeCenterX as Number;
    var timeCenterY as Number;
    var timeOutlineWidth as Number;
    var timeShadowOffset as Number;

    var dateCenterX as Number;
    var dateCenterY as Number;
    var dateRotationRadians as Float;

    var secondsHandLength as Number;
    var secondsHandWidth as Number;

    var heartRateBoxX as Number;
    var heartRateBoxY as Number;
    var heartRateBoxWidth as Number;
    var heartRateBoxHeight as Number;
    var heartRateTextCenterX as Number;
    var heartRateTextCenterY as Number;
    var heartIconCenterX as Number;
    var heartIconCenterY as Number;
    var heartIconSize as Number;

    var batteryTextCenterX as Number;
    var batteryTextCenterY as Number;

    var stepsTextCenterX as Number;
    var stepsTextCenterY as Number;

    //! How far the always-on time wanders, so the same pixels are not lit all night.
    var burnInShiftRange as Number;

    //! Loads and unpacks the layout resource.
    function initialize() {
        var layout = WatchUi.loadResource(
            Rez.JsonData.Layout
        ) as Dictionary<String, Dictionary<String, Numeric>>;
        var time = layout["time"] as Dictionary<String, Numeric>;
        var banner = layout["banner"] as Dictionary<String, Numeric>;
        var date = layout["date"] as Dictionary<String, Numeric>;
        var secondsHand = layout["secondsHand"] as Dictionary<String, Numeric>;
        var heartRate = layout["heartRate"] as Dictionary<String, Numeric>;
        var battery = layout["battery"] as Dictionary<String, Numeric>;
        var steps = layout["steps"] as Dictionary<String, Numeric>;
        var alwaysOn = layout["alwaysOn"] as Dictionary<String, Numeric>;

        timeCenterX = time["centerX"] as Number;
        timeCenterY = time["centerY"] as Number;
        timeOutlineWidth = time["outlineWidth"] as Number;
        timeShadowOffset = time["shadowOffset"] as Number;

        dateCenterX = date["centerX"] as Number;
        dateCenterY = date["centerY"] as Number;
        // The date follows the banner, so its tilt is the angle of the banner's slope.
        dateRotationRadians = Math.atan(banner["slope"] as Float).toFloat();

        secondsHandLength = secondsHand["length"] as Number;
        secondsHandWidth = secondsHand["width"] as Number;

        heartRateBoxX = heartRate["boxX"] as Number;
        heartRateBoxY = heartRate["boxY"] as Number;
        heartRateBoxWidth = heartRate["boxWidth"] as Number;
        heartRateBoxHeight = heartRate["boxHeight"] as Number;
        heartRateTextCenterX = heartRate["textCenterX"] as Number;
        heartRateTextCenterY = heartRate["textCenterY"] as Number;
        heartIconCenterX = heartRate["iconCenterX"] as Number;
        heartIconCenterY = heartRate["iconCenterY"] as Number;
        heartIconSize = heartRate["iconSize"] as Number;

        batteryTextCenterX = battery["textCenterX"] as Number;
        batteryTextCenterY = battery["textCenterY"] as Number;

        stepsTextCenterX = steps["textCenterX"] as Number;
        stepsTextCenterY = steps["textCenterY"] as Number;

        burnInShiftRange = alwaysOn["burnInShiftRange"] as Number;
    }
}

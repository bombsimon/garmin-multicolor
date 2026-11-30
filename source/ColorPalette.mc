import Toybox.Lang;
import Toybox.WatchUi;

//! Colours as 0xRRGGBB, loaded from the palette JSON shared with the background generator.
class ColorPalette {
    var timeFill as Number;
    var timeOutline as Number;
    var timeShadow as Number;
    var dateText as Number;
    var secondsHand as Number;
    var heartRateBox as Number;
    var heartRateText as Number;
    //! Gradient colour behind the heart rate box, text cannot be drawn translucent so it is pre-mixed with this.
    var heartRateUnderlay as Number;
    var batteryText as Number;
    var stepsText as Number;

    //! Loads and unpacks the palette resource.
    function initialize() {
        var palette = WatchUi.loadResource(Rez.JsonData.Palette) as Dictionary<String, Object>;
        var time = palette["time"] as Dictionary<String, String>;
        var date = palette["date"] as Dictionary<String, String>;
        var secondsHandColors = palette["secondsHand"] as Dictionary<String, String>;
        var heartRate = palette["heartRate"] as Dictionary<String, String>;
        var battery = palette["battery"] as Dictionary<String, String>;
        var steps = palette["steps"] as Dictionary<String, String>;

        timeFill = HexColor.parse(time["fill"] as String);
        timeOutline = HexColor.parse(time["outline"] as String);
        timeShadow = HexColor.parse(time["shadow"] as String);
        dateText = HexColor.parse(date["text"] as String);
        secondsHand = HexColor.parse(secondsHandColors["fill"] as String);
        heartRateBox = HexColor.parse(heartRate["box"] as String);
        heartRateText = HexColor.parse(heartRate["text"] as String);
        heartRateUnderlay = HexColor.parse(heartRate["underlay"] as String);
        batteryText = HexColor.parse(battery["text"] as String);
        stepsText = HexColor.parse(steps["text"] as String);
    }
}

//! Parsing for colours written as strings, since JSON has no hex number literals.
module HexColor {
    //! Converts a "#RRGGBB" string to a 0xRRGGBB number, falling back to black when malformed.
    function parse(color as String) as Number {
        var digits = color.substring(1, color.length());
        var value = digits != null ? digits.toNumberWithBase(16) : null;

        return value != null ? value : 0x000000;
    }
}

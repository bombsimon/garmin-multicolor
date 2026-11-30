import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Test;

(:test)
function screenLayoutLoadsResolutionValues(logger as Logger) as Boolean {
    var layout = new ScreenLayout();

    Test.assertEqual(layout.timeCenterX, System.getDeviceSettings().screenWidth / 2);
    Test.assert(layout.secondsHandLength > 0);

    return true;
}

(:test)
function screenLayoutTiltsDateAlongBanner(logger as Logger) as Boolean {
    var layout = new ScreenLayout();

    // The banner rises to the right, so the date is rotated counter-clockwise.
    Test.assert(layout.dateRotationRadians < 0);
    Test.assert(layout.dateRotationRadians > -Math.PI / 4);

    return true;
}

(:test)
function screenLayoutKeepsHeartRateInsideItsBox(logger as Logger) as Boolean {
    var layout = new ScreenLayout();
    var boxRight = layout.heartRateBoxX + layout.heartRateBoxWidth;
    var boxBottom = layout.heartRateBoxY + layout.heartRateBoxHeight;

    Test.assert(layout.heartIconCenterX > layout.heartRateBoxX && layout.heartIconCenterX < boxRight);
    Test.assert(layout.heartRateTextCenterX > layout.heartRateBoxX && layout.heartRateTextCenterX < boxRight);
    Test.assert(layout.heartRateTextCenterY > layout.heartRateBoxY && layout.heartRateTextCenterY < boxBottom);

    return true;
}

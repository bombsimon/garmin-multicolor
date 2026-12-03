import Toybox.Lang;
import Toybox.Test;

(:test)
function opacityAtFadesInAndOut(logger as Logger) as Boolean {
    Test.assertEqual(HeartRateFade.opacityAt(0), 0);
    Test.assertEqual(HeartRateFade.opacityAt(250), 85);
    Test.assertEqual(HeartRateFade.opacityAt(600), 170);
    Test.assertEqual(HeartRateFade.opacityAt(750), 255);
    Test.assertEqual(HeartRateFade.opacityAt(1250), 170);
    Test.assertEqual(HeartRateFade.opacityAt(1999), 0);

    return true;
}

(:test)
function opacityAtRepeatsEveryCycle(logger as Logger) as Boolean {
    Test.assertEqual(HeartRateFade.opacityAt(2750), HeartRateFade.opacityAt(750));

    return true;
}

(:test)
function opacityAtHandlesWrappedTimer(logger as Logger) as Boolean {
    Test.assertEqual(HeartRateFade.opacityAt(-250), 0);
    Test.assertEqual(HeartRateFade.opacityAt(-1250), 255);
    Test.assertEqual(HeartRateFade.opacityAt(-2147483647), 170);

    return true;
}

(:test)
function blendColorMixesChannels(logger as Logger) as Boolean {
    Test.assertEqual(HeartRateFade.blendColor(0x70F030, 0x2B6DFF, 255), 0x70F030);
    Test.assertEqual(HeartRateFade.blendColor(0x70F030, 0x2B6DFF, 0), 0x2B6DFF);
    Test.assertEqual(HeartRateFade.blendColor(0xFF0000, 0x000000, 85), 0x550000);

    return true;
}

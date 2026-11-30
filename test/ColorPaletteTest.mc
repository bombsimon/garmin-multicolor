import Toybox.Lang;
import Toybox.Test;

(:test)
function hexColorParsesRgbStrings(logger as Logger) as Boolean {
    Test.assertEqual(HexColor.parse("#F040F0"), 0xF040F0);
    Test.assertEqual(HexColor.parse("#000000"), 0x000000);
    Test.assertEqual(HexColor.parse("#ffffff"), 0xFFFFFF);

    return true;
}

(:test)
function hexColorFallsBackToBlack(logger as Logger) as Boolean {
    Test.assertEqual(HexColor.parse("#"), 0x000000);
    Test.assertEqual(HexColor.parse("#XYZ"), 0x000000);

    return true;
}

(:test)
function colorPaletteLoadsResource(logger as Logger) as Boolean {
    var palette = new ColorPalette();

    Test.assertEqual(palette.timeFill, 0xF040F0);
    Test.assertEqual(palette.heartRateBox, 0x000000);

    return true;
}

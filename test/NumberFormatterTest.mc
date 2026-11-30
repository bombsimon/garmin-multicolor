import Toybox.Lang;
import Toybox.Test;

(:test)
function withThousandsSeparatorGroupsDigits(logger as Logger) as Boolean {
    Test.assertEqual(NumberFormatter.withThousandsSeparator(0), "0");
    Test.assertEqual(NumberFormatter.withThousandsSeparator(999), "999");
    Test.assertEqual(NumberFormatter.withThousandsSeparator(4207), "4,207");
    Test.assertEqual(NumberFormatter.withThousandsSeparator(10000), "10,000");
    Test.assertEqual(NumberFormatter.withThousandsSeparator(1234567), "1,234,567");

    return true;
}

(:test)
function withThousandsSeparatorKeepsSign(logger as Logger) as Boolean {
    Test.assertEqual(NumberFormatter.withThousandsSeparator(-4207), "-4,207");

    return true;
}

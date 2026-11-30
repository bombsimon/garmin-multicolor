import Toybox.Lang;

//! Number formatting helpers for display text.
module NumberFormatter {
    //! Formats a number with commas between thousands, e.g. 4207 becomes "4,207".
    function withThousandsSeparator(value as Number) as String {
        var digits = value.abs().toString();
        var formatted = "";
        var digitCount = digits.length();

        for (var index = 0; index < digitCount; index++) {
            var digitsRemaining = digitCount - index;

            if (index > 0 && digitsRemaining % 3 == 0) {
                formatted += ",";
            }

            formatted += digits.substring(index, index + 1);
        }

        return value < 0 ? "-" + formatted : formatted;
    }
}

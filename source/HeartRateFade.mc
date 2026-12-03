import Toybox.Lang;

//! Timing and colour maths for the fading heart rate box.
module HeartRateFade {
    const STEP_DURATION_MILLISECONDS = 250;
    // Three steps in, a short hold, three steps out and a short pause.
    const OPACITY_STEPS = [0, 85, 170, 255, 255, 170, 85, 0] as Array<Number>;

    //! Returns the box opacity (0-255) for a millisecond timestamp, cycling through `OPACITY_STEPS`.
    function opacityAt(elapsedMilliseconds as Number) as Number {
        var stepCount = OPACITY_STEPS.size();
        // The system timer wraps to negative after about 25 days of uptime, and `%` keeps the sign.
        var stepIndex = ((elapsedMilliseconds / STEP_DURATION_MILLISECONDS) % stepCount + stepCount)
            % stepCount;

        return OPACITY_STEPS[stepIndex];
    }

    //! Mixes two 0xRRGGBB colours as if `foreground` were drawn over `background` with `opacity` (0-255).
    function blendColor(foreground as Number, background as Number, opacity as Number) as Number {
        var red = blendChannel((foreground >> 16) & 0xFF, (background >> 16) & 0xFF, opacity);
        var green = blendChannel((foreground >> 8) & 0xFF, (background >> 8) & 0xFF, opacity);
        var blue = blendChannel(foreground & 0xFF, background & 0xFF, opacity);

        return (red << 16) | (green << 8) | blue;
    }

    //! Mixes a single 0-255 colour channel, rounding to the nearest value.
    function blendChannel(foreground as Number, background as Number, opacity as Number) as Number {
        return (foreground * opacity + background * (255 - opacity) + 127) / 255;
    }
}

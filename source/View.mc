import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

//! The watch face, drawing live data on top of the pre-rendered background.
class GarminMulticolorView extends WatchUi.WatchFace {
    private var _background as BitmapResource?;
    private var _layout as ScreenLayout?;
    private var _palette as ColorPalette?;
    private var _dateLayer as BufferedBitmap?;
    private var _dateLayerText as String?;
    private var _isSleeping as Boolean = false;
    private var _animationTimer as Timer.Timer?;

    // Placeholders until the custom font exists, swap for WatchUi.loadResource(Rez.Fonts.*).
    private var _timeFont as FontType = Graphics.FONT_NUMBER_HOT;
    private var _dateFont as FontType = Graphics.FONT_MEDIUM;
    private var _heartRateFont as FontType = Graphics.FONT_SMALL;
    private var _batteryFont as FontType = Graphics.FONT_XTINY;
    private var _stepsFont as FontType = Graphics.FONT_XTINY;

    //! Creates the view; resources are loaded later in `onLayout`.
    function initialize() {
        WatchFace.initialize();
    }

    //! Loads the background bitmap, layout and colours once the view is attached to the screen.
    function onLayout(dc as Dc) as Void {
        _layout = new ScreenLayout();
        _palette = new ColorPalette();
        _background = WatchUi.loadResource(Rez.Drawables.Background) as BitmapResource;
    }

    //! Redraws the whole face, or only the minimal always-on time when asleep on an AMOLED display.
    function onUpdate(dc as Dc) as Void {
        var clockTime = System.getClockTime();
        var timeText = Lang.format("$1$:$2$", [clockTime.hour.format("%02d"), clockTime.min.format("%02d")]);

        if (_isSleeping && System.getDeviceSettings().requiresBurnInProtection) {
            drawAlwaysOn(dc, timeText, clockTime.min);

            return;
        }

        dc.drawBitmap(0, 0, _background as BitmapResource);
        if (!_isSleeping) {
            drawSecondsHand(dc, clockTime.sec);
        }

        drawDate(dc);

        drawTime(dc, timeText);
        drawBattery(dc);
        drawSteps(dc);
        // Last, since its translucent fill would otherwise carry over to later fill draws.
        drawHeartRate(dc);
    }

    //! Starts the fade animation when the face becomes visible.
    function onShow() as Void {
        startAnimation();
    }

    //! Stops the fade animation when the face is no longer visible.
    function onHide() as Void {
        stopAnimation();
    }

    //! Switches to the full face and animation when the user looks at the watch.
    function onExitSleep() as Void {
        _isSleeping = false;
        startAnimation();
        WatchUi.requestUpdate();
    }

    //! Switches to the low power always-on face and stops the animation.
    function onEnterSleep() as Void {
        _isSleeping = true;
        stopAnimation();
        WatchUi.requestUpdate();
    }

    //! Timer callback requesting a redraw for the next fade step.
    function onAnimationTick() as Void {
        WatchUi.requestUpdate();
    }

    //! Starts a timer redrawing the face at the fade step rate.
    //! The system only redraws once per second, the fade needs a faster tick while the screen is awake.
    private function startAnimation() as Void {
        if (_isSleeping || _animationTimer != null) {
            return;
        }

        var timer = new Timer.Timer();
        timer.start(method(:onAnimationTick), HeartRateFade.STEP_DURATION_MILLISECONDS, true);
        _animationTimer = timer;
    }

    //! Stops and releases the fade timer, if running.
    private function stopAnimation() as Void {
        if (_animationTimer != null) {
            (_animationTimer as Timer.Timer).stop();
            _animationTimer = null;
        }
    }

    //! Draws only the time outline on black, shifted a little each minute against burn-in.
    private function drawAlwaysOn(dc as Dc, timeText as String, minute as Number) as Void {
        var palette = _palette as ColorPalette;
        var layout = _layout as ScreenLayout;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var shiftX = minute % layout.burnInShiftRange - layout.burnInShiftRange / 2;
        var shiftY = ((minute / layout.burnInShiftRange) % 6) * 2 - 5;
        var x = layout.timeCenterX + shiftX;
        var y = layout.timeCenterY + shiftY;

        // Only the outline stays lit, a filled time would exceed the always-on pixel budget.
        drawTextOutline(dc, x, y, _timeFont, timeText, palette.timeOutline, 2);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, _timeFont, timeText, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! Draws the time with its blue shadow, green outline and pink fill.
    private function drawTime(dc as Dc, timeText as String) as Void {
        var palette = _palette as ColorPalette;
        var layout = _layout as ScreenLayout;
        var x = layout.timeCenterX;
        var y = layout.timeCenterY;
        var justification = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var shadowX = x + layout.timeShadowOffset;
        var shadowY = y + layout.timeShadowOffset;

        drawTextOutline(
            dc,
            shadowX,
            shadowY,
            _timeFont,
            timeText,
            palette.timeShadow,
            layout.timeOutlineWidth
        );
        drawTextOutline(dc, x, y, _timeFont, timeText, palette.timeOutline, layout.timeOutlineWidth);
        dc.setColor(palette.timeFill, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, _timeFont, timeText, justification);
    }

    //! Draws an outline by stamping the text in a ring around its position.
    //! A stand-in until the custom font has outlines built in.
    private function drawTextOutline(
        dc as Dc,
        x as Number,
        y as Number,
        font as FontType,
        text as String,
        color as Number,
        width as Number
    ) as Void {
        var justification = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var stampCount = 16;

        dc.setColor(color, Graphics.COLOR_TRANSPARENT);

        for (var stampIndex = 0; stampIndex < stampCount; stampIndex++) {
            var angle = (2 * Math.PI * stampIndex) / stampCount;
            var offsetX = Math.round(Math.cos(angle) * width).toNumber();
            var offsetY = Math.round(Math.sin(angle) * width).toNumber();
            dc.drawText(x + offsetX, y + offsetY, font, text, justification);
        }
    }

    //! Draws the date tilted along the banner, re-rendering the text only when the date changes.
    private function drawDate(dc as Dc) as Void {
        var palette = _palette as ColorPalette;
        var layout = _layout as ScreenLayout;
        var today = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var dateText = Lang.format("$1$ $2$!!!", [(today.day_of_week as String).toUpper(), today.day]);

        if (_dateLayer == null || !dateText.equals(_dateLayerText)) {
            _dateLayer = renderTextLayer(dc, dateText, _dateFont, palette.dateText);
            _dateLayerText = dateText;
        }

        var layer = _dateLayer as BufferedBitmap;
        var transform = new Graphics.AffineTransform();
        transform.rotate(layout.dateRotationRadians);
        transform.translate(-layer.getWidth() / 2.0, -layer.getHeight() / 2.0);

        dc.drawBitmap2(
            layout.dateCenterX,
            layout.dateCenterY,
            layer,
            {
                :transform  => transform,
                :filterMode => Graphics.FILTER_MODE_BILINEAR,
            }
        );
    }

    //! Renders text onto a transparent bitmap sized to fit it.
    //! Rotated text needs a bitmap since Dc cannot rotate text directly.
    private function renderTextLayer(
        dc as Dc,
        text as String,
        font as FontType,
        color as Number
    ) as BufferedBitmap {
        var dimensions = dc.getTextDimensions(text, font);
        var bitmapReference = Graphics.createBufferedBitmap({
            :width  => dimensions[0],
            :height => dimensions[1],
        });
        var bitmap = bitmapReference.get() as BufferedBitmap;
        var bitmapDc = bitmap.getDc();

        bitmapDc.setColor(Graphics.COLOR_TRANSPARENT, Graphics.COLOR_TRANSPARENT);
        bitmapDc.clear();
        bitmapDc.setColor(color, Graphics.COLOR_TRANSPARENT);
        bitmapDc.drawText(0, 0, font, text, Graphics.TEXT_JUSTIFY_LEFT);

        return bitmap;
    }

    //! Draws the seconds hand from the screen centre towards the current second.
    private function drawSecondsHand(dc as Dc, second as Number) as Void {
        var palette = _palette as ColorPalette;
        var layout = _layout as ScreenLayout;
        var angle = (second / 60.0) * 2 * Math.PI;
        var centerX = dc.getWidth() / 2;
        var centerY = dc.getHeight() / 2;
        var tipX = centerX + Math.sin(angle) * layout.secondsHandLength;
        var tipY = centerY - Math.cos(angle) * layout.secondsHandLength;

        dc.setColor(palette.secondsHand, Graphics.COLOR_TRANSPARENT);
        dc.setFill(opaque(palette.secondsHand));
        dc.setPenWidth(layout.secondsHandWidth);
        dc.drawLine(centerX, centerY, tipX, tipY);
        dc.fillCircle(tipX, tipY, layout.secondsHandWidth / 2);
        dc.setPenWidth(1);
    }

    //! Draws the heart rate box, icon and value at the current fade opacity.
    private function drawHeartRate(dc as Dc) as Void {
        var palette = _palette as ColorPalette;
        var layout = _layout as ScreenLayout;
        var opacity = _isSleeping ? 255 : HeartRateFade.opacityAt(System.getTimer());

        if (opacity == 0) {
            return;
        }

        var heartRate = readHeartRate();
        var heartRateText = heartRate == null ? "--" : heartRate.toString();
        var textColor = HeartRateFade.blendColor(palette.heartRateText, palette.heartRateUnderlay, opacity);

        dc.setFill(withOpacity(palette.heartRateBox, opacity));
        dc.fillRectangle(
            layout.heartRateBoxX,
            layout.heartRateBoxY,
            layout.heartRateBoxWidth,
            layout.heartRateBoxHeight
        );
        // Opaque and pre-mixed like the text, a translucent heart would show where its shapes overlap.
        dc.setFill(opaque(textColor));
        drawHeartIcon(dc);
        dc.setColor(textColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            layout.heartRateTextCenterX,
            layout.heartRateTextCenterY,
            _heartRateFont,
            heartRateText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    //! Fills a heart shape from two circles and a triangle using the current fill colour.
    private function drawHeartIcon(dc as Dc) as Void {
        var layout = _layout as ScreenLayout;
        var centerX = layout.heartIconCenterX;
        var centerY = layout.heartIconCenterY;
        var size = layout.heartIconSize;
        var lobeRadius = size / 4;
        var lobeY = centerY - lobeRadius;

        dc.fillCircle(centerX - lobeRadius, lobeY, lobeRadius);
        dc.fillCircle(centerX + lobeRadius, lobeY, lobeRadius);
        dc.fillPolygon([
            [centerX - size / 2, lobeY + 1],
            [centerX + size / 2, lobeY + 1],
            [centerX, centerY + size / 2],
        ]);
    }

    //! Converts a 0xRRGGBB colour to a fully opaque 0xAARRGGBB colour.
    private function opaque(color as Number) as Number {
        return withOpacity(color, 255);
    }

    //! Converts a 0xRRGGBB colour to 0xAARRGGBB with the given opacity (0-255).
    private function withOpacity(color as Number, opacity as Number) as Number {
        return Graphics.createColor(opacity, (color >> 16) & 0xFF, (color >> 8) & 0xFF, color & 0xFF);
    }

    //! Returns the current heart rate, falling back to the latest history sample, or null if none exists.
    private function readHeartRate() as Number? {
        var activityInfo = Activity.getActivityInfo();

        if (activityInfo != null && activityInfo.currentHeartRate != null) {
            return activityInfo.currentHeartRate;
        }

        var latestSample = ActivityMonitor.getHeartRateHistory(1, true).next();

        if (latestSample != null && latestSample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
            return latestSample.heartRate;
        }

        return null;
    }

    //! Draws the battery percentage inside the red box.
    private function drawBattery(dc as Dc) as Void {
        var palette = _palette as ColorPalette;
        var layout = _layout as ScreenLayout;
        var batteryPercent = System.getSystemStats().battery;
        var batteryText = Lang.format("BAT $1$%", [batteryPercent.format("%d")]);

        dc.setColor(palette.batteryText, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            layout.batteryTextCenterX,
            layout.batteryTextCenterY,
            _batteryFont,
            batteryText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    //! Draws today's steps and step goal on the yellow band.
    private function drawSteps(dc as Dc) as Void {
        var palette = _palette as ColorPalette;
        var layout = _layout as ScreenLayout;
        var activityMonitorInfo = ActivityMonitor.getInfo();
        var steps = activityMonitorInfo.steps;
        var stepGoal = activityMonitorInfo.stepGoal;
        var stepsText = Lang.format(
            "STEPS $1$/$2$",
            [
                NumberFormatter.withThousandsSeparator(steps == null ? 0 : steps),
                NumberFormatter.withThousandsSeparator(stepGoal == null ? 0 : stepGoal),
            ]
        );

        dc.setColor(palette.stepsText, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            layout.stepsTextCenterX,
            layout.stepsTextCenterY,
            _stepsFont,
            stepsText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }
}

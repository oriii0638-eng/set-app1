// מסך "התרגיל הבא": לפני הסט הראשון של כל תרגיל רואים איזה תרגיל מתחילים, כמה סטים, חזרות ומשקל
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class IntroView extends WatchUi.View {
    function initialize() {
        View.initialize();
    }

    function onUpdate(dc) {
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        H.center(dc, h * 0.16, Graphics.FONT_XTINY, S.ei == 0 ? H.tr("מתחילים עם", "FIRST EXERCISE") : H.tr("התרגיל הבא", "NEXT EXERCISE"), Graphics.COLOR_ORANGE);
        H.center(dc, h * 0.24, Graphics.FONT_XTINY, H.tr("תרגיל " + (S.ei + 1) + " מתוך " + S.exCount(), (S.ei + 1).toString() + " / " + S.exCount()), Graphics.COLOR_LT_GRAY);
        H.fit(dc, h * 0.39, h * 0.22, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, S.exName(S.ei), Graphics.COLOR_WHITE);
        H.center(dc, h * 0.55, Graphics.FONT_XTINY, S.exSummary(S.ei), Graphics.COLOR_LT_GRAY);
        H.center(dc, h * 0.63, Graphics.FONT_XTINY, H.tr("מנוחה " + Workout.restText(), "Rest " + Workout.restText()), Graphics.COLOR_DK_GRAY);
        H.pill(dc, h * 0.77, 0.56, H.tr("START לסט הראשון", "START set 1"));
    }
}

class IntroDelegate extends WatchUi.BehaviorDelegate {
    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onSelect() {
        WatchUi.popView(WatchUi.SLIDE_LEFT);
        return true;
    }

    function onBack() {
        Workout.exitMenu(true);
        return true;
    }

    function onTap(evt) {
        return onSelect();
    }
}

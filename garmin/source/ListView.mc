// תפריט משלנו (במקום Menu2 של המערכת), כדי שיעבוד גם בעברית עם הגופן המוטמע.
// items: מערך של [מזהה, כותרת, כותרת משנה או null]. בבחירה: סוגרים את התפריט וקוראים ל-cb עם המזהה.
// למעלה/למטה זזים, START בוחר, BACK סוגר.
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class ListView extends WatchUi.View {
    var title;
    var items;
    var sel = 0;
    var cb;

    function initialize(t, its, c) {
        View.initialize();
        title = t;
        items = its;
        cb = c;
    }

    function onUpdate(dc) {
        var w = dc.getWidth(), h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        H.center(dc, h * 0.15, Graphics.FONT_XTINY, title, Graphics.COLOR_ORANGE);
        for (var d = -1; d <= 2; d++) {
            var i = sel + d;
            if (i < 0 || i >= items.size()) { continue; }
            var it = items[i];
            var y = h * 0.52 + d * h * 0.17;
            if (d == 0) {
                dc.setColor(0x1E1E1E, Graphics.COLOR_TRANSPARENT);
                dc.fillRoundedRectangle(w * 0.1, y - h * 0.08, w * 0.8, h * 0.16, h * 0.04);
                dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
                dc.fillRoundedRectangle(H.he() ? w * 0.888 : w * 0.1, y - h * 0.08, w * 0.012, h * 0.16, w * 0.006);
                if (it[2] != null) {
                    H.center(dc, y - h * 0.025, Graphics.FONT_SMALL, it[1], Graphics.COLOR_WHITE);
                    H.center(dc, y + h * 0.04, Graphics.FONT_XTINY, it[2], Graphics.COLOR_LT_GRAY);
                } else {
                    H.center(dc, y, Graphics.FONT_SMALL, it[1], Graphics.COLOR_WHITE);
                }
            } else {
                H.center(dc, y, Graphics.FONT_XTINY, it[1], Graphics.COLOR_DK_GRAY);
            }
        }
    }
}

class ListDelegate extends WatchUi.InputDelegate {
    var v;

    function initialize(view) {
        InputDelegate.initialize();
        v = view;
    }

    // InputDelegate ולא BehaviorDelegate: ב-BehaviorDelegate נגיעה הופכת ל-onSelect לפני ש-onTap נקרא, ואז אין מיקום
    function onKey(evt) {
        var k = evt.getKey();
        if (k == WatchUi.KEY_ENTER) { return onSelect(); }
        if (k == WatchUi.KEY_UP) { return onPreviousPage(); }
        if (k == WatchUi.KEY_DOWN) { return onNextPage(); }
        if (k == WatchUi.KEY_ESC) { return onBack(); }
        return false;
    }

    function onSwipe(evt) {
        var d = evt.getDirection();
        if (d == WatchUi.SWIPE_RIGHT) { return onBack(); }
        if (d == WatchUi.SWIPE_DOWN) { return onPreviousPage(); }
        if (d == WatchUi.SWIPE_UP) { return onNextPage(); }
        return false;
    }

    function onNextPage() {
        if (v.sel < v.items.size() - 1) { v.sel++; WatchUi.requestUpdate(); }
        return true;
    }

    function onPreviousPage() {
        if (v.sel > 0) { v.sel--; WatchUi.requestUpdate(); }
        return true;
    }

    function onSelect() {
        var id = v.items[v.sel][0];
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        v.cb.invoke(id);
        return true;
    }

    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }

    // מסך מגע: נגיעה בשורה בוחרת אותה (השורות כמו ב-onUpdate: מרכז ב-52% מהגובה, מרווח 17%)
    function onTap(evt) {
        var y = evt.getCoordinates()[1];
        var h = System.getDeviceSettings().screenHeight;
        var d = ((y - h * 0.52) / (h * 0.17));
        var di = (d < 0) ? (d - 0.5).toNumber() : (d + 0.5).toNumber();
        if (di < -1 || di > 2) { return true; }
        var i = v.sel + di;
        if (i < 0 || i >= v.items.size()) { return true; }
        v.sel = i;
        return onSelect();
    }
}

module Pick {
    function open(title, items, cb) {
        var lv = new ListView(title, items, cb);
        WatchUi.pushView(lv, new ListDelegate(lv), WatchUi.SLIDE_UP);
    }
}

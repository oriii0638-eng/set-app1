// טיימר מנוחה בין סטים: רוטט בסוף. START או BACK מדלגים, למעלה/למטה מוסיפים או מורידים 15 שניות
import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class RestView extends WatchUi.View {
    var endAt = 0;
    var total = 90;
    var buzzed = false;

    function initialize(sec) {
        View.initialize();
        total = sec;
        endAt = S.now() + sec;
    }

    function onShow() {
        S.startTimer(method(:tick));
    }

    function onHide() {
        S.stopTimer();
    }

    function left() {
        var l = endAt - S.now();
        return (l < 0) ? 0 : l;
    }

    function tick() {
        if (left() == 0 && !buzzed) {
            buzzed = true;
            S.vibrate();
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return;
        }
        WatchUi.requestUpdate();
    }

    function add(s) {
        endAt += s;
        total += s;
        if (endAt < S.now() + 5) { endAt = S.now() + 5; }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc) {
        var w = dc.getWidth(), h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        var l = left();
        // טבעת התקדמות
        var pct = (total > 0) ? (l.toFloat() / total) : 0.0;
        dc.setPenWidth((w * 0.035).toNumber());
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(w / 2, h / 2, w / 2 - w * 0.05);
        dc.setColor(Graphics.COLOR_BLUE, Graphics.COLOR_TRANSPARENT);
        if (pct >= 0.995) {
            dc.drawCircle(w / 2, h / 2, w / 2 - w * 0.05);
        } else if (pct > 0.005) {
            var endDeg = 90 - (360 * pct).toNumber();
            if (endDeg < 0) { endDeg += 360; }
            dc.drawArc(w / 2, h / 2, w / 2 - w * 0.05, Graphics.ARC_CLOCKWISE, 90, endDeg);
        }
        H.center(dc, h * 0.28, Graphics.FONT_SMALL, "REST", Graphics.COLOR_LT_GRAY);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h * 0.48, Graphics.FONT_NUMBER_HOT, (l / 60).toString() + ":" + (l % 60).format("%02d"), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var e = S.curEx();
        H.center(dc, h * 0.66, Graphics.FONT_XTINY, "Next: set " + (S.si + 1), Graphics.COLOR_LT_GRAY);
        H.wrap(dc, h * 0.76, h * 0.12, Graphics.FONT_XTINY, S.exName(S.ei), Graphics.COLOR_WHITE);
    }
}

class RestDelegate extends WatchUi.BehaviorDelegate {
    var view;

    function initialize(v) {
        BehaviorDelegate.initialize();
        view = v;
    }

    function onSelect() {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }

    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }

    function onPreviousPage() {
        view.add(15);
        return true;
    }

    function onNextPage() {
        view.add(-15);
        return true;
    }
}

// סוף האימון: שומרים ב-Garmin Connect ושולחים לאפליקציית סט
class DoneView extends WatchUi.View {
    var status = "Saving...";
    var sent = false;
    var body = null;

    function initialize() {
        View.initialize();
        body = Workout.finish(true);
        if (body == null) {
            status = "No sets done. Nothing saved";
            sent = true;
        } else {
            send();
        }
    }

    function send() {
        status = "Sending to Set...";
        S.req(Communications.HTTP_REQUEST_METHOD_POST, "/api/watch/finish", body, method(:onSent));
    }

    function onSent(c, data) {
        if (c == 200) {
            Application.Storage.deleteValue("pending");
            status = "Saved to Set";
            sent = true;
            S.vibrate();
        } else if (c == 401) {
            status = "Watch not paired. Will send after pairing";
        } else {
            status = "No connection. Will send next time";
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc) {
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        H.center(dc, h * 0.25, Graphics.FONT_MEDIUM, "Great job!", Graphics.COLOR_WHITE);
        var sets = 0;
        if (S.done != null) {
            for (var i = 0; i < S.done.size(); i++) { sets += S.done[i].size(); }
        }
        H.center(dc, h * 0.42, Graphics.FONT_SMALL, sets.toString() + " sets", Graphics.COLOR_LT_GRAY);
        H.wrap(dc, h * 0.60, h * 0.2, Graphics.FONT_XTINY, status, Graphics.COLOR_ORANGE);
        H.center(dc, h * 0.82, Graphics.FONT_XTINY, "START", Graphics.COLOR_DK_GRAY);
    }
}

class DoneDelegate extends WatchUi.BehaviorDelegate {
    var view;

    function initialize(v) {
        BehaviorDelegate.initialize();
        view = v;
    }

    function onSelect() {
        var v = new HomeView();
        WatchUi.switchToView(v, new HomeDelegate(v), WatchUi.SLIDE_RIGHT);
        return true;
    }

    function onBack() {
        return onSelect();
    }
}

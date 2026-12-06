// טיימר מנוחה בין סטים: רוטט בסוף. START או BACK מדלגים, למעלה/למטה מוסיפים או מורידים 15 שניות
import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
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
        S.keepAwake();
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
        H.center(dc, h * 0.27, Graphics.FONT_SMALL, H.tr("מנוחה", "REST"), Graphics.COLOR_LT_GRAY);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h * 0.48, Graphics.FONT_NUMBER_HOT, (l / 60).toString() + ":" + (l % 60).format("%02d"), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        // מה הבא: הסט הבא באותו תרגיל, או תרגיל חדש
        var nsets = S.setsOf(S.curEx()).size(); if (nsets < 1) { nsets = 1; }
        var nextLbl = (S.si == 0) ? H.tr("התרגיל הבא", "NEXT EXERCISE") : H.tr("הבא: סט " + (S.si + 1) + " מתוך " + nsets, "NEXT: SET " + (S.si + 1) + " OF " + nsets);
        H.center(dc, h * 0.63, Graphics.FONT_XTINY, nextLbl, S.si == 0 ? Graphics.COLOR_ORANGE : Graphics.COLOR_LT_GRAY);
        H.wrap(dc, h * 0.71, h * 0.09, Graphics.FONT_XTINY, S.exName(S.ei), Graphics.COLOR_WHITE);
        H.center(dc, h * 0.79, Graphics.FONT_XTINY, S.targetText(), Graphics.COLOR_LT_GRAY);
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

    // BACK: תפריט יציאה מהירה. נגיעה במסך: דילוג על המנוחה
    function onBack() {
        Workout.exitMenu(true);
        return true;
    }

    function onTap(evt) {
        return onSelect();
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
    var st = :saving;   // :saving | :nosets | :sending | :saved | :unpaired | :offline
    var sent = false;
    var body = null;
    var dur = 0, hrAvg = 0, kcal = 0;

    function initialize() {
        View.initialize();
        body = Workout.finish(true);
        if (body != null) {
            dur = body["dur"];
            hrAvg = body["hr"];
            kcal = body["kcal"];
        }
        if (body == null) {
            st = :nosets;
            sent = true;
        } else {
            send();
        }
    }

    function send() {
        st = :sending;
        S.req(Communications.HTTP_REQUEST_METHOD_POST, "/api/watch/finish", body, method(:onSent));
    }

    function onSent(c, data) {
        if (c == 200) {
            Application.Storage.deleteValue("pending");
            st = :saved;
            sent = true;
            S.vibrate();
        } else if (c == 401) {
            st = :unpaired;
        } else {
            st = :offline;
        }
        WatchUi.requestUpdate();
    }

    function statusText() {
        if (st == :nosets) { return H.tr("לא סומנו סטים, לא נשמר", "No sets done. Nothing saved"); }
        if (st == :sending) { return H.tr("שולח לסט...", "Sending to Set..."); }
        if (st == :saved) { return H.tr("נשמר באפליקציית סט", "Saved to Set"); }
        if (st == :unpaired) { return H.tr("השעון לא מחובר. יישלח אחרי חיבור", "Watch not paired. Will send after pairing"); }
        if (st == :offline) { return H.tr("אין חיבור. יישלח בפעם הבאה", "No connection. Will send next time"); }
        return H.tr("שומר...", "Saving...");
    }

    function onUpdate(dc) {
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        H.center(dc, h * 0.19, Graphics.FONT_MEDIUM, H.tr("כל הכבוד!", "Great job!"), Graphics.COLOR_WHITE);
        var sets = 0, vol = 0.0, exs = 0;
        if (S.done != null) {
            for (var i = 0; i < S.done.size(); i++) {
                if (S.done[i].size() > 0) { exs++; }
                for (var j = 0; j < S.done[i].size(); j++) {
                    sets++;
                    vol += S.done[i][j]["kg"] * S.done[i][j]["reps"];
                }
            }
        }
        var mins = (dur / 60).toNumber();
        var l1 = exs.toString() + H.tr(exs == 1 ? " תרגיל" : " תרגילים", exs == 1 ? " exercise" : " exercises") + H.sep() + sets.toString() + H.tr(sets == 1 ? " סט" : " סטים", sets == 1 ? " set" : " sets");
        var l2 = mins.toString() + H.tr(" דקות", " min") + (vol > 0 ? H.sep() + vol.toNumber().toString() + H.tr(" ק״ג נפח", " kg volume") : "");
        H.center(dc, h * 0.32, Graphics.FONT_SMALL, l1, Graphics.COLOR_LT_GRAY);
        H.center(dc, h * 0.42, Graphics.FONT_XTINY, l2, Graphics.COLOR_LT_GRAY);
        if (hrAvg > 0 || kcal > 0) {
            var l3 = (hrAvg > 0 ? H.tr("דופק ממוצע " + hrAvg, "Avg HR " + hrAvg) : "") + (hrAvg > 0 && kcal > 0 ? H.sep() : "") + (kcal > 0 ? kcal.toString() + H.tr(" קלוריות", " kcal") : "");
            H.center(dc, h * 0.51, Graphics.FONT_XTINY, l3, Graphics.COLOR_DK_GRAY);
        }
        H.wrap(dc, h * 0.64, h * 0.14, Graphics.FONT_XTINY, statusText(), st == :saved ? Graphics.COLOR_GREEN : Graphics.COLOR_ORANGE);
        H.pill(dc, h * 0.8, 0.42, H.tr("START לסיום", "START"));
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

    // BACK במסך הסיכום יוצא מהאפליקציה. האימון כבר שמור, ואם לא נשלח הוא יישלח בפתיחה הבאה
    function onBack() {
        System.exit();
    }

    function onTap(evt) {
        return onSelect();
    }
}

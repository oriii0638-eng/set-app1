// מסך האימון: תרגיל, סט, יעד חזרות ומשקל, דופק וזמן.
// START: סיימתי את הסט. למעלה/למטה: חזרות +1/-1. החזקת UP (תפריט): משקל, דילוג, סיום.
import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

module Workout {
    function begin() {
        S.ei = 0;
        S.si = 0;
        S.done = [];
        for (var i = 0; i < S.exCount(); i++) { S.done.add([]); }
        S.start = S.now();
        S.loadSet();
        if (Toybox has :ActivityRecording) {
            try {
                S.session = ActivityRecording.createSession({
                    :name => "Set Strength",
                    :sport => Activity.SPORT_TRAINING,
                    :subSport => Activity.SUB_SPORT_STRENGTH_TRAINING
                });
                S.session.start();
            } catch (e) {
                S.session = null;
            }
        }
    }

    // סט הסתיים: שומרים אותו ועוברים הלאה. מחזיר true אם האימון נגמר
    function setDone() {
        S.done[S.ei].add({ "kg" => S.kg, "reps" => S.reps });
        if (S.session != null) { S.session.addLap(); }
        var total = S.setsOf(S.curEx()).size();
        if (total < 1) { total = 1; }
        if (S.si + 1 < total) {
            S.si++;
            S.loadSet();
            return false;
        }
        return nextEx();
    }

    function nextEx() {
        if (S.ei + 1 >= S.exCount()) { return true; }
        S.ei++;
        S.si = 0;
        S.loadSet();
        return false;
    }

    function restSec() {
        var r = S.curEx()["rest"];
        r = S.toNum(r, 90);
        return (r < 15) ? 15 : (r > 600 ? 600 : r);
    }

    function hr() {
        var a = Activity.getActivityInfo();
        return (a != null && a.currentHeartRate != null) ? a.currentHeartRate : 0;
    }

    function elapsed() {
        var s = S.now() - S.start;
        return (s / 60).format("%02d") + ":" + (s % 60).format("%02d");
    }

    // סיום: שומרים ב-Garmin Connect ושולחים לסט. אם אין חיבור, נשמר ויישלח בפתיחה הבאה
    function finish(save) {
        S.stopTimer();
        var info = Activity.getActivityInfo();
        var kcal = (info != null && info.calories != null) ? info.calories : 0;
        var hrAvg = (info != null && info.averageHeartRate != null) ? info.averageHeartRate : 0;
        if (S.session != null) {
            try {
                S.session.stop();
                if (save) { S.session.save(); } else { S.session.discard(); }
            } catch (e) {
            }
            S.session = null;
        }
        if (!save) { return null; }
        var ex = [];
        for (var i = 0; i < S.exCount(); i++) {
            if (S.done[i].size() > 0) {
                ex.add({ "name" => S.plan["ex"][i]["name"], "sets" => S.done[i] });
            }
        }
        if (ex.size() == 0) { return null; }
        var body = {
            "name" => S.plan["name"],
            "sk" => S.plan["sk"],
            "start" => S.start.toLong() * 1000l,
            "dur" => S.now() - S.start,
            "kcal" => kcal,
            "hr" => hrAvg,
            "ex" => ex
        };
        Application.Storage.setValue("pending", body);
        return body;
    }
}

class WorkoutView extends WatchUi.View {
    function initialize() {
        View.initialize();
    }

    function onShow() {
        S.startTimer(method(:tick));
    }

    function onHide() {
        S.stopTimer();
    }

    function tick() {
        WatchUi.requestUpdate();
    }

    function onUpdate(dc) {
        var w = dc.getWidth(), h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        var e = S.curEx();
        var total = S.setsOf(e).size();
        if (total < 1) { total = 1; }
        // שורה עליונה: זמן ודופק
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        var hr = Workout.hr();
        dc.drawText(w / 2, h * 0.12, Graphics.FONT_XTINY, Workout.elapsed() + (hr > 0 ? "   HR " + hr : ""), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        H.center(dc, h * 0.22, Graphics.FONT_XTINY, "תרגיל " + (S.ei + 1) + "/" + S.exCount(), Graphics.COLOR_ORANGE);
        H.wrap(dc, h * 0.36, h * 0.18, Graphics.FONT_SMALL, e["name"], Graphics.COLOR_WHITE);
        H.center(dc, h * 0.50, Graphics.FONT_XTINY, "סט " + (S.si + 1) + " מתוך " + total, Graphics.COLOR_LT_GRAY);
        // יעד: חזרות × משקל
        var kg = S.kgText(S.kg);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h * 0.65, Graphics.FONT_LARGE, S.reps.toString() + (kg.length() > 0 ? " x " + kg : ""), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        H.center(dc, h * 0.77, Graphics.FONT_XTINY, kg.length() > 0 ? "חזרות × ק\"ג" : "חזרות", Graphics.COLOR_DK_GRAY);
        dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(w * 0.3, h * 0.83, w * 0.4, h * 0.09, h * 0.045);
        H.center(dc, h * 0.875, Graphics.FONT_XTINY, "START סיימתי", Graphics.COLOR_BLACK);
    }
}

class WorkoutDelegate extends WatchUi.BehaviorDelegate {
    var view;

    function initialize(v) {
        BehaviorDelegate.initialize();
        view = v;
    }

    function onSelect() {
        var restS = Workout.restSec();
        var end = Workout.setDone();
        if (end) {
            askFinish();
        } else {
            var rv = new RestView(restS);
            WatchUi.pushView(rv, new RestDelegate(rv), WatchUi.SLIDE_LEFT);
        }
        return true;
    }

    function onPreviousPage() {
        if (S.reps < 99) { S.reps++; }
        WatchUi.requestUpdate();
        return true;
    }

    function onNextPage() {
        if (S.reps > 1) { S.reps--; }
        WatchUi.requestUpdate();
        return true;
    }

    // BACK לא יוצא מהאימון בטעות: פותח את התפריט
    function onBack() {
        return onMenu();
    }

    function onMenu() {
        var m = new WatchUi.Menu2({ :title => H.t("אימון") });
        m.addItem(new WatchUi.MenuItem(H.t("משקל +2.5"), S.kgText(S.kg), :kgUp, {}));
        m.addItem(new WatchUi.MenuItem(H.t("משקל -2.5"), S.kgText(S.kg), :kgDown, {}));
        m.addItem(new WatchUi.MenuItem(H.t("דלג לתרגיל הבא"), null, :skip, {}));
        m.addItem(new WatchUi.MenuItem(H.t("סיים ושמור"), null, :finish, {}));
        m.addItem(new WatchUi.MenuItem(H.t("בטל אימון"), H.t("בלי לשמור"), :discard, {}));
        WatchUi.pushView(m, new WorkoutMenuDelegate(), WatchUi.SLIDE_UP);
        return true;
    }

    function askFinish() {
        var dv = new DoneView();
        WatchUi.switchToView(dv, new DoneDelegate(dv), WatchUi.SLIDE_LEFT);
    }
}

class WorkoutMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        var id = item.getId();
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        if (id == :kgUp) {
            S.kg += 2.5;
        } else if (id == :kgDown) {
            S.kg = (S.kg > 2.5) ? S.kg - 2.5 : 0.0;
        } else if (id == :skip) {
            if (Workout.nextEx()) {
                var dv = new DoneView();
                WatchUi.switchToView(dv, new DoneDelegate(dv), WatchUi.SLIDE_LEFT);
                return;
            }
        } else if (id == :finish) {
            var dv2 = new DoneView();
            WatchUi.switchToView(dv2, new DoneDelegate(dv2), WatchUi.SLIDE_LEFT);
            return;
        } else if (id == :discard) {
            WatchUi.pushView(new WatchUi.Confirmation(H.t("לבטל בלי לשמור?")), new DiscardDelegate(), WatchUi.SLIDE_UP);
            return;
        }
        WatchUi.requestUpdate();
    }
}

class DiscardDelegate extends WatchUi.ConfirmationDelegate {
    function initialize() {
        ConfirmationDelegate.initialize();
    }

    function onResponse(r) {
        if (r == WatchUi.CONFIRM_YES) {
            Workout.finish(false);
            var v = new HomeView();
            WatchUi.switchToView(v, new HomeDelegate(v), WatchUi.SLIDE_RIGHT);
        }
        return true;
    }
}

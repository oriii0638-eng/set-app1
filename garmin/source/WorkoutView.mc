// מסך האימון: תרגיל, סט, יעד חזרות ומשקל, דופק וזמן.
// START: סיימתי את הסט. למעלה/למטה: חזרות +1/-1. החזקת UP (תפריט): משקל, דילוג, סיום.
import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

module Workout {
    function begin() {
        S.ei = 0;
        S.si = 0;
        S.done = [];
        for (var i = 0; i < S.exCount(); i++) { S.done.add([]); }
        S.start = S.now();
        S.loadSet();
        S.needIntro = true;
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
        S.needIntro = true;
        return false;
    }

    // נקודות התקדמות של הסטים בתרגיל: ירוק = בוצע, לבן = עכשיו, אפור = עוד מעט
    function dots(dc, y, total, cur) {
        var w = dc.getWidth();
        var r = (w * 0.012).toNumber(); if (r < 3) { r = 3; }
        var gap = r * 4;
        var x0 = w / 2 - ((total - 1) * gap) / 2;
        for (var i = 0; i < total && i < 12; i++) {
            dc.setColor(i < cur ? Graphics.COLOR_GREEN : (i == cur ? Graphics.COLOR_WHITE : Graphics.COLOR_DK_GRAY), Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x0 + i * gap, y, i == cur ? r + 1 : r);
        }
    }

    function restSec() {
        var r = S.curEx()["rest"];
        r = S.toNum(r, 90);
        return (r < 15) ? 15 : (r > 600 ? 600 : r);
    }

    function restText() {
        var r = restSec();
        return (r / 60).toString() + ":" + (r % 60).format("%02d");
    }

    // מעבר למסך הסיכום (שומר ושולח)
    function toDone() {
        var dv = new DoneView();
        WatchUi.switchToView(dv, new DoneDelegate(dv), WatchUi.SLIDE_LEFT);
    }

    // תפריט יציאה מהירה, מכל מסך באימון (BACK)
    function exitMenu(sub) {
        var x = new ExitPick(sub);
        Pick.open(H.tr("לצאת מהאימון?", "Leave workout?"), [
            [:resume, H.tr("להמשיך באימון", "Resume"), null],
            [:finish, H.tr("לסיים ולשמור", "Finish & save"), null],
            [:quit, H.tr("לצאת בלי לשמור", "Quit, don't save"), null]
        ], x.method(:onPick));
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
        if (S.rc != null) { S.rc.stop(); }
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
        if (S.wantDone) {
            S.wantDone = false;
            Workout.toDone();
            return;
        }
        // לפני הסט הראשון של כל תרגיל: מסך "התרגיל הבא"
        if (S.needIntro) {
            S.needIntro = false;
            var iv = new IntroView();
            WatchUi.pushView(iv, new IntroDelegate(), WatchUi.SLIDE_LEFT);
            return;
        }
        if (S.setFresh && S.rc != null) { S.setFresh = false; S.rc.begin(); }
        S.keepAwake();
        S.startTimer(method(:tick));
    }

    function onHide() {
        S.stopTimer();
    }

    function tick() {
        S.keepAwake();
        WatchUi.requestUpdate();
    }

    function onUpdate(dc) {
        var w = dc.getWidth(), h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        var total = S.setsOf(S.curEx()).size();
        if (total < 1) { total = 1; }
        // שורה עליונה: זמן ודופק (ספרות בגופן המערכת)
        var hr = Workout.hr();
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h * 0.11, Graphics.FONT_XTINY, Workout.elapsed() + (hr > 0 ? "   HR " + hr : ""), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        H.center(dc, h * 0.2, Graphics.FONT_XTINY, H.tr("תרגיל " + (S.ei + 1) + " מתוך " + S.exCount(), "Exercise " + (S.ei + 1) + "/" + S.exCount()), Graphics.COLOR_ORANGE);
        H.fit(dc, h * 0.33, h * 0.19, Graphics.FONT_SMALL, Graphics.FONT_XTINY, S.exName(S.ei), Graphics.COLOR_WHITE);
        H.center(dc, h * 0.46, Graphics.FONT_XTINY, H.tr("סט " + (S.si + 1) + " מתוך " + total, "Set " + (S.si + 1) + " of " + total), Graphics.COLOR_LT_GRAY);
        Workout.dots(dc, h * 0.52, total, S.si);
        H.center(dc, h * 0.63, Graphics.FONT_LARGE, S.targetText(), Graphics.COLOR_WHITE);
        var touch = System.getDeviceSettings().isTouchScreen;
        if (touch) {
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w * 0.12, h * 0.63, Graphics.FONT_MEDIUM, "-", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.drawText(w * 0.88, h * 0.63, Graphics.FONT_MEDIUM, "+", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        var cr = S.countedReps();
        if (cr > 0) {
            H.center(dc, h * 0.73, Graphics.FONT_XTINY, H.tr("נספרו " + cr + " חזרות", cr + " reps counted"), Graphics.COLOR_GREEN);
        } else if (S.rc != null && S.rc.on && !S.manual) {
            H.center(dc, h * 0.73, Graphics.FONT_XTINY, H.tr("סופר חזרות...", "Counting reps..."), Graphics.COLOR_DK_GRAY);
        } else {
            H.center(dc, h * 0.73, Graphics.FONT_XTINY, touch ? H.tr("נגיעה בצדדים משנה חזרות", "Tap sides to change reps") : H.tr("למעלה/למטה: חזרות", "UP/DOWN: reps"), Graphics.COLOR_DK_GRAY);
        }
        H.pill(dc, h * 0.84, 0.52, H.tr("START סיימתי סט", "START = set done"));
    }
}

class WorkoutDelegate extends WatchUi.InputDelegate {
    var view;

    function initialize(v) {
        InputDelegate.initialize();
        view = v;
    }

    // InputDelegate ולא BehaviorDelegate: ב-BehaviorDelegate נגיעה הופכת ל-onSelect לפני ש-onTap נקרא, ואז אין מיקום
    function onKey(evt) {
        var k = evt.getKey();
        if (k == WatchUi.KEY_ENTER) { return onSelect(); }
        if (k == WatchUi.KEY_UP) { return onPreviousPage(); }
        if (k == WatchUi.KEY_DOWN) { return onNextPage(); }
        if (k == WatchUi.KEY_ESC) { return onBack(); }
        if (k == WatchUi.KEY_MENU) { return onMenu(); }
        return false;
    }

    function onSwipe(evt) {
        var d = evt.getDirection();
        if (d == WatchUi.SWIPE_RIGHT) { return onBack(); }
        if (d == WatchUi.SWIPE_DOWN) { return onPreviousPage(); }
        if (d == WatchUi.SWIPE_UP) { return onNextPage(); }
        return false;
    }

    function onSelect() {
        var restS = Workout.restSec();
        // ספירת חזרות אוטומטית: אם נספרו חזרות בסט הזה והמשתמש לא שינה ידנית, הן נרשמות
        var cr = S.countedReps();
        if (cr > 0) { S.reps = cr; }
        if (S.rc != null) { S.rc.stop(); }
        var end = Workout.setDone();
        S.vibrateShort();
        if (end) {
            Workout.toDone();
        } else {
            var rv = new RestView(restS);
            WatchUi.pushView(rv, new RestDelegate(rv), WatchUi.SLIDE_LEFT);
        }
        return true;
    }

    // שינוי ידני מתחיל מהמספר שנספר (אם נספר), ומפסיק את הדריסה האוטומטית לסט הזה
    function takeOver() {
        var cr = S.countedReps();
        if (cr > 0) { S.reps = cr; }
        S.manual = true;
    }

    function onPreviousPage() {
        takeOver();
        if (S.reps < 99) { S.reps++; }
        WatchUi.requestUpdate();
        return true;
    }

    function onNextPage() {
        takeOver();
        if (S.reps > 1) { S.reps--; }
        WatchUi.requestUpdate();
        return true;
    }

    // מסך מגע: למטה = סיימתי סט, בשורת היעד שמאל/ימין = פחות/יותר חזרות, למעלה = תפריט
    function onTap(evt) {
        var xy = evt.getCoordinates();
        var ds = System.getDeviceSettings();
        var w = ds.screenWidth, h = ds.screenHeight;
        if (xy[1] > h * 0.76) { return onSelect(); }
        if (xy[1] > h * 0.55) {
            if (xy[0] < w / 2) { return onNextPage(); }
            return onPreviousPage();
        }
        return onMenu();
    }

    // BACK: יציאה מהירה (להמשיך / לסיים ולשמור / לצאת בלי לשמור)
    function onBack() {
        Workout.exitMenu(false);
        return true;
    }

    function onMenu() {
        var unit = H.tr(" ק״ג", " kg");
        Pick.open(H.tr("אימון", "Workout"), [
            [:kgUp, H.tr("להוסיף 2.5 ק״ג", "Weight +2.5"), S.kgText(S.kg + 2.5) + unit],
            [:kgDown, H.tr("להוריד 2.5 ק״ג", "Weight -2.5"), (S.kg > 2.5 ? S.kgText(S.kg - 2.5) : "0") + unit],
            [:skip, H.tr("לתרגיל הבא", "Next exercise"), null],
            [:finish, H.tr("סיום ושמירה", "Finish & save"), null],
            [:discard, H.tr("ביטול האימון", "Discard"), H.tr("בלי לשמור", "Don't save")],
            [:autoreps, H.tr("ספירת חזרות", "Rep counting"), (S.rc != null && S.rc.enabled()) ? H.tr("פועלת", "On") : H.tr("כבויה", "Off")]
        ], method(:onPick));
        return true;
    }

    function onPick(id) {
        if (id == :kgUp) {
            S.kg += 2.5;
        } else if (id == :kgDown) {
            S.kg = (S.kg > 2.5) ? S.kg - 2.5 : 0.0;
        } else if (id == :skip) {
            if (Workout.nextEx()) {
                Workout.toDone();
                return;
            }
            // מסך "התרגיל הבא" מיד
            S.needIntro = false;
            var iv = new IntroView();
            WatchUi.pushView(iv, new IntroDelegate(), WatchUi.SLIDE_LEFT);
            return;
        } else if (id == :finish) {
            Workout.toDone();
            return;
        } else if (id == :autoreps) {
            if (S.rc != null) {
                var b = !S.rc.enabled();
                S.rc.setEnabled(b);
                if (b) { S.rc.begin(); }
            }
        } else if (id == :discard) {
            Pick.open(H.tr("לבטל בלי לשמור?", "Discard workout?"), [
                [:no, H.tr("לא, להמשיך", "No, continue"), null],
                [:yes, H.tr("כן, לבטל", "Yes, discard"), null]
            ], method(:onDiscard));
            return;
        }
        WatchUi.requestUpdate();
    }

    function onDiscard(id) {
        if (id == :yes) {
            Workout.finish(false);
            var v = new HomeView();
            WatchUi.switchToView(v, new HomeDelegate(v), WatchUi.SLIDE_RIGHT);
        }
    }
}

// מטפל בתפריט היציאה. "לצאת בלי לשמור" סוגר את האפליקציה מיד
class ExitPick {
    var sub = false;   // נפתח ממסך שמעל מסך האימון (מנוחה / התרגיל הבא)

    function initialize(s) {
        sub = s;
    }

    function onPick(id) {
        if (id == :finish) {
            if (sub) {
                S.wantDone = true;
                WatchUi.popView(WatchUi.SLIDE_RIGHT);
            } else {
                Workout.toDone();
            }
        } else if (id == :quit) {
            Workout.finish(false);
            System.exit();
        }
    }
}

// סט לשעוני Garmin: צימוד בקוד, אימון היום, סימון סטים, טיימר מנוחה, ושמירה גם ב-Garmin Connect וגם באפליקציית סט.
// משתמש באותם חיבורים בשרת כמו אפליקציית ה-Apple Watch: /api/watch/pair/*, /api/watch/today, /api/watch/finish
import Toybox.Application;
import Toybox.Attention;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

class SetApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
        S.rc = new RepCounter();
    }

    function onStop(state) {
        S.stopTimer();
        if (S.rc != null) { S.rc.stop(); }
    }

    function getInitialView() {
        var v = new HomeView();
        return [v, new HomeDelegate(v)];
    }
}

// מצב משותף של האפליקציה
module S {
    const BASE = "https://set-app-e0r6.onrender.com";
    var plan = null;      // { name, sk, when, ex: [ { name, rest, sets: [ {kg, reps} ] } ] }
    var ei = 0;           // התרגיל הנוכחי
    var si = 0;           // הסט הנוכחי
    var reps = 0;
    var kg = 0.0;
    var done = null;      // מערך לכל תרגיל: הסטים שבוצעו
    var start = 0;        // זמן התחלה (שניות מאז 1970)
    var session = null;
    var timer = null;
    var needIntro = false; // להציג את מסך "התרגיל הבא" לפני הסט הראשון של כל תרגיל
    var rc = null;        // ספירת חזרות אוטומטית (RepCounter)
    var manual = false;   // המשתמש שינה חזרות בעצמו בסט הזה: לא דורסים בספירה
    var setFresh = false; // סט חדש התחיל: להתחיל לספור כשמסך האימון מוצג
    var lastLight = 0;
    var wantDone = false; // "לסיים ולשמור" ממסך מנוחה או מסך תרגיל הבא: חוזרים למסך האימון ומשם לסיכום

    // סיכום של תרגיל לתצוגה: "4 סטים · 8 חזרות · 47.5 ק״ג"
    function exSummary(i) {
        var e = plan["ex"][i];
        var sets = setsOf(e);
        var n = sets.size() < 1 ? 1 : sets.size();
        var txt = n.toString() + H.tr(n == 1 ? " סט" : " סטים", n == 1 ? " set" : " sets");
        if (sets.size() > 0) {
            var r = toNum(sets[0]["reps"], 0);
            var k = kgText(toFloat(sets[0]["kg"]));
            if (r > 0) { txt += H.sep() + r + H.tr(" חזרות", " reps"); }
            if (k.length() > 0) { txt += H.sep() + k + H.tr(" ק״ג", " kg"); }
        }
        return txt;
    }

    // היעד של הסט הנוכחי: "8 x 47.5 ק״ג"
    function targetText() {
        var k = kgText(kg);
        // בעברית בלי יחידה: ערבוב מספרים ועברית בשורה אחת מתהפך בתצוגה של השעון
        if (k.length() > 0) { return reps.toString() + " x " + k + (H.he() ? "" : " kg"); }
        return reps.toString() + H.tr(" חזרות", " reps");
    }

    function token() {
        return Application.Storage.getValue("tok");
    }

    // בקשה לשרת. האימות הוא Bearer token שקיבלנו בצימוד
    function req(method, path, body, cb) {
        var hdr = { "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON };
        var t = token();
        if (t != null) {
            hdr["Authorization"] = "Bearer " + t;
        }
        var opts = {
            :method => method,
            :headers => hdr,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(BASE + path, body, opts, cb);
    }

    function exCount() {
        return (plan == null) ? 0 : plan["ex"].size();
    }

    function curEx() {
        return plan["ex"][ei];
    }

    // שם התרגיל לתצוגה: בעברית השם המקורי, באנגלית התרגום מהשרת (en). לטלפון תמיד נשלח השם המקורי
    function exName(i) {
        var e = plan["ex"][i];
        if (H.he() && e["name"] != null) { return e["name"]; }
        return (e["en"] != null) ? e["en"] : H.tr("תרגיל ", "Exercise ") + (i + 1);
    }

    function planName() {
        if (H.he() && plan["name"] != null) { return plan["name"]; }
        return (plan["nameEn"] != null) ? plan["nameEn"] : H.tr("אימון", "Workout");
    }

    function planWhen() {
        var w = H.he() ? plan["when"] : plan["whenEn"];
        return (w == null) ? "" : w;
    }

    function setsOf(e) {
        var s = e["sets"];
        return (s == null) ? [] : s;
    }

    // מעמיס את היעד של הסט הנוכחי (חזרות ומשקל)
    function loadSet() {
        manual = false;
        setFresh = true;
        var sets = setsOf(curEx());
        if (sets.size() == 0) {
            reps = 10;
            kg = 0.0;
            return;
        }
        var s = sets[(si < sets.size()) ? si : sets.size() - 1];
        reps = toNum(s["reps"], 10);
        kg = toFloat(s["kg"]);
        // אם כבר עשינו סט בתרגיל הזה, ממשיכים מהמשקל שבחרנו בו
        if (done != null && done[ei].size() > 0) {
            kg = done[ei][done[ei].size() - 1]["kg"];
        }
    }

    function toNum(v, d) {
        if (v == null) { return d; }
        if (v instanceof Lang.Number) { return v; }
        if (v instanceof Lang.Float || v instanceof Lang.Double) { return v.toNumber(); }
        return d;
    }

    function toFloat(v) {
        if (v == null) { return 0.0; }
        if (v instanceof Lang.Number || v instanceof Lang.Float || v instanceof Lang.Double) { return v.toFloat(); }
        return 0.0;
    }

    function kgText(k) {
        if (k <= 0) { return ""; }
        if (k == k.toNumber().toFloat()) { return k.toNumber().toString(); }
        return k.format("%.1f");
    }

    function startTimer(cb) {
        stopTimer();
        timer = new Timer.Timer();
        timer.start(cb, 1000, true);
    }

    function stopTimer() {
        if (timer != null) {
            timer.stop();
            timer = null;
        }
    }

    function now() {
        return Time.now().value();
    }

    // המסך לא נכבה באמצע אימון: מדליקים את התאורה כל כמה שניות (אם השעון מרשה)
    function keepAwake() {
        if (!(Attention has :backlight)) { return; }
        var t = now();
        if (t - lastLight < 4) { return; }
        lastLight = t;
        try { Attention.backlight(true); } catch (e) { }
    }

    // החזרות שנספרו בתנועה, אם יש כאלה והמשתמש לא שינה ידנית
    function countedReps() {
        if (manual || rc == null || !rc.on || rc.reps < 2) { return 0; }
        return rc.reps;
    }

    function vibrateShort() {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(60, 120)]);
        }
    }

    function vibrate() {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(80, 400), new Attention.VibeProfile(0, 150), new Attention.VibeProfile(80, 400)]);
        }
    }
}

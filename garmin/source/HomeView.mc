// מסך הבית: צימוד בקוד (בפעם הראשונה), ואז אימון היום עם כפתור התחלה.
// תפריט (החזקת UP או MENU): רענון, שפה (עברית/English), ניתוק מהטלפון
import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

class HomeView extends WatchUi.View {
    var mode = :load;    // :load | :pair | :plan | :msg  (סימבולים: השוואת מחרוזות ב-Monkey C לא אמינה)
    var msgKey = :net;   // :pay | :none | :ble | :net
    var errC = 0;
    var code = "";
    var pid = null;
    var poll = null;

    function initialize() {
        View.initialize();
    }

    function onShow() {
        if (mode == :load || mode == :msg) { refresh(); }
    }

    function onHide() {
        stopPoll();
    }

    function refresh() {
        mode = :load;
        WatchUi.requestUpdate();
        if (Application.Storage.getValue("pending") != null) {
            // אימון שלא נשלח בפעם הקודמת: שולחים קודם
            S.req(Communications.HTTP_REQUEST_METHOD_POST, "/api/watch/finish", Application.Storage.getValue("pending"), method(:onPending));
            return;
        }
        if (S.token() == null) { startPair(); } else { loadToday(); }
    }

    function onPending(c, data) {
        if (c == 200 || c == 400) { Application.Storage.deleteValue("pending"); }
        if (S.token() == null) { startPair(); } else { loadToday(); }
    }

    // ---------- צימוד ----------
    function startPair() {
        mode = :load;
        S.req(Communications.HTTP_REQUEST_METHOD_POST, "/api/watch/pair/start", {}, method(:onPairStart));
    }

    function onPairStart(c, data) {
        if (c == 200 && data != null && data["code"] != null) {
            code = data["code"].toString();
            pid = data["pid"];
            mode = :pair;
            stopPoll();
            poll = new Timer.Timer();
            poll.start(method(:pollPair), 3000, true);
        } else {
            showErr(c);
        }
        WatchUi.requestUpdate();
    }

    function pollPair() {
        if (pid == null) { return; }
        S.req(Communications.HTTP_REQUEST_METHOD_GET, "/api/watch/pair/status?pid=" + pid, null, method(:onPairStatus));
    }

    function onPairStatus(c, data) {
        if (c == 404) { stopPoll(); startPair(); return; }
        if (c == 200 && data != null && data["ok"] == true) {
            stopPoll();
            Application.Storage.setValue("tok", data["token"]);
            S.vibrate();
            loadToday();
        }
    }

    function stopPoll() {
        if (poll != null) { poll.stop(); poll = null; }
    }

    // ---------- אימון היום ----------
    function loadToday() {
        mode = :load;
        WatchUi.requestUpdate();
        S.req(Communications.HTTP_REQUEST_METHOD_GET, "/api/watch/today?lang=en", null, method(:onToday));
    }

    function onToday(c, data) {
        if (c == 401) {
            Application.Storage.deleteValue("tok");
            startPair();
            return;
        }
        if (c == 402) {
            mode = :msg;
            msgKey = :pay;
        } else if (c == 200 && data != null) {
            if (data["none"] == true || data["ex"] == null || data["ex"].size() == 0) {
                mode = :msg;
                msgKey = :none;
            } else {
                S.plan = data;
                mode = :plan;
            }
        } else if (tries < 2 && c != Communications.BLE_CONNECTION_UNAVAILABLE && c != -104) {
            // השרת לפעמים מתעורר לאט: עוד ניסיון אוטומטי לפני שמציגים שגיאה
            tries++;
            retryT = new Timer.Timer();
            retryT.start(method(:loadToday), 2500, false);
            return;
        } else {
            showErr(c);
        }
        tries = 0;
        WatchUi.requestUpdate();
    }

    var tries = 0;
    var retryT = null;

    function showErr(c) {
        mode = :msg;
        errC = c;
        msgKey = (c == Communications.BLE_CONNECTION_UNAVAILABLE || c == -104) ? :ble : :net;
    }

    function msgText() {
        if (msgKey == :pay) { return H.tr("צריך מנוי פעיל באפליקציית סט בטלפון", "Active Set subscription needed (phone app)"); }
        if (msgKey == :none) { return H.tr("אין אימון מתוכנן. פתח את סט בטלפון פעם אחת", "No workout planned. Open Set on your phone once"); }
        if (msgKey == :ble) { return H.tr("אין חיבור לטלפון. פתח את Garmin Connect בטלפון", "No phone connection. Open Garmin Connect on your phone"); }
        return H.tr("אין חיבור לסט. START לנסות שוב", "Can't reach Set (" + errC + "). Press START to retry");
    }

    function onUpdate(dc) {
        var w = dc.getWidth(), h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        H.center(dc, h * 0.15, Graphics.FONT_SMALL, H.tr("סט", "SET"), Graphics.COLOR_WHITE);
        if (mode == :load) {
            H.center(dc, h / 2, Graphics.FONT_MEDIUM, H.tr("טוען...", "Loading..."), Graphics.COLOR_LT_GRAY);
        } else if (mode == :pair) {
            H.wrap(dc, h * 0.32, h * 0.16, Graphics.FONT_XTINY, H.tr("בטלפון: סט, מסך עוד, שעון", "Phone: Set > More > Watch"), Graphics.COLOR_LT_GRAY);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h * 0.53, Graphics.FONT_NUMBER_MEDIUM, code, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            H.center(dc, h * 0.76, Graphics.FONT_XTINY, H.tr("מחכה לחיבור...", "Waiting..."), Graphics.COLOR_DK_GRAY);
        } else if (mode == :plan) {
            H.center(dc, h * 0.28, Graphics.FONT_XTINY, S.planWhen(), Graphics.COLOR_ORANGE);
            H.fit(dc, h * 0.42, h * 0.2, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, S.planName(), Graphics.COLOR_WHITE);
            var n = S.exCount();
            H.center(dc, h * 0.58, Graphics.FONT_SMALL, n.toString() + H.tr(" תרגילים", " exercises"), Graphics.COLOR_LT_GRAY);
            H.pill(dc, h * 0.75, 0.5, H.tr("START להתחלה", "START"));
        } else {
            H.wrap(dc, h / 2, h * 0.5, Graphics.FONT_SMALL, msgText(), Graphics.COLOR_WHITE);
        }
    }
}

class HomeDelegate extends WatchUi.BehaviorDelegate {
    var view;

    function initialize(v) {
        BehaviorDelegate.initialize();
        view = v;
    }

    function onSelect() {
        if (view.mode == :plan) {
            Workout.begin();
            var wv = new WorkoutView();
            WatchUi.switchToView(wv, new WorkoutDelegate(wv), WatchUi.SLIDE_LEFT);
        } else if (view.mode == :msg) {
            view.refresh();
        }
        return true;
    }

    function onTap(evt) {
        return onSelect();
    }

    function onMenu() {
        var items = [
            [:refresh, H.tr("רענון האימון", "Refresh workout"), null],
            [:lang, H.tr("שפה", "Language"), H.tr("עברית", "English")],
            [:autoreps, H.tr("ספירת חזרות אוטומטית", "Auto rep counting"), (S.rc != null && S.rc.enabled()) ? H.tr("פועלת", "On") : H.tr("כבויה", "Off")]
        ];
        if (S.token() != null) {
            items.add([:unpair, H.tr("ניתוק מהטלפון", "Unpair phone"), null]);
        }
        Pick.open(H.tr("הגדרות", "Settings"), items, method(:onPick));
        return true;
    }

    function onPick(id) {
        if (id == :lang) {
            Pick.open(H.tr("שפה", "Language"), [[:he, "עברית", null], [:en, "English", null]], method(:onLang));
            return;
        }
        if (id == :autoreps) {
            if (S.rc != null) { S.rc.setEnabled(!S.rc.enabled()); }
            WatchUi.requestUpdate();
            return;
        }
        if (id == :unpair) {
            Application.Storage.deleteValue("tok");
        }
        view.refresh();
    }

    function onLang(id) {
        H.setHe(id == :he);
        WatchUi.requestUpdate();
    }
}

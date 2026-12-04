// מסך הבית: צימוד בקוד (בפעם הראשונה), ואז אימון היום עם כפתור התחלה
import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

class HomeView extends WatchUi.View {
    var mode = "load";    // load | pair | plan | msg
    var msg = "";
    var code = "";
    var pid = null;
    var poll = null;

    function initialize() {
        View.initialize();
    }

    function onShow() {
        if (mode == "load" || mode == "msg") { refresh(); }
    }

    function onHide() {
        stopPoll();
    }

    function refresh() {
        mode = "load";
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
        mode = "load";
        S.req(Communications.HTTP_REQUEST_METHOD_POST, "/api/watch/pair/start", {}, method(:onPairStart));
    }

    function onPairStart(c, data) {
        if (c == 200 && data != null && data["code"] != null) {
            code = data["code"];
            pid = data["pid"];
            mode = "pair";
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
        mode = "load";
        WatchUi.requestUpdate();
        S.req(Communications.HTTP_REQUEST_METHOD_GET, "/api/watch/today", null, method(:onToday));
    }

    function onToday(c, data) {
        if (c == 401) {
            Application.Storage.deleteValue("tok");
            startPair();
            return;
        }
        if (c == 402) {
            mode = "msg";
            msg = "צריך מנוי פעיל באפליקציית סט בטלפון";
        } else if (c == 200 && data != null) {
            if (data["none"] == true || data["ex"] == null || data["ex"].size() == 0) {
                mode = "msg";
                msg = (data["msg"] != null) ? data["msg"] : "אין אימון מתוכנן. פתח את סט בטלפון";
            } else {
                S.plan = data;
                mode = "plan";
            }
        } else {
            showErr(c);
        }
        WatchUi.requestUpdate();
    }

    function showErr(c) {
        mode = "msg";
        if (c == Communications.BLE_CONNECTION_UNAVAILABLE || c == -104) {
            msg = "אין חיבור לטלפון. ודא ש-Garmin Connect פתוח בטלפון";
        } else {
            msg = "אין חיבור לשרת (" + c + "). לחץ START לנסות שוב";
        }
    }

    function onUpdate(dc) {
        var w = dc.getWidth(), h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        H.center(dc, h * 0.16, Graphics.FONT_SMALL, "סט", Graphics.COLOR_WHITE);
        if (mode == "load") {
            H.center(dc, h / 2, Graphics.FONT_MEDIUM, "טוען...", Graphics.COLOR_LT_GRAY);
        } else if (mode == "pair") {
            H.wrap(dc, h * 0.32, h * 0.16, Graphics.FONT_XTINY, "בטלפון: סט, מסך עוד, כרטיס שעון. הקלד שם את הקוד", Graphics.COLOR_LT_GRAY);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h * 0.55, Graphics.FONT_NUMBER_MEDIUM, code, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            H.center(dc, h * 0.78, Graphics.FONT_XTINY, "מחכה לחיבור...", Graphics.COLOR_DK_GRAY);
        } else if (mode == "plan") {
            var p = S.plan;
            var when = (p["when"] != null) ? p["when"] : "";
            H.center(dc, h * 0.30, Graphics.FONT_XTINY, when, Graphics.COLOR_ORANGE);
            H.wrap(dc, h * 0.45, h * 0.22, Graphics.FONT_MEDIUM, p["name"], Graphics.COLOR_WHITE);
            H.center(dc, h * 0.62, Graphics.FONT_SMALL, p["ex"].size().toString() + " תרגילים", Graphics.COLOR_LT_GRAY);
            dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(w * 0.25, h * 0.72, w * 0.5, h * 0.12, h * 0.06);
            H.center(dc, h * 0.78, Graphics.FONT_SMALL, "START להתחלה", Graphics.COLOR_BLACK);
        } else {
            H.wrap(dc, h / 2, h * 0.5, Graphics.FONT_SMALL, msg, Graphics.COLOR_WHITE);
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
        if (view.mode == "plan") {
            Workout.begin();
            var wv = new WorkoutView();
            WatchUi.switchToView(wv, new WorkoutDelegate(wv), WatchUi.SLIDE_LEFT);
        } else if (view.mode == "msg") {
            view.refresh();
        }
        return true;
    }

    function onMenu() {
        var m = new WatchUi.Menu2({ :title => H.t("הגדרות") });
        m.addItem(new WatchUi.MenuItem(H.t("רענן אימון"), null, :refresh, {}));
        m.addItem(new WatchUi.MenuItem(H.t("כיוון טקסט"), H.on() ? H.t("מתוקן לעברית") : H.t("רגיל"), :rtl, {}));
        if (S.token() != null) {
            m.addItem(new WatchUi.MenuItem(H.t("נתק מהטלפון"), null, :unpair, {}));
        }
        WatchUi.pushView(m, new HomeMenuDelegate(view), WatchUi.SLIDE_UP);
        return true;
    }
}

class HomeMenuDelegate extends WatchUi.Menu2InputDelegate {
    var view;

    function initialize(v) {
        Menu2InputDelegate.initialize();
        view = v;
    }

    function onSelect(item) {
        var id = item.getId();
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        if (id == :rtl) {
            Application.Storage.setValue("rtl", !H.on());
            WatchUi.requestUpdate();
        } else if (id == :unpair) {
            Application.Storage.deleteValue("tok");
            view.refresh();
        } else {
            view.refresh();
        }
    }
}

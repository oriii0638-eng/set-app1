// שפה וטקסט על השעון.
// עברית (ברירת המחדל): גופן Heebo שמוטמע באפליקציה (resources-*/fonts), כי גופני המערכת של Garmin לא תמיד כוללים עברית.
// Connect IQ מצייר משמאל לימין, אז t() מסדר את הטקסט לתצוגה מימין לשמאל: רצפים בעברית מתהפכים,
// ורצפים באנגלית ובמספרים (למשל "8 x 47.5" או "Garmin Connect") נשארים בסדר שלהם.
// אנגלית: גופני המערכת, בלי שינוי. בוחרים שפה בתפריט של מסך הבית.
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.StringUtil;
import Toybox.WatchUi;

module H {
    var fXT = null;
    var fS = null;
    var fM = null;
    var fL = null;

    function he() {
        var v = Application.Storage.getValue("lang");
        return v == null || v == 0;
    }

    function setHe(on) {
        Application.Storage.setValue("lang", on ? 0 : 1);
    }

    // מפריד בין פרטים: נקודה באמצע בעברית (בגופן שלנו), מקף באנגלית (בטוח בכל גופני המערכת)
    function sep() {
        return he() ? " · " : " - ";
    }

    function tr(heS, enS) {
        return he() ? heS : enS;
    }

    // גופן: בעברית, או כשיש בטקסט אותיות עבריות, הגופן המוטמע בגודל המתאים. אחרת גופן המערכת
    function fontFor(f, s) {
        if (!he() && !hasHeb((s == null ? "" : s.toString()).toCharArray())) { return f; }
        return font(f);
    }

    function font(f) {
        if (f == Graphics.FONT_XTINY || f == Graphics.FONT_TINY) {
            if (fXT == null) { fXT = WatchUi.loadResource(Rez.Fonts.HebXT); }
            return fXT;
        }
        if (f == Graphics.FONT_SMALL) {
            if (fS == null) { fS = WatchUi.loadResource(Rez.Fonts.HebS); }
            return fS;
        }
        if (f == Graphics.FONT_MEDIUM) {
            if (fM == null) { fM = WatchUi.loadResource(Rez.Fonts.HebM); }
            return fM;
        }
        if (f == Graphics.FONT_LARGE) {
            if (fL == null) { fL = WatchUi.loadResource(Rez.Fonts.HebL); }
            return fL;
        }
        return f;
    }

    function isHeb(c) {
        var n = c.toNumber();
        return n >= 0x0590 && n <= 0x05FF;
    }

    function mirror(c) {
        if (c == '(') { return ')'; }
        if (c == ')') { return '('; }
        return c;
    }

    function hasAlnum(chars) {
        for (var i = 0; i < chars.size(); i++) {
            var n = chars[i].toNumber();
            if ((n >= 48 && n <= 57) || (n >= 65 && n <= 90) || (n >= 97 && n <= 122)) { return true; }
        }
        return false;
    }

    function hasHeb(chars) {
        for (var i = 0; i < chars.size(); i++) {
            if (isHeb(chars[i])) { return true; }
        }
        return false;
    }

    // סידור לתצוגה מימין לשמאל (רק כשיש בטקסט אותיות עבריות)
    function t(s) {
        if (s == null) { return ""; }
        s = s.toString();
        var chars = s.toCharArray();
        if (!hasHeb(chars)) { return s; }
        // המערכת של השעון כבר מסדרת עברית מימין לשמאל בעצמה
        if (true) { return s; }
        // מילים
        var words = [];
        var cur = [];
        for (var i = 0; i < chars.size(); i++) {
            if (chars[i] == ' ') {
                words.add(cur);
                cur = [];
            } else {
                cur.add(chars[i]);
            }
        }
        words.add(cur);
        // רצפים: כל מילה עברית לבד, סימן פיסוק בודד (כמו "·") לבד, ומילים באנגלית/מספרים צמודות ביחד
        var runs = [];
        var ltr = null;
        for (var w = 0; w < words.size(); w++) {
            if (words[w].size() > 0 && !hasHeb(words[w]) && !hasAlnum(words[w])) {
                if (ltr != null) { runs.add(ltr); ltr = null; }
                runs.add(words[w]);
            } else if (words[w].size() > 0 && hasHeb(words[w])) {
                if (ltr != null) { runs.add(ltr); ltr = null; }
                var rev = [];
                for (var k = words[w].size() - 1; k >= 0; k--) { rev.add(mirror(words[w][k])); }
                runs.add(rev);
            } else {
                if (ltr == null) {
                    ltr = [];
                } else {
                    ltr.add(' ');
                }
                ltr.addAll(words[w]);
            }
        }
        if (ltr != null) { runs.add(ltr); }
        var out = [];
        for (var r = runs.size() - 1; r >= 0; r--) {
            out.addAll(runs[r]);
            if (r > 0) { out.add(' '); }
        }
        return StringUtil.charArrayToString(out);
    }

    function center(dc, y, f, s, color) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, y, fontFor(f, s), t(s), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // שבירת שורות לפי המילים המקוריות, ורק אז סידור כל שורה לתצוגה
    function wrap(dc, y, h, f, s, color) {
        var ff = fontFor(f, s);
        var w = (dc.getWidth() * 0.8).toNumber();
        var fh = dc.getFontHeight(ff);
        var maxLines = (h / fh).toNumber();
        if (maxLines < 1) { maxLines = 1; }
        var chars = (s == null ? "" : s.toString()).toCharArray();
        var words = [];
        var cur = [];
        for (var i = 0; i < chars.size(); i++) {
            if (chars[i] == ' ') {
                if (cur.size() > 0) { words.add(StringUtil.charArrayToString(cur)); }
                cur = [];
            } else {
                cur.add(chars[i]);
            }
        }
        if (cur.size() > 0) { words.add(StringUtil.charArrayToString(cur)); }
        var lines = [];
        var line = "";
        for (var j = 0; j < words.size(); j++) {
            var cand = (line.length() == 0) ? words[j] : line + " " + words[j];
            if (line.length() > 0 && dc.getTextWidthInPixels(t(cand), ff) > w) {
                lines.add(line);
                line = words[j];
            } else {
                line = cand;
            }
        }
        if (line.length() > 0) { lines.add(line); }
        if (lines.size() > maxLines) {
            lines = lines.slice(0, maxLines);
            lines[maxLines - 1] = lines[maxLines - 1] + "...";
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        var top = y - (lines.size() * fh) / 2 + fh / 2;
        for (var k = 0; k < lines.size(); k++) {
            dc.drawText(dc.getWidth() / 2, top + k * fh, ff, t(lines[k]), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // שם (למשל של תרגיל): שורה אחת בגופן big אם נכנס, אחרת עד שתי שורות בגופן קטן יותר
    function fit(dc, y, h, big, small, s, color) {
        var w = (dc.getWidth() * 0.8).toNumber();
        if (dc.getTextWidthInPixels(t(s), fontFor(big, s)) <= w) {
            center(dc, y, big, s, color);
        } else {
            wrap(dc, y, h, small, s, color);
        }
    }

    // כפתור ירוק עם טקסט
    function pill(dc, y, wFrac, label) {
        var w = dc.getWidth(), h = dc.getHeight();
        dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(w * (1 - wFrac) / 2, y - h * 0.05, w * wFrac, h * 0.1, h * 0.05);
        center(dc, y, Graphics.FONT_XTINY, label, Graphics.COLOR_BLACK);
    }
}

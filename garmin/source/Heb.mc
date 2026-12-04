// עברית על השעון: Connect IQ מצייר טקסט משמאל לימין, אז עברית יוצאת הפוכה.
// כאן הופכים את סדר המילים, ובתוך מילה עם אותיות עבריות הופכים את האותיות. מספרים נשארים כמו שהם.
// אפשר לכבות את התיקון מהתפריט ("כיוון טקסט"), למקרה שהשעון כבר מציג עברית נכון.
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.StringUtil;

module H {
    function on() {
        var v = Application.Storage.getValue("rtl");
        return (v == null) ? true : v;
    }

    function isHeb(c) {
        var n = c.toNumber();
        return n >= 0x0590 && n <= 0x05FF;
    }

    function t(s) {
        if (s == null) { return ""; }
        s = s.toString();
        if (!on()) { return s; }
        var chars = s.toCharArray();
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
        var out = [];
        for (var w = words.size() - 1; w >= 0; w--) {
            var word = words[w];
            var heb = false;
            for (var k = 0; k < word.size(); k++) {
                if (isHeb(word[k])) { heb = true; break; }
            }
            if (heb) {
                for (var k = word.size() - 1; k >= 0; k--) { out.add(mirror(word[k])); }
            } else {
                for (var k = 0; k < word.size(); k++) { out.add(word[k]); }
            }
            if (w > 0) { out.add(' '); }
        }
        return StringUtil.charArrayToString(out);
    }

    // סוגריים בתוך מילה עברית הפוכה צריכים להתהפך גם הם
    function mirror(c) {
        if (c == '(') { return ')'; }
        if (c == ')') { return '('; }
        return c;
    }

    // טקסט במרכז, עם שבירת שורות כשהוא ארוך
    function center(dc, y, font, s, color) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, y, font, t(s), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // שבירת שורות לפי המילים המקוריות, ורק אז היפוך כל שורה, כדי שסדר השורות יישאר נכון
    function wrap(dc, y, h, font, s, color) {
        var w = (dc.getWidth() * 0.8).toNumber();
        var fh = dc.getFontHeight(font);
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
            if (line.length() > 0 && dc.getTextWidthInPixels(t(cand), font) > w) {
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
            dc.drawText(dc.getWidth() / 2, top + k * fh, font, t(lines[k]), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }
}

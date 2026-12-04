// טקסט על השעון: הכל באנגלית (גופני המערכת של Garmin לא תמיד כוללים עברית).
// שמות התרגילים מגיעים מתורגמים מהשרת (השדה en).
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.StringUtil;

module H {
    function t(s) {
        return (s == null) ? "" : s.toString();
    }

    function center(dc, y, font, s, color) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, y, font, t(s), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // שבירת שורות לפי מילים, עם "..." כשאין מקום
    function wrap(dc, y, h, font, s, color) {
        var w = (dc.getWidth() * 0.8).toNumber();
        var fh = dc.getFontHeight(font);
        var maxLines = (h / fh).toNumber();
        if (maxLines < 1) { maxLines = 1; }
        var chars = t(s).toCharArray();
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
            if (line.length() > 0 && dc.getTextWidthInPixels(cand, font) > w) {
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
            dc.drawText(dc.getWidth() / 2, top + k * fh, font, lines[k], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }
}

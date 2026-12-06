// ספירת חזרות אוטומטית מתנועת היד, כמו באפליקציית ה-Apple Watch (Live.swift, RepCounter).
// מד התאוצה בקצב 8 דגימות בשנייה. מפרידים את הכבידה בסינון איטי, ולוקחים את התאוצה בכיוון הכבידה (למעלה/למטה).
// אורך חזרה נמצא באוטוקורלציה (0.75 עד 5 שניות) על 20 השניות האחרונות,
// ומספר החזרות = משך התנועה מאז תחילת הסט חלקי אורך חזרה.
import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Sensor;

class RepCounter {
    const HZ = 8;
    const WIN = 160;          // 20 שניות
    const TH = 0.06;          // סף תנועה ביחידות g

    var on = false;
    var reps = 0;
    var buf = [];
    var idx = 0;              // מספר הדגימה מתחילת הסט
    var first = -1;           // הדגימה הראשונה עם תנועה
    var last = -1;            // הדגימה האחרונה עם תנועה
    var gx = 0.0;
    var gy = 0.0;
    var gz = 0.0;
    var init = false;
    var sq = [0.0, 0.0, 0.0, 0.0];
    var sqSum = 0.0;

    function initialize() {
    }

    function enabled() {
        var v = Application.Storage.getValue("autoReps");
        return v == null || v == true;
    }

    function setEnabled(b) {
        Application.Storage.setValue("autoReps", b);
        if (!b) { stop(); reps = 0; }
    }

    // מתחילים לספור מאפס בתחילת כל סט
    function begin() {
        reps = 0;
        buf = [];
        idx = 0;
        first = -1;
        last = -1;
        init = false;
        sq = [0.0, 0.0, 0.0, 0.0];
        sqSum = 0.0;
        if (!enabled() || on) { return; }
        if (!(Toybox has :Sensor) || !(Sensor has :registerSensorDataListener)) { return; }
        try {
            Sensor.registerSensorDataListener(method(:onData), {
                :period => 1,
                :accelerometer => { :enabled => true, :sampleRate => HZ }
            });
            on = true;
        } catch (e) {
            on = false;
        }
    }

    function stop() {
        if (on) {
            try { Sensor.unregisterSensorDataListener(); } catch (e) { }
            on = false;
        }
    }

    function onData(data) {
        if (data == null || data.accelerometerData == null) { return; }
        var a = data.accelerometerData;
        if (a.x == null || a.y == null || a.z == null) { return; }
        var n = a.x.size();
        for (var i = 0; i < n; i++) {
            var x = a.x[i].toFloat();
            var y = a.y[i].toFloat();
            var z = a.z[i].toFloat();
            if (!init) { gx = x; gy = y; gz = z; init = true; }
            gx = gx * 0.92 + x * 0.08;
            gy = gy * 0.92 + y * 0.08;
            gz = gz * 0.92 + z * 0.08;
            var gn = Math.sqrt(gx * gx + gy * gy + gz * gz);
            var v = 0.0;
            if (gn > 1.0) { v = ((x - gx) * gx + (y - gy) * gy + (z - gz) * gz) / gn / 1000.0; }
            buf.add(v);
            var k = idx % 4;
            sqSum += v * v - sq[k];
            sq[k] = v * v;
            var rms = Math.sqrt((sqSum > 0.0 ? sqSum : 0.0) / 4.0);
            if (rms > TH) {
                if (first < 0) { first = idx; }
                last = idx;
            }
            idx++;
        }
        if (buf.size() > WIN) { buf = buf.slice(buf.size() - WIN, null); }
        estimate();
    }

    function estimate() {
        if (first < 0 || last - first < HZ * 2) { return; }
        var m = buf.size();
        var base = idx - m;            // מספר הדגימה של buf[0]
        var s0 = first - base; if (s0 < 0) { s0 = 0; }
        var s1 = last - base;  if (s1 >= m) { s1 = m - 1; }
        var len = s1 - s0 + 1;
        if (len < HZ * 2) { return; }
        var mean = 0.0;
        for (var i = s0; i <= s1; i++) { mean += buf[i]; }
        mean = mean / len;
        var z = new [len];
        var e0 = 0.0;
        for (var i = 0; i < len; i++) {
            z[i] = buf[s0 + i] - mean;
            e0 += z[i] * z[i];
        }
        if (e0 <= 0.0) { return; }
        var lo = 6;                    // 0.75 שניות
        var hi = 40;                   // 5 שניות
        if (hi > len / 2) { hi = len / 2; }
        if (hi <= lo + 1) { return; }
        var r = new [hi + 1];
        var best = 0.0;
        for (var lag = lo; lag <= hi; lag++) {
            var s = 0.0;
            for (var i = 0; i < len - lag; i++) { s += z[i] * z[i + lag]; }
            r[lag] = s / e0 * len / (len - lag);
            if (r[lag] > best) { best = r[lag]; }
        }
        if (best < 0.25) { return; }
        var period = 0;
        for (var lag = lo + 1; lag < hi; lag++) {
            if (r[lag] >= 0.85 * best && r[lag] >= r[lag - 1] && r[lag] >= r[lag + 1]) { period = lag; break; }
        }
        if (period == 0) { return; }
        var c = ((last - first + 1).toFloat() / period + 0.5).toNumber();
        if (c < 0) { c = 0; }
        if (c > 50) { c = 50; }
        reps = c;
    }
}

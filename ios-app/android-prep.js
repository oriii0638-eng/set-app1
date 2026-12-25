// מכין את פרויקט האנדרואיד אחרי `npx cap sync android`. רץ גם ב-GitHub Actions וגם על המק.
// שימוש: node android-prep.js [versionCode] [versionName]
const fs = require('fs');
const path = require('path');
const A = path.join(__dirname, 'android');
const [vcode, vname] = process.argv.slice(2);

// 1. מינימום אנדרואיד 8 (התוסף של Health דורש SDK 26)
const vg = path.join(A, 'variables.gradle');
fs.writeFileSync(vg, fs.readFileSync(vg, 'utf8').replace(/minSdkVersion\s*=\s*\d+/, 'minSdkVersion = 26'));

// 2. הרשאות
const mf = path.join(A, 'app/src/main/AndroidManifest.xml');
let m = fs.readFileSync(mf, 'utf8');
if (!m.includes('xmlns:tools=')) m = m.replace('<manifest ', '<manifest xmlns:tools="http://schemas.android.com/tools" ');
const lines = [];
for (const p of ['android.permission.CAMERA', 'android.permission.VIBRATE', 'android.permission.POST_NOTIFICATIONS', 'com.android.vending.BILLING'])
  if (!m.includes('"' + p + '"')) lines.push(`<uses-permission android:name="${p}" />`);
if (!m.includes('android.hardware.camera"')) lines.push('<uses-feature android:name="android.hardware.camera" android:required="false" />');
// הרשאות שהתוספים מוסיפים ולא בשימוש באנדרואיד. בלי ההסרה Google Play דורש הצהרת Health Connect והצהרת התראות מדויקות
const health = fs.readFileSync(path.join(__dirname, 'node_modules/@capgo/capacitor-health/android/src/main/AndroidManifest.xml'), 'utf8');
const remove = [...health.matchAll(/android\.permission\.health\.[A-Z0-9_]+/g)].map(x => x[0]);
remove.push('android.permission.SCHEDULE_EXACT_ALARM', 'android.permission.USE_EXACT_ALARM', 'android.permission.ACTIVITY_RECOGNITION', 'com.google.android.gms.permission.AD_ID');
for (const p of new Set(remove)) if (!m.includes(`"${p}" tools:node="remove"`)) lines.push(`<uses-permission android:name="${p}" tools:node="remove" />`);
if (lines.length) m = m.replace(/(\s*)<application/, `$1${lines.join('$1')}$1<application`);
fs.writeFileSync(mf, m);

// 3. סימון באפליקציה שזו גרסת אנדרואיד (השרת מזהה SetAnd)
const cf = path.join(A, 'app/src/main/assets/capacitor.config.json');
const c = JSON.parse(fs.readFileSync(cf, 'utf8'));
c.android = c.android || {};
const ua = fs.existsSync(path.join(A, 'app/google-services.json')) ? 'SetAnd/1 SetFCM/1' : 'SetAnd/1';
c.android.appendUserAgent = ua;
// מסך "אין חיבור" משלנו במקום דף השגיאה של הדפדפן
c.server = Object.assign({}, c.server, { errorPath: 'error.html' });
fs.writeFileSync(cf, JSON.stringify(c, null, 2));

// שמירת ההתחברות לדיסק ביציאה מהאפליקציה. בלי זה אנדרואיד שומר רק כל כ-30 שניות, ומי שנרשם וסוגר מהר מאבד את החשבון
const ma = path.join(A, 'app/src/main/java', ...JSON.parse(fs.readFileSync(path.join(__dirname, 'capacitor.config.json'), 'utf8')).appId.split('.'), 'MainActivity.java');
let mj = fs.readFileSync(ma, 'utf8');
if (!mj.includes('CookieManager')) {
  mj = mj.replace(/extends BridgeActivity\s*\{/, `$&
    @Override
    public void onPause() {
        super.onPause();
        android.webkit.CookieManager.getInstance().flush();
    }
`);
  if (!mj.includes('CookieManager')) throw new Error('MainActivity: לא נמצא מקום להוספת שמירת ההתחברות');
  fs.writeFileSync(ma, mj);
}

// 4. גרסה
if (vcode) {
  const gr = path.join(A, 'app/build.gradle');
  let g = fs.readFileSync(gr, 'utf8').replace(/versionCode \d+/, 'versionCode ' + vcode);
  if (vname) g = g.replace(/versionName "[^"]*"/, `versionName "${vname}"`);
  fs.writeFileSync(gr, g);
}
console.log('android-prep: ok', vcode || '', vname || '', ua);

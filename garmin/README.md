# סט לשעוני Garmin (Connect IQ)

אפליקציית שעון שמציגה את אימון היום מסט, מסמנת סטים, מפעילה טיימר מנוחה, ושומרת את האימון גם ב-Garmin Connect (כאימון כוח) וגם באפליקציית סט.

- **מכשירים:** fēnix 8 / tactix 8 (47 ו-51 מ"מ, AMOLED) ו-fēnix 8 / tactix 8 Solar 51 מ"מ. מוסיפים דגמים ב-`manifest.xml`.
- **שרת:** אותם חיבורים כמו ה-Apple Watch: `/api/watch/pair/start`, `/api/watch/pair/status`, `/api/watch/today`, `/api/watch/finish`. בטלפון מקלידים את הקוד במסך "עוד", בכרטיס "שעון".

## שימוש בשעון
- **פעם ראשונה:** בשעון מופיע קוד בן 6 ספרות. בטלפון: סט, מסך "עוד", כרטיס "שעון", מקלידים את הקוד.
- **START:** מתחילים את האימון, ואחר כך START אחרי כל סט.
- **למעלה ולמטה:** משנים את מספר החזרות.
- **החזקת UP (תפריט):** משקל ‎+2.5/-2.5, דילוג לתרגיל הבא, סיום ושמירה, ביטול.
- **BACK:** פותח את התפריט, כדי שלא יוצאים מהאימון בטעות.
- **מנוחה:** הטיימר רוטט בסוף. למעלה ולמטה מוסיפים או מורידים 15 שניות, ו-START מדלג.
- **שפה:** כל הטקסט בשעון באנגלית, כי גופני המערכת של Garmin לא תמיד כוללים עברית. השרת מתרגם את שמות התרגילים (`?lang=en`), ובטלפון האימון נשמר בעברית.

## בנייה על המק
1. מתקינים את [Visual Studio Code](https://code.visualstudio.com).
2. מתקינים את [Connect IQ SDK Manager](https://developer.garmin.com/connect-iq/sdk/), מתחברים עם חשבון Garmin Connect, ומורידים:
   - את ה-SDK האחרון.
   - בלשונית Devices: את "fēnix 8 47mm / 51mm" ואת "fēnix 8 Solar 51mm".
3. ב-VS Code מתקינים את התוסף **Monkey C** של Garmin.
4. ב-VS Code: Cmd+Shift+P ← `Monkey C: Generate a Developer Key`, פעם אחת.
5. פותחים את התיקייה `set-app1/garmin`.
6. **סימולטור:** Cmd+Shift+P ← `Monkey C: Run` ← בוחרים fenix847mm.
7. **לשעון:** Cmd+Shift+P ← `Monkey C: Build for Device` ← fenix847mm. נוצר קובץ `.prg`.
8. מחברים את השעון בכבל ומעתיקים את ה-`.prg` לתיקייה `GARMIN/APPS`. במק צריך לשם כך את האפליקציה החינמית OpenMTP.

## פרסום בחנות Connect IQ
`Monkey C: Export Project` יוצר קובץ `.iq`. מעלים אותו ב-[apps.garmin.com/developer](https://apps.garmin.com/developer) עם תיאור, צילומי מסך ומדיניות פרטיות (`https://set-app-e0r6.onrender.com/privacy`).

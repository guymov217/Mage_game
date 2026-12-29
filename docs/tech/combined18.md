# אימות משולב של 18 סדרים · 29 בדצמבר 2026

[דוח המקורות לפי צמד](https://github.com/guymov217/Mage_game/blob/3c7ce26a3fea904227cc19d3706e9e92a2089377/docs/tech/pair_evidence_20261229_he.md) פורסם בענף `game/verify-pair-evidence-2026-12-29`. הוא מתעד מדידות מענפים נפרדים. כאן כל שלוש הקבוצות נמדדו יחד, תחילה על [נקודת הביניים](https://github.com/guymov217/Mage_game/commit/e27de19165501328bfd688f9e5324e6cad40c1b8) ואחר כך על [הקוד המשולב](https://github.com/guymov217/Mage_game/commit/4643222876c13bbf5f9eda9aa04beec239a25ba1).

## רישום והיסטוריה

- הורי `e27de191` לפי הסדר הם AQ `47cefe818c2b81a7fc1799c137e0c78fb7c42a8d` ו־AR `23e58e4dc6974489ff78c40e12e3ed07380e866c`. הבסיס המשותף הוא AP `fe739103`. שתי ההיסטוריות נשמרו.
- השוואה לפי מפתח וערך מול שני ההורים אישרה את כל הצמדים והכיול. נשמרו רישומי הספר, ההיפוך, הפגיעות והבדיקות, עדכון קנה המידה של הגוף ועדכון האיבר המונפש. בספר 280 רצפים ייחודיים של שני סמלים. **279 מתוך 756** סדרים רשומים עם כל שמונה הצורות. הספירה מוציאה את `fire+nature` בעל חמש הצורות ואת `nature+` היחיד.
- 789 סוויטות פעילות ב־GATE. הרצפה היא 5,203 לפי 5,036 ועוד 76 מ־AQ ועוד 91 מ־AR. ספירה ישירה של הגדרות `func test_` בקבצים שברשימה נתנה גם היא 5,203. שלוש בדיקות הזיהוי החדשות שייכות לרץ הלוגיקה. נמצאו 2,435 קובצי UID ייחודיים בבסיס הבדיקה ו־2,437 אחרי התיקון.
- [עדכון AQ](verify_aq_combined.md) ב־`08394b35` הביא את `79f8d7f`. הוא מחיל שוב את שינוי הגודל אחרי בניית תנוחת היצור ובודק שחזור בפרישה. [עדכון AR](https://github.com/guymov217/Mage_game/blob/f22590b94e39c796c067527cad7ec071d55e1dee/docs/tech/verify_ar_combined.md) הוסיף תיעוד בלבד. [תיקון הזיהוי](aq_sundial_input.md) ב־`1f0741ee` מבחין בין זווית בעלת שתי צלעות ישרות בתוך טבעת עצמאית לבין המשך ספירלה. נשמרו סף 0.88 והפסילה כשיש חלופה מתחרה.

## ציור ראשון דרך הבקר

לכל סדר נבדקו Bolt, Burst, Beam, Wall, Nova, Rune, Raise ו־Imbue בזרעים 12, 24, 36 וברעש 0.16, 0.28, 0.40 בהתאמה. אומתו המפתח, הצורה, הזרע, קיום הציור, התשלום והשיגור בפועל. כל צירוף נמדד פעם אחת בכל גרסה, ללא סינון או ניסיון חוזר. הזמנים בשניות קיר בתהליכים מקבילים.

| קבוצה | נקודת ביניים | זמן | אחרי שני התיקונים | זמן |
|---|---:|---:|---:|---:|
| AP | 144/144 | 515.461 | 144/144 | 663.578 |
| AQ | 143/144 | 495.452 | 144/144 | 646.407 |
| AR | 144/144 | 497.676 | 144/144 | 642.013 |

ב־AQ בגרסה הראשונה התהליך יצא בקוד 1. עבור `sundial` ב־Nova בזרע 36 שולם מחיר על `shadow+air/burst` במקום `shadow+size/nova`. התוצאה המקורית היא 23/24 לסדר הזה, 24/24 לכל אחד מ־17 האחרים ו־431/432 בסך הכול. לאחר המיזוג התקבלו **432/432**, כלומר 24/24 לכל סדר. השוואת כל הרשומות לפי מזהה, צורה וזרע מצאה שינוי יחיד. באותה דגימת Nova כעת התקבל `shadow+size/nova` עם תשלום ושיגור מדויק.

## בדיקות מגע, בחירה וקירות

- בנקודת הביניים עברו 19/19 מתודות ממוקדות של AP ב־230.126 שניות, 21/21 של AQ ב־265.217 ו־23/23 של AR ב־211.128. בכל סדר נבדקו הטלה ממושב היריב, Ward והצעות הבוט. בין הבדיקות הנוספות היו חסימה, סירוב לפגיעה, שחרור אחיזה, שינוי נאמנות, החזרת תנוחה ומפגש של Waxing עם Hanging Lens. נרשמו 43 השוואות מסכות קיר ב־12 מטרים, עם חפיפה מרבית 0.618917 בין Bigfoot ל־Pry. סף הבדיקות הקיים הוא 0.80.
- בנפרד עברו 42/42 בדיקות משותפות ב־195.594 שניות, מהן 33 לבוט ותשע לקירות. לאחר המיזוג עברו שוב כל 42 הבדיקות ועוד בדיקת ההידור, 43/43 ב־315.722 שניות.
- בגרסה המתוקנת עברו 36/36 הטלות Bolt ב־7 מטרים, אחת מכל מושב לכל סדר ב־513.828 שניות. מדידה מקומית זמנית הפעילה את שתי הבדיקות הראשונות מ־`test_pair_duel.gd` עם לולאה על 18 המזהים ובדיקות נוספות של הסדר, הצורה, הציור והתשלום. הדחף המתוקצב היה 18–42 N·s, שיא המהירות האופקית 1.4–2.9 מ׳ לשנייה ואובדן הווקסלים 8–41. נשמרו הגבולות המקוריים של תקציב הדו־קרב, מהירות מעל 0.7 ואובדן חיובי. מאזין ל־`body_affected` שחובר בחזרת עזר ההטלה קלט את המטרה ב־34/36. בשני המושבים של Felled Tree נמדדו תנועה ונזק ללא אות מאוחר. במדידת מגע נפרדת של שני המושבים (167.970 שניות) חיבור דרך `child_entered_tree` לפני ההטלה והתאמה לפי מזהה ההטלה והקורבן קלטו אות אחד בכל מושב.
- בגרסה המתוקנת עברו 8/8 בדיקות Sundial ב־373.759 שניות. הן כוללות את שמונה הסיומות בדו־קרב ומול קרפדה נעה, קרן מתמשכת, שחזור הגודל לאחר פרישה, חסימה, שינוי נאמנות, בוט, הגנה ומדידת צללית.
- רץ הלוגיקה הרשמי עבר 531/531 ב־722.894 שניות קיר (699.978 שניות לפי הרץ), כולל שלוש בדיקות הטבעת. אזהרת המרת `NaN` ל־`null` הופיעה בבדיקת `test_ten_thousand_garbage_values_always_clean` שעברה.

## שחזור בענן

Godot 4.7.2 ed1daf0bf על Linux. ייבוא 25.822 שניות, הידור 1/1 ב־45.585 שניות ובדיקת הרישום 280 סדרים ו־316 סקריפטים ללא שגיאות ב־39.333 שניות. בגרסה השנייה הייבוא ארך 30.203 שניות. בדיקת הרישום החוזרת נתנה 280 סדרים ו־316 סקריפטים ללא שגיאות ב־128.701 שניות. בכל תהליך נוצרו תיקיות נפרדות למשתני הסביבה. אחרי הייבוא הראשון הוגדר זמנית `threading/worker_pool/max_threads=1` בקובץ מקומי.

```bash
run_combined() (
  d=$(mktemp -d)
  for k in HOME XDG_DATA_HOME XDG_CONFIG_HOME XDG_CACHE_HOME APPDATA LOCALAPPDATA ORDAN_DUEL_RESULTS; do
    mkdir "$d/$k"
    export "$k=$d/$k"
  done
  export ORDAN_TEST_TRACE=1
  time godot --headless --single-threaded-scene --fixed-fps 120 --path . --log-file "$d/log" "$@"
)
run_combined --import
ap=bone_porter,behemoth,waxing,felled_tree,spark_fork,hanging_lens
aq=balloon,pinweight,wand_scale,wrench,scale_vertigo,sundial
ar=ar_bigfoot,ar_cushion,dusk_spire,hopvine,red_lens,ar_seam
for ids in "$ap" "$aq" "$ar"; do
  run_combined -- --probe pair_first_draw "$ids" 3 &
done
wait
run_combined -- --test test_compile.gd,test_pair_bot.gd,test_blade_wall.gd,test_spell_wall.gd
run_combined -- --test test_pairs_sundial.gd,test_pairs_sundial_read.gd
run_combined --script res://tests/run_suites.gd
```

בדיקת הרישום השתמשה ב־`-s tests/check_pair_batch.gd --` עם קובצי הבדיקות שהשתנו מאז AP, שש הסוויטות של AP, wave3ap, הבוט והקירות. לבדיקות הממוקדות שימשו `ORDAN_TEST_FIRST` ו־`--diag-cases-only` בלבד. הערך של `ORDAN_TEST_FIRST` הוא רשימת שמות `test_suite.test_method` מופרדים בפסיקים. להלן חלקי השמות לבחירה מתוך `test_pairs_<id>.gd`, לפי קבוצות הציור למעלה.

- AP בכל סדר `other_seat|bot_opportunities`. לפי סדר המזהים נוספו בהתאמה `projectile_frees`, `blocked_bone`, `reverse_contracts`, `late_cover`, `only_a_delivered`, `paid_waxing`. ב־wave3ap נבחר `wall_outlines`.
- AQ לפי סדר המזהים `other_seat|bot_opportunities|wall_cargo|paid_growth`, `rival_ward|pin_tracks|releases_without`, `rival_and_ward|silhouette`, `rival_bolt|wrench_bot|wrench_wall`, `other_seat|bot_opportunities|denied_contact|geometry_at`, `ward_rival|opposing_light`. נוספו `tactical_reader|immunity_rejects` מ־test_wand_scale_grip ו־`silhouette` מ־sundial_read.
- AR לפי סדר המזהים `rival_bolt|bot_reads|wall_silhouettes`, `reverse_seat|test_bot|wall_projection`, `other_seat|bot_opportunities|screen_projection|refused_bolt`, `seats_ward|choices_and_friend|hedge_at`, `rival_and_ward|choices|screen_at|allegiance`, `defense|choices|real_rival`. נוספו `heavier_section` מ־ar_bigfoot_boss, `stone_stops` מ־ar_pod ו־`refusal_after` מ־hopvine_contact.

## גבולות הראיות

הצלחה בציור ראשון מאשרת שיגור. בדיקות המגע מפעילות את עזרי התרגול הרגילים ונמדדות בנפרד. אין כאן כיסוי של כל הצורות מול כל יעד. [דוח AQ](verify_aq_combined.md) מתעד גם כשל קיים ב־Sight Edge בהרצת ארבע סוויטות יחד. שם עברו 30/31 מתודות בהרכב לעומת 10/10 בנפרד, עם אפס תאים שהוסרו ב־Burst, Wall ו־Rune בהרכב. הכשל נשאר פתוח ומחוץ לספירת 18 הסדרים. לא הופעל שוב שער המשחק המלא. אין כאן בדיקת הפצה, מדיה, טורניר או אישור סופי.

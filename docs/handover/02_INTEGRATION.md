# דוח איחוד, בדיקות ושחזור · 30 בדצמבר 2026

[חזרה לחפיפה](00_START.md) · [המשך הפיתוח המתוכנן](01_FURNITURE.md)

## פתיחה באותו מחשב

שמור על ענף המסירה כנקודת ייחוס. אם גיא מבקש להתחיל פיתוח, צור ענף עבודה חדש מקצה ענף המסירה. שורש הפרויקט הנכון במחשב המקורי הוא עותק עבודה של Git בכונן E. נתוני Git שלו משותפים עם המאגר בכונן C. אין למחוק את המאגר המקורי או להעביר את תיקיית העבודה לבדה. עותקי העבודה האחרים מציגים גרסאות אחרות.

```powershell
Set-Location -LiteralPath 'E:/Ordan_Int_20261226_CA/local/focusRelay30TA'
git status --short --branch
git log -2 --oneline
claude
```

ענף המסירה מקומי. לא בוצעה העלאה למאגר הציבורי, לא שונה `main` ולא נמחקו ענפי מקור. בדוק פרטיות לפני כל פרסום, כולל היסטוריה, מסמכי עבודה מקומיים ונתיבי מחשב. שמירות וסרטוני ההדגמה המקומיים נשארו מחוץ למסירה.

## שחזור עצמאי

אם אין גישה לעותק העבודה המקורי, השתמש בקובץ הגיבוי של הענף. יש לשמור לידו את קובץ ה־SHA256 ולהשוות את הגיבוב לפני שחזור. החלף את נתיב המקור אם הקובץ הועבר. בחר תיקייה חדשה. השחזור אינו מצריך את ענפי הביניים. לאחר שחזור, `origin` יצביע לקובץ המקומי. אין להניח שהוא GitHub.

```powershell
$bundle = 'E:/Ordan_Int_20261226_CA/Ordan-Claude-20261230.bundle'
Get-FileHash -Algorithm SHA256 -LiteralPath $bundle
Get-Content -LiteralPath "$bundle.sha256"
git clone --single-branch --branch handoff/ordan-claude-2026-12-30 $bundle Ordan-Resume
git -C Ordan-Resume status --short --branch
git -C Ordan-Resume log -2 --oneline
```

## מה נכנס

גרסת הקוד שנבדקה היא `2e425beb6a3b7451fee487a57b11ea76e3282a5e`. מזהה עץ המשחק שנבדק הוא `755de0cbe3c3ea485adc9838b74316001fc83b49`. מעליו יש שינוי תיעוד בלבד, כולל טיוטות טקסט ומפתח הצירופים. אפשר לזהות את הקוד שנבדק באמצעות `git rev-parse HEAD^` בקצה המסירה המקורי.

| מקור | תוכן והכרעות |
| --- | --- |
| `7c9607d1` | בסיס הפיתוח האחרון, 28 אסכולות, הצירופים, מגע באיברים, פעמון, קלידים וניתור מהקיר |
| `ed09187c` מהענף `integration/2026-12-27-cb` | שילוב אקדמיה, שיעורים, רמזי בוסים, תלמידים נעים, מצפן, אפקטים, עימות קרניים וזימונים |
| `4cbc2b9e`, `e1ba2eb8` | חיתוך גבעול Hedge Charge וקריאת סדר הלחשים של Red Mist ו־Impale בידי הבוט |
| `939e226b` | ניסוי הספר ביד השנייה. נדרש עוד אימות במשחק רגיל |
| `746b1911`, `b8ec8b0f` | תשתיות צילום ובדיקות שמע. נוספו גם בדיקות נבחרות מענפי בדיקה, לרבות `8fd7497d` ו־`2c1e978e` |
| עותק העבודה המקומי `bosses` על בסיס `751b61fb` | שינויים שטרם נשמרו באותו ענף הועתקו למסירה. הם כוללים תנועות שישה בוסים, רמזים, תצוגת מבחן, שפות ובדיקות. המקור נשמר |

האיחוד מרכז את התוכן הפעיל. מאות הפניות היסטוריות כוללות חזרות, תיקוני ביניים וגרסאות חלופיות. אין להסיק שכל ענף ישן הוא אב קדמון ב־Git. לפני המסירה נסקרו גם 136 עותקי עבודה אחרים בנתיבי המשחק. שינויים מקומיים נמצאו בארבעה מהם. התוכן הרלוונטי מ־`pairs`, `aqPatch29` ו־`apResume29` כבר קיבל מענה בגרסאות שנבחרו. התוכן החסר מ־`bosses` צורף. יש לשמור על המקורות לצורך בירור בעתיד.

בפתרון ההתנגשויות נשמרו הסמלים החדשים בקו יחיד, ובהם `X`, `two_bars`, `less_than` ו־`claws`. לא לחזור למילון הישן במיזוג ענף מוקדם. נשמרו צבע הקו, זיהוי הקצה, עיגול משך ההחזקה לאלפיות לפני ההשוואה בגבול Bolt ו־Ray, המגע באיבר, רמזי המורה ופעולה מובילה אחת בשיחה. במהלך האיחוד תוקנו גם הפניה חסרה ב־`tower_lesson.gd`, תנאי כפול ב־`film_pairs.gd` והתאמת רמזי ציור בלחץ לסמלים הנוכחיים.

## מה אומת במסירה

* ייבוא Godot 4.7.2 הסתיים בהצלחה. בדיקת טעינה נפרדת עברה על 221 סקריפטים שהשתנו תחת `scripts/` ו־`tests/` כולל סקריפטי עזר. בדיקת הטעינה אינה מכסה כלים חיצוניים.
* עברו 58 מקרים ממוקדים בארבע קבוצות. נבדקו בין השאר הכוונה ויומן, תנועת תלמידים, ספר, תגובת נגד, מגע בקיר, סימני ציור וקרבות בוסים. שמות המקרים המדויקים מפורטים בהמשך.
* בדיקה מבנית מול נתוני המשחק מצאה 756 סדרים שונים, קובצי מימוש וכיול ושמונה צורות בכל סדר. 6,048 רישומי הצורה הם ספירת הגדרות. הבדיקה לא שיחקה את כל הצורות.
* ספירת שער הבדיקות בעת המסירה היא 1471 קובצי בדיקה ו־12603 מתודות לפי סריקה סטטית. הערך ב־`tests/GATE.min` הוא 12572. אלו אינם מספרי הצלחות בריצה.
* לא הורצו כאן השער המלא, משחק אנושי, סיום קמפיין ברצף, משחק בשני מחשבים או מבחן איזון. הבדיקות שנעשו אינן הוכחה שהמשחק מוכן להפצה. נדרש סבב מלא על גרסה קפואה לפני מיזוג ל־`main`.

## הרצה חוזרת

מנוע Godot 4.7.2, פיזיקה Jolt בקצב 120 הרץ. ב־Windows השתמש בחלון PowerShell ייעודי ובנתיבים מבודדים כדי להגן על שמירות. הדוגמה מריצה את בדיקות הטלקינזיס הקיימות כפתיחה למשימה הבאה, בנפרד מהתוצאות שלמטה.

```powershell
$g = 'D:/godot/Godot_v4.7.2-stable_win64.exe'
$scratch = Join-Path ([System.IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
foreach ($key in 'APPDATA','LOCALAPPDATA','TEMP','TMP') {
    $dir = New-Item -ItemType Directory -Path (Join-Path $scratch $key) -Force
    Set-Item -Path "Env:$key" -Value $dir.FullName
}
& $g --headless --path . --single-threaded-scene --import
if ($LASTEXITCODE -ne 0) { throw 'Godot import failed' }
& $g --headless --path . --single-threaded-scene --fixed-fps 120 -- --test test_party_throw.gd
```

למשחק רגיל בחלון מבודד הרץ `& $g --path .`. לבדיקת השער המלא ב־Linux יש להגדיר את `GODOT` לנתיב המנוע, לייבא את הפרויקט ולהריץ [run_tests.sh](../../run_tests.sh) באמצעות `sh run_tests.sh` משורש הפרויקט. לבדוק את תוצאות הפענוח, [שער הפיזיקה](../../tools/gate.sh) ו[בדיקות הלוגיקה](../../tests/run_suites.gd) בנפרד אם התהליך נכשל או נגמר הזמן. אין להוריד את הסף כדי לעבור. אין לסמן ריצה שנקטעה כהצלחה.

## ראיות מקומיות

* תחת `E:/Ordan_Int_20261226_CA/evidence/Claude30` כל תת־תיקייה כוללת יומן ריצה. התוצאות הסופיות נמצאות ב־`ImportFinal`, `ScanFinal`, `GuideAF`, `ClashAF`, `PenBR` ו־`BossA`. ניסיונות קודמים נשמרו כדי לאפשר איתור תקלות.
* דוגמאות משחק מוקדמות יותר תחת `E:/Ordan_Int_20261226_CA/evidence` נמצאות ב־`Bells30/Encore/Ordan-Wall.mp4`, `Bells30/Encore/wall.html`, `Bells30/Encore/Ordan-Encore.mp4` וב־`Punch30/Ringside/Ordan-Ringside.mp4`. הן ממחישות את השינויים שקדמו לאיחוד. אין בהן הדגמה של רהיטים חדשים.

## הבדיקות שעברו לפי קבוצה

### GuideAF · 13

- `test_combat_glance.test_empty_grimoire_cannot_pin_a_missing_card`
- `test_combat_glance.test_default_cards_come_from_personally_learned_spells`
- `test_combat_glance.test_wrap_pin_retry_and_clear`
- `test_combat_glance.test_browsing_keeps_the_live_wand_and_aim_and_cleans_up`
- `test_story_guide.test_every_chapter_has_a_named_reachable_contact`
- `test_story_guide.test_story_tracking_ignores_skipped_pages_then_reaches_rector`
- `test_story_guide.test_story_contact_and_journal_controls`
- `test_story_guide.test_enter_follows_visible_journal_tab`
- `test_story_guide.test_guide_yields_to_prompts_and_interactions`
- `test_academy_guide.test_the_giver_offers_the_story_and_the_journal_keeps_the_classes`
- `test_academy_guide.test_a_class_beside_the_way_leaves_the_compass_alone`
- `test_academy_guide.test_the_compass_shows_which_way_to_turn`
- `test_people_walk.test_the_player_cannot_walk_through_them`

### ClashAF · 12

- `test_pair_bot.test_red_mist_estimate_requires_our_order_and_visible_leading_colour`
- `test_pair_bot.test_impale_estimate_requires_the_corner_decision_and_ice_colour`
- `test_pairs_hedge_charge.test_bolt_stem_follows_contact_and_only_a_crossing_cut_prunes_it`
- `test_splinter.test_paid_burst_leaves_spent_teeth_on_the_actual_rival`
- `test_splinter.test_frost_cocoon_catches_a_queued_splinter_before_it_lodges`
- `test_grimoire.test_ringside_guide_after_a_real_entry`
- `test_grimoire.test_ringside_effects_follow_the_language_and_the_form`
- `test_grimoire.test_echo_guide_after_a_real_entry`
- `test_grimoire.test_echo_guides_follow_order_form_and_language`
- `test_pot_motion.test_pot_sweeps_its_free_claw_without_moving_the_jar`
- `test_pairs_bell_shirt.test_a_running_wizard_can_bank_at_short_range`
- `test_pairs_chime_lane.test_keys_throw_one_runner_into_masonry`

### PenBR · 15

- `test_ending_hand.test_flick_and_release_with_or_without_stationary_samples`
- `test_ending_hand.test_release_boundary_and_a_deliberate_second_line`
- `test_ending_hand.test_settling_at_the_flick_tip_preserves_the_spell`
- `test_ending_hand.test_charge_before_the_flick_does_not_count_as_channel_time`
- `test_gate_beast.test_gullet_redirects_the_original_bolt_or_loses_to_a_counter`
- `test_gate_beast.test_box_fallback_and_blink_are_one_real_bite`
- `test_gate_beast.test_turning_ward_or_new_cover_stops_the_exit`
- `test_gate_beast.test_one_surface_for_both_creatures_and_the_flash`
- `test_school_pressure.test_topple_real_cone_ward_cover_and_immunity`
- `test_school_pressure.test_downburst_real_delay_escape_shelter_and_passing_bolt`
- `test_school_pressure.test_pressure_directions_and_hints`
- `test_pairs_u_returns.test_u_targeted_coats_keep_the_farther_attackers_identity`
- `test_pairs_u_returns.test_u_targeted_coats_never_choose_a_neighbour_for_a_stray_blow`
- `test_pairs_u_returns.test_u_keelbone_splashes_both_sides_but_obeys_the_local_radius`
- `test_pairs_u_returns.test_u_gusts_follow_the_incoming_line_even_without_a_named_source`

### BossA · 18

- `test_boss_motion.test_cloud_snaps_the_bolt_once_per_volley_and_releases_the_hail`
- `test_boss_motion.test_tome_rolls_the_marked_page_and_spares_the_ribbon`
- `test_boss_motion.test_whale_braces_for_a_delayed_rim_but_never_strikes_when_beached`
- `test_late_motion.test_moth_gathers_before_the_light_and_banks_as_it_sweeps`
- `test_late_motion.test_double_alternates_and_replays_each_return`
- `test_late_motion.test_lecturer_changes_desks_accepts_answers_and_braces`
- `test_boss_acts.test_moth_mother`
- `test_boss_acts.test_open_tome`
- `test_boss_acts.test_open_tome_one_stone_or_two_distinct_spells`
- `test_boss_acts.test_mirror_double`
- `test_boss_acts.test_forgotten_lecturer`
- `test_boss_acts.test_pot_heart`
- `test_boss_acts.test_devouring_cloud`
- `test_boss_acts.test_lumps`
- `test_boss_acts.test_ink_whale`
- `test_boss_acts.test_tab_points_at_the_current_seat_and_one_answer_at_a_time`
- `test_boss_acts.test_tab_tracks_the_cooling_lamp_and_a_lit_candle`
- `test_boss_acts.test_tab_never_recommends_the_colour_the_mirror_is_wearing`

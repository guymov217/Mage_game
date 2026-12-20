# Ordan: the title screen, the wizard maker and the robing room

The spec for how the game opens, how a new player designs his wizard, and where he changes that look later. It is
written before any of it is built; every number marked *impl* is chosen here and goes into data/tuning.json as
`title.*`, `maker.*`, `robing.*` or `look.*` with `impl: true` when it is built (px at 900 high, the tuning file's
convention; the px below are at **1080 high**, multiply by 0.833).

Guy's decisions this spec serves:

1. The game opens on a short **title screen**: the Ordan logo over the live night academy, with the main theme; the
   items are Continue (Start on the first run), Settings and Quit. After it the player stands in the academy court,
   and the academy itself stays the menu (DESIGN "האקדמיה כתפריט").
2. On the **first run the player designs his wizard** before he enters the academy. He can change that look at any
   time later, inside the academy, in a place built for it (the **robing room**), with a clear panel for the choices.

Above this file: docs/DESIGN.md ("האקדמיה כתפריט", "ממשק", "מראה: קוסמים, לא גלדיאטורים", "הגוף והבגדים",
"קריאוּת לפני יופי", "אישיות", "שפות ותרגום"); CLAUDE.md (never blocky, never hollow, clothes break, HUD and hub
never cluttered, no Hebrew in the game, 16 languages, L1 game-crisp sounds, real CC0 human voices only).
Beside it: docs/style/hud_hub.md (part B, the hub; A8 type; A11 settings; B8 pause), docs/style/wizard_detail.md
(the look's detail pass), docs/tech/clothes.md (the breakable cloth layer). Where those speak about their own
subject, they win; where this file changes them, it says so (section 9).

---

## 0. The decisions in one table

| Question | Decision | Why |
| --- | --- | --- |
| What opens the game | A language pick (first run only), then the title over the real academy scene, a slow 3-shot camera loop of 42 s | The academy is the menu; the title is its front door, not a separate screen world |
| Title items | Continue / Start, Settings, Quit (3 items) | Guy's list; nothing else is needed on that screen |
| Where Continue goes | The last place the player stood in the academy (one of 8 named arrival points) | Guy: "the last place in the academy" |
| Where the maker lives | In the robing room: the first-run maker and the later one are the same room, the same panel, the same code | One implementation; the first run teaches the place |
| Where the robing room is | A small room off the court's east side, door at plan (12.5, 0.5): 12.5 m from the spawn | Inside the 19 m rule of hud_hub.md B1; between the court, the lab passage and the wand house, on free ground |
| What can be changed | Body frame, robe cut, face, nose, eyes, iris, brows, hair, beard, colours of skin / hair / robe / trim / lining / sash / hat / boots, hat shape and droop, layer (hood, mantle, stole), robe front, house motif, accessories, wand wood and tip, name | Each is something the body, head, hat, palette and cloth systems can draw and break today or after the detail pass (section 4) |
| What cannot be changed | Height, size, mass, the body's voxels, joints, organs and colliders; the linen under the robe; anything that glows | The physics body is the target and is tuned for hits, severing and knockback: it is the same for every wizard (4.1) |
| How colours stay readable | Colours are curated swatches only (no free colour picker), each one measured against all 27 school accents and the Ward #f3ead2; one existing default is adjusted (4.6) | A rule that holds by construction, also on the wire: the look carries swatch ids, never RGB |
| How the look travels | A small versioned dictionary of ids in the save and on the wire; every key is cleaned on arrival, unknown keys dropped, bad values replaced by that key's default | Section 7 |
| Music | The current main theme `art/audio/music/menu.ogg` plays today; the Ordan theme candidate `theme_own.ogg` (music/first-pass) is wired behind the same key, and Guy picks | No main theme is recorded as approved by Guy on music/first-pass (section 2.6) |

---

## 1. The boot flow

### 1.1 The states

```
                 first run (no "look" in the save)                         later runs
launch ─► LANGUAGE ─► TITLE[Start] ─► MAKER (robing room) ─► COURT     launch ─► TITLE[Continue] ─► LAST PLACE
                                                              │                                         │
                                         the academy (hub) ◄──┴─────────────────────────────────────────┘
                                            │   ▲        │  Esc / Start: pause overlay (B8)
                       Duel dais / arch ─►  │   │        └── Quit ─► TITLE (the same live academy behind it)
                                         DUEL ──┘ (over or forfeited: back on the dais it left from, B2)
```

- **First run** is decided by one thing: the save has no `look` key (7.1). A brand-new save, and an old save from
  before this feature, are both first runs: the language pick pre-focuses the language the save already has, and the
  maker opens with the default look already filled in. Wherever a look is needed before that (`--hub`, `--duel`,
  a bot), the default look is used and nothing is written.
- **The language pick** (1.2) runs only on the first run. Later the language lives in Settings > Language (B8).
- **Title -> Start** (first run) walks the camera into the robing room and opens the maker (section 5). **Done**
  fades (`hub.fade_s` 0.6 s) to the arrival arch: the arch's lattice shimmers, the apprentice bows (B4). The first
  run's Done row carries one line under the button: "You can change your look at any time in the Robing Room."
  (only on the first run).
- **Title -> Continue** fades straight into the academy at the last place (1.3). Continue is focused by default.
- **Pause -> Quit** (hub or duel) returns to the title (it no longer exits the program). In the hub it is immediate.
  In a duel it asks first ("Leave the duel? It counts as a loss.": DESIGN "יציאה באמצע קרב נחשבת הפסד"), forfeits,
  and comes back to the title with the hub rebuilt behind it. Online, it leaves the room or the hub instance
  (`Net.leave`) before the title shows. **Title -> Quit** exits the program at once, with no confirmation.
- **Duel end** returns to the hub on the dais it left from (as built: `AcademySession.back_to_academy`).

### 1.2 The language pick (first run)

- Over the night academy, dimmed to 35 % with a scrim of `--night` #141a2e at 0.65 (the title's first shot behind
  it, the camera still; the music has already started, 2.6).
- **No heading text** (no language is known yet). Above the list, the academy mark (ring, stroke, diamond) in carved
  light, 64 px.
- **16 names, each in its own language and script** (Loc.LANGS): English, 简体中文, Русский, Español (España),
  Español (Latinoamérica), Português (Brasil), Deutsch, 日本語, Français, Polski, 한국어, 繁體中文, Türkçe, Italiano,
  Українська, ไทย. A 4 x 4 grid in that order (Steam's), each cell 360 x 64 px, 36 px text in that language's own face
  (`HubFonts.face(false, code)`: a Japanese name in a Japanese face). Centred; the grid is 1500 px wide at 1080 high
  and never wider than 86 % of the screen (it drops to 2 columns of 8 below 1280 px wide).
- **Pre-focus:** Steam's game language when Steam runs (`getCurrentGameLanguage`, mapped to our 16), else the
  save's language, else the OS locale (`OS.get_locale()`, `es_*` other than `es_ES` -> es_419, `pt*` -> pt_BR,
  `zh_TW`/`zh_HK` -> zh_TW), else English. One confirm sets it (`Loc.apply`, `settings.language`) and goes on.
- Focus look and sounds as the title menu (2.4). Esc / B does nothing here (there is nothing to go back to).
- **Fonts:** this is the one screen that shows all 16 scripts at once, so the Noto Sans CJK and Noto Sans Thai Looped
  faces that HubFonts plans to bundle must be in the build before this ships; the test (8.1) asserts every glyph of
  every name is in its resolved face (`Font.has_char`), never a tofu box.

### 1.3 Continue: the last place

The hub saves where the player is, as one of **8 named arrival points**, every time he passes within 3 m of one and
when the title or the program is left:

| Arrival point | Plan position, facing | Note |
| --- | --- | --- |
| `court` | (0, 0), facing the hall | the arrival rondel (today's spawn) |
| `hall` | (0, 28.5) on the hall floor, facing the arch | inside the doors |
| `dais_duel` | the Duel dais, facing the arch | a duel's return point |
| `dais_training` | the training dais | |
| `yard` | (-19, -9), facing the dummies | inside the yard gate |
| `library` | (-15, 8.5), facing the lectern | the vestibule |
| `robing` | (13.6, 0.5), facing the mirror | inside the robing room's door |
| `towers` | (0, 61), facing north | the hall's north door, once the tower walk opens |

Saved as `hub_place: "<id>"` (7.1). A place that does not exist in this build (a tower door still closed) falls back
to `court`. The pause overlay's "Arrive in: court / great hall" item (B8) becomes three-way: **where I left**
(default), court, great hall.

### 1.4 Dev entry points (main.gd)

The default changes from the direct duel to the boot flow, so the direct duel gets its own flag. All existing flags
keep working exactly as they do:

| Arguments (after `--`) | What opens |
| --- | --- |
| (none) | the boot flow (1.1) |
| `--duel` | the Duelling Courtyard directly (today's default: `Courtyard.open`), with the saved look or the default |
| `--hub` | the academy hub directly (`AcademySession.start`), no title, no maker, the saved look or the default |
| `--trials [id]` | the academy trials (beasts/chapter1), unchanged when it merges |
| `--probe name` | `res://tests/<name>.gd` as a scene, unchanged |
| `--test a,b` | the physics gate runner, unchanged |
| `--title` | the title, even on a first-run save (for probes) |
| `--maker` | the robing room with the maker open, the default look (for probes) |
| `--first-run` | the whole first-run flow on a throwaway save (`user://first_run_save.json`, deleted at start); never touches the player's save |

Save already keeps `--test` and `--probe` on a fresh test save; `--first-run` gets the same treatment, `--title` and
`--maker` too.

### 1.5 Boot timing

- The engine's boot splash is a plain `--night` #141a2e, no image (project setting), so nothing flashes white.
- The music starts the moment the first frame shows (2.6). The logo's reveal starts on black at 0.3 s.
- The academy builds behind the logo (AcademyHub with visuals, no player wizard spawned yet). When it is ready the
  black opens onto shot 1 over 1.2 s. Target: the first shot visible **within 4 s of launch** on the reference machine
  (GTX 1060 class); if the build takes longer, the logo simply waits on black with the music running. Nothing ever
  shows a loading bar.
- Returning to the title from the hub reuses the hub that is already built: the player's wizard is hidden, the camera
  flies to shot 1 in 1.5 s, no reload. From a duel, the hub is rebuilt behind a 0.6 s fade.

---

## 2. The title screen

### 2.1 The picture: the real academy

The title is the AcademyHub scene itself (built by `AcademyHub.build`, visuals on, its living life on: lamps,
banners, moths, the hall's warm doors), seen by a title camera. No player wizard; two or three of the academy's
background wizards may cross the court as puppets (hud_hub.md B10) when they exist; until then the court is empty.

**Three shots, one loop of 42 s.** Each shot is a single slow move with ease-in-out (smoothstep) on position and
aim, no shake, no roll; between shots a 0.8 s dip to 30 % brightness (cheap, no second render), centred on the cut.

| Shot | Time | Camera (plan metres, height above the court floor) | What it shows |
| --- | --- | --- | --- |
| 1. The front door | 0-14 s | from (0, -6) at 4.5 m, looking at the hall doors (0, 25, 3 m); dolly forward 6 m and down 1.5 m | the arrival arch from behind, the brass lines, the hall's warm open doors (the brightest warm area: the main sign) |
| 2. The court at night | 14-28 s | from (-9, 4) at 1.7 m, a lateral track 5 m east along y 4, aim held on the Waystand's lamps then panning to the robing room's lit window | lamps, moths, the Waystand, a glimpse of the robing room's coloured cloth bolts in its window |
| 3. The towers and the sky | 28-42 s | from (2, 12) at 2.2 m, looking north-west over the hall roof to the Elements and Forces towers; tilt up 18 degrees to the stars | the lantern rooms, the clouds over the moon, the sky |

Field of view 50 degrees vertical (the title is composed for 16:9; 2.5 says what wider screens add). The loop
repeats forever; the logo and the menu never move with it. Every shot keeps the logo's zone (the upper third) over
sky or dark roof, never over the bright hall doors (the logo must read): checked in the probe stills.

### 2.2 The logo

- The word **ORDAN** in Latin capitals (the name is a brand: never translated, never in another script; no Hebrew).
- **Carved-light lettering, not a font.** Our own letterforms, drawn cell by cell on a grid 28 cells high (serifed,
  narrow, chiselled: wedge serifs and a slight flare at the stroke ends, in the spirit of carved inscriptions, drawn
  by us; Cinzel stays the menu's heading face, never the logo's), made by `tools/gen_logo.py` into
  `data/logo_ordan.json`: voxel stone letters 1 cell = 1.1 cm at their 3D size, each letter a slab 6 cells deep with a
  bevelled face, and a **groove 2 cells wide cut along the middle of every stroke that holds light**: a warm
  parchment-brass light (#e6d3a8, C* under 25, never a school colour, never the Ward #f3ead2 itself), emissive 1.4,
  with a soft bloom. Under the word, the academy mark (ring, stroke, diamond) as a thin carved rule. It is never one
  of the 27 casting glyphs (the stroke is straight; the mark is the hub's own).
- **3D, in the scene**: a node held 2.4 m in front of the title camera (so the moonlight and the bloom fall on it as
  on the world), drawn on top of the world (no depth test against it), its stone lit by the moon key and a faint
  warm fill. A drawn `Label` or `Font` is never used for it.
- **Reveal (first show only, 2.0 s):** the groove's light runs through the letters left to right like a lit fuse
  (0.12 s a letter, eased), the stone fades in under it from 0 to 100 % over the same 2.0 s, the mark's rule draws last
  (0.4 s). Any input skips the reveal to its end. Later shows (back from the hub): the logo fades in over 0.6 s.
- **Idle:** the groove's light breathes +-6 % at 0.15 Hz. Nothing else moves.
- **Size and place:** the word is 46 % of the screen width at 16:9, never wider than 900 px (at 1080 high) on wider
  screens; its cap height is centred at 27 % from the top.

### 2.3 The menu

- **Items:** **Continue** (**Start** on the first run), **Settings**, **Quit**. Three items, centred, stacked, their
  centre at 70 % from the top (built: 57 %, `title.menu_y_k`; at 70 % the brass line from the spawn to the hall ran
  up through Settings and Quit in the first shot, and it ends at the hall's steps at about 69 %, so the words now sit
  above its end, over the lit doors). Item text 40 px: Cinzel bold for the Latin-script languages, otherwise the language's own
  bold face (HubFonts: Alegreya Sans for Cyrillic, the CJK, Korean and Thai faces), letter spacing +6 % in Latin scripts, 64 px apart. Parchment #e8dcc0 at
  70 % for idle items, 100 % for the focused one. A 0.6-alpha `--night` soft shadow 2 px under the text, nothing else:
  **no panel, no box, no frame, no version text, no news, no "press any key"** (the build tag goes only in Settings >
  About, small).
- **Settings** opens the same settings pages as the pause overlay (B8: Video, Audio, Controls, Language,
  Accessibility, HUD), in the same narrow parchment column in the left third, over the title (the logo fades to 30 %
  while it is open). One implementation (HubUI's pause pages), not a second settings screen.
- **Esc / B** on the title: closes Settings if open; else nothing (Quit is an item, never a key).

### 2.4 Focus, input and sounds

- **Focus look:** a brass underline (#c9a24a at 90 %), 2 px, grows from the word's centre to its full width over
  0.12 s (ease-out), with a small brass diamond 10 px to the left of the word. The same brass underline as B8, so the
  whole game has one focus language.
- **Keyboard:** Up/Down or W/S move, Enter or Space confirm, Esc back. **Gamepad:** d-pad or left stick move (repeat
  0.35 s then 0.12 s), A confirm, B back. **Mouse:** hovering focuses, click confirms, the cursor visible on the
  title and the language pick only. Every item is reachable without a mouse; the first input device seen sets the
  glyphs shown in Settings (A10).
- **Sounds (L1 game-crisp, docs/style/sound_style.md):** focus move: a short dry stone tick (the existing `tick`
  family, -18 dBFS peak, 40 ms); confirm: a single clean stone tock with a short soft air under it (`tock_confirm`,
  120 ms, no tail beyond 200 ms); back: the same tock pitched down 3 semitones, quieter (`tock_back`); the logo
  reveal: a soft rising lattice shimmer (`lattice_rise`, 1.8 s, the academy ward's own sound family, quiet). No
  click onsets, no bit-crush, no tuned scale steps (CLAUDE.md sound rule). All through `Sfx.ui`.

### 2.5 Safe areas and aspect ratios

- Title-safe margin: 5 % of the width and of the height on every edge; the logo, the menu and the language grid stay
  inside it.
- **16:9** (1920 x 1080, 1600 x 900): the reference composition.
- **16:10** (Steam Deck 1280 x 800, 1920 x 1200): the camera keeps its vertical field of view (50 degrees), so the
  extra height shows a little more floor and sky; the logo and the menu are placed by percentage of the height. At
  800 high the menu text is 28 px (never under 28 px on the Deck).
- **21:9 and 32:9** (2560 x 1080, 3440 x 1440, 5120 x 1440): the project's stretch is `canvas_items` / `expand`; the
  vertical field stays 50 degrees and the sides show more academy. Each shot is composed so everything that matters
  sits in the central 16:9; the side extensions must show real dressing (walls, lamps), never the ward edge or
  unbuilt ground (checked in the 21:9 and 32:9 stills). The logo is capped at 900 px wide and the menu stays centred.
- **4:3 and narrower** (rare): the vertical field narrows to keep the central 16:9's width at 75 %.

### 2.6 The music, and the handover to the hub

- **Which theme:** music/first-pass has the Ordan main theme of our own (`art/music/ours/theme_own.ogg`: D dorian,
  75 BPM, 53 bars, loops bars 38-53 from 118.4 s, written for "the title screen and the academy walk", music_brief.md
  section 4), but **its docs record no approval by Guy**; the ElevenLabs version is blocked (free account). So the
  title plays **the current main theme, `art/audio/music/menu.ogg`** (the game's present menu theme), and the build
  reports that plainly. The track is one key, `title.theme` (path, loop start in seconds, whole-file loop when 0), so
  Guy's choice of `theme_own.ogg` (loop start 118.4) or an ElevenLabs theme is a one-value change and nothing else.
- **Fade-in:** from silence to -16 LUFS (the brief's theme level) over 4.0 s, starting with the first frame.
- **Into the academy:** the theme does not restart and does not stop: the main theme is also the hub's music (music
  brief section 4). On Continue / Done, the theme ducks 3 dB for the 0.6 s fade's whoosh, then returns; the hub's
  ambience bed (wind, fountain, the hall's low murmur, lamp hiss) fades in under it over 3.0 s. The title has no
  ambience of its own (the theme alone), so the arrival in the court is felt as the world's sound opening up.
- **Into a duel:** the hub's existing behaviour (the battle music of the map, once it is wired); back in the hub the
  theme resumes from its loop point with a 2.0 s fade-in.
- **Back to the title** from the hub: the ambience fades out over 1.5 s; the theme carries on.

### 2.7 No clutter

On the title screen the only things on screen are the logo and three words. No version number, no build tag, no
online status, no news panel, no social buttons, no player name, no controller hints at the bottom (the focus moves
and confirms the same on every device; the language pick and the menu are self-evident). Settings shows device glyphs
as B8 does.

---

## 3. The robing room (the place)

### 3.1 Where it is

A small stone room of its own on the court's east side (plan metres, hud_hub.md B2 frame; the spawn at (0, 0)):

| What | Plan |
| --- | --- |
| Room | x 12.5..19.0, y -4.4..2.4 (6.5 x 6.8 m inside the walls), one storey, 5.0 m to the ceiling beams, a pitched roof like the wand house's (it reads as the wand house's smaller neighbour) |
| Door | the court's east wall, the bay at y 0.5 (today a plain `hub_wall`, it becomes a `hub_door_wall`): door at (12.5, 0.5) |
| From the spawn | 12.5 m along a new brass line: 6.0 s walking (2.1 m/s), 3.3 s at the hub stride (3.8 m/s) |
| Clear of | the lab tower ring (centre (24, 8.5), r 7: at x 19 it starts at y 3.6; the room ends at y 2.4), the lab passage (y 7..10), the wand house (y <= -5) |

The build asserts the room's pieces overlap no other piece of the hub (8.6).

### 3.2 What is in it (a place, not a menu)

Everything is a Breakable (everything breaks; the academy repairs it, B5), lit and dressed to the environment bar:

- **The tall mirror** on the east wall, facing the door: a three-leaf standing mirror, 2.4 m tall, the leaves at 20
  degrees, silvered glass with age spots in a carved wooden frame with **brass fittings** (brass = "you can use
  this", B3). The glass shows a cheap, dim reflection (a ReflectionProbe updated once on entering, roughness 0.15):
  enough to read as a mirror, never a second camera.
- **The robing dais**: a low round wooden turntable (1.6 m across, 0.12 m high) in front of the mirror, at
  (16.6, -1.0). The player stands on it while the maker is open; it turns with the preview's rotation.
- **The cloth wall** (north wall): shelves of folded cloth bolts in the robe swatches (4.6), a rack of three robes on
  hangers that sway when a door draught or a passing body moves them, a hat stand with the five hat shapes (4.4), a
  wand rack with the six woods. The swatches seen in the panel exist on the shelves: the place shows the choices.
- **A cutting table** (south wall): shears, chalk, a pin cushion, a measuring tape hanging off its edge, a candle
  lamp. No NPC tailor (an extra speaking character is not needed; if one is added later, his voice is real CC0
  mumbling and he never blocks the dais).
- **Light:** a tall window in the north-east corner lets the moon in (the same moon as the court: the key), two candle
  sconces either side of the mirror (2700 K, unshadowed, energy 0.6) and one warm shadowed lamp over the dais (the
  only shadowed omni in the room, within the B10 budget). The preview is therefore lit like the academy (5.3).

### 3.3 How it is found and entered

- **Signage (B3):** signature light: the window glows warm with the cloth bolts' colours silhouetted in it, seen
  from the court and in title shot 2. Banner emblem: a filled robe silhouette (sleeves out, filled shape, never a
  single-stroke line, so never a casting glyph). Sound at the door: a soft cloth rustle and, now and then, two dry
  shear snips (L1). A brass line from the arrival rondel to the door ends in the robe emblem at the threshold.
- **The plaque** beside the door, with its card (B6): "The Robing Room" / "Change your robe, your hat and your face.
  It costs nothing." Shown the first 3 times the player passes, then on look plus "[E] Read".
- **Using it:** walk in; within 3 m of the mirror and looking at it (the B3 8-degree cone) the mirror's brass rims
  light and the prompt "[E] Change your look" shows (the device glyph plus the verb, 24 px). Use it: the wizard walks
  himself onto the dais (0.6 s, his own controls driven, as `walk_path`), turns to face the mirror, the camera glides
  to the maker's framing (0.8 s, ease-in-out) and the panel slides in (5.1). No loading.
- **Leaving:** Apply or Cancel (5.6): the panel slides out, the camera glides back behind him (0.8 s), he steps off
  the dais toward the door, control returns. The robing room is a "sheathed wand" zone (B1.5): no casting.
- **Cost-free:** every change, any number of times, costs nothing (no coins, no unlocks). Cosmetics earned later
  (season rewards, DESIGN "דירוג") appear in the same catalogue as extra swatches and shapes, marked by a small wax
  seal on their chip; they still pass every rule of section 4.
- **Online hub:** others see the player on the dais (a puppet, B10); his new look is sent when he applies (7.3).
  While he is in the maker his wizard keeps his old look for others; nobody sees the half-made look.

---

## 4. The wizard maker: what can be chosen, and why it can be drawn and broken

### 4.1 What is fixed for every wizard (and why there is no height slider)

Every wizard is the same physics body: data/body.json's 10 parts, their grids (torso 16 x 22 x 10 voxels of 2.75 cm,
the head 10 x 12 x 10, each limb 6 x 14 x 6 or 8 x 16 x 8), their joints, their masses (torso 32 kg ... a shin 4.5 kg),
their organs and bones, 1.83 m from the soles to the crown. Hits, severing (voxel counts at the cut), knockback
(mass and inertia), the Ward's push, falls and the cloth thresholds are all tuned on this body; the hitbox is the
same for both duellists. So:

- **No height, size, limb length or weight option.** A shorter or slimmer wizard would be a smaller target, a heavier
  one would be pushed less: a cosmetic choice must never change a number in a fight (DESIGN "אישיות": all archetypes
  are cosmetic only). The visible differences in stature come from the **hat** (0.42-0.62 m of hat over the same
  crown), the **frame** (drawn shoulders, waist and hips) and the **robe cut**.
- **The frame is drawing only**, inside the same voxel boxes, as the three identities are today: wizard builds keep
  their boxes (FineBody.fit_man cuts only the gladiators' shins), so a frame is only safe if the drawn body still
  matches where it is struck. **Safe range of the build radii** (data/wizard_identities.json `build`, metres): each
  radius within 0.95 x the smallest and 1.05 x the largest of the three shipped identities:

  | Radius | Shipped range (adept / scholar / master) | Safe range for any frame |
  | --- | --- | --- |
  | chest (x, z) | 0.134-0.145, 0.098-0.106 | 0.127-0.152, 0.093-0.111 |
  | waist (x, z) | 0.112-0.135, 0.086-0.110 | 0.106-0.142, 0.082-0.116 |
  | hips (x, z) | 0.128-0.140, 0.094-0.102 | 0.122-0.147, 0.089-0.107 |
  | shoulder | 0.040-0.044 | 0.038-0.046 |
  | upper arm (a, b) | 0.038-0.042, 0.032-0.036 | 0.036-0.044, 0.030-0.038 |
  | forearm (a, b) | 0.034-0.038, 0.025-0.027 | 0.032-0.040, 0.024-0.028 |
  | thigh (a, b) | 0.062-0.070, 0.044-0.048 | 0.059-0.074, 0.042-0.050 |
  | calf (a, b) | 0.042-0.046, 0.029-0.031 | 0.040-0.048, 0.028-0.033 |
  | neck | 0.044-0.050 | 0.042-0.053 |
  | belly | 0 or 1 | 0 or 1 |

  And every frame must pass, measured, before it ships: tests/test_hit_match on that build (air <= 7 %, sink <= 5 %,
  miss <= 1 % per part, the man's numbers after fitting), the tailored stance (thighs 17.5 +- 4 degrees,
  data/wizard_identities.json "tailored_stance"), the stance probe's trunk lean (the sleeve shell lesson in
  gen_wizard_body.py: `SLEEVE_SHELL_MAX` 0.03, `LEG_SHELL_MAX` 0), and the body suites (8.4).

### 4.2 How the choices are made (the data model)

Three mechanisms only, all of them already how the game draws a wizard; nothing here adds, moves or removes a body
voxel, an organ, a bone or a collider:

1. **Pre-generated shapes** (offline, Python, validated by the suites): body builds (frame x robe cut), wizard faces
   (with their noses, hairs, beards, brows and spectacles as cell sets, the Wrecksmith head-template form), hats.
2. **Cell masks** chosen at layout: every optional piece of cloth (hood, mantle, stole, robe opening, house motif
   bands, boot fastenings, pouch, satchel, scroll case, amulet, sash tails) is generated into every build as cells
   flagged with an option code (a new per-part array `opt`, one int per cell, 0 = always); the look's options keep
   their cells, the rest are dropped before the layout is built. Order is kept, so two computers with the same look
   build the same cell list (the cloth ops' anchor cells match: 7.4).
3. **Palette recolour** (FineBody.variant, as the robe colour is today): every colour is a palette slot the look
   sets; head cells carry roles (skin, hair, beard, brow, iris, lip ...) the look colours (FineHead's own `_color`).

A look is turned into a **build key** `<frame>_<cut>~<hash of mask and palette>` (FineBody.variant extended with the
mask). The key is computed once per look and shared by every wizard wearing the same look. The cloth layout (per
build key, as today: docs/tech/clothes.md 2.1) and the variant palette follow it.

### 4.3 Body and robe

| Choice | Options | Source and rule |
| --- | --- | --- |
| **Frame** | 4: **Lean** (the adept's build), **Spare** (the master's), **Soft** (the scholar's, belly 1), **Fine** (new: shoulders 0.040, chest 0.130 x 0.100, waist 0.104 x 0.082, hips 0.142 x 0.100: narrower above, fuller hips; the archetype "מכשפה" needs it) | gen_wizard_body.py, a `frames` block in data/wizard_options.json, every radius inside 4.1's safe range |
| **Robe cut** | 3: **Straight** (the adept's robe: hem 0.20 m, sleeve 0.15), **Scholar's** (hem 0.17, sleeve 0.16, 9 folds), **Long** (the master's: hem 0.14, sleeve 0.17, deepest drape) | the identities' `robe` blocks, unchanged, now a separate axis |
| **Robe front** | Closed / Open below the sash (the inverted V onto the linen under-robe, banded both sides: wizard_detail.md 4.4) | cell mask; the under-robe is linen (fixed colour, 4.6) |
| **Layer** | None, Hood (folded on the back), Mantle (shoulder capelet to above the elbows, velvet), Stole (two long bands to mid-thigh, velvet, embroidered) | wizard_detail.md 4.4 layers, cell masks (`acc` 1..4); never two at once (they share the shoulders' cells) |
| **House** | 5 motifs for the bands: Elements "ember steps", Forces "crossed cords", Mind "lozenge and seed", Life and death "root and leaf", Meta "folded square" | wizard_detail.md section 5; band cells per house as cell masks; the rank rules above and below the motif are **not** a choice: they follow the player's rank (band count and width, wizard_detail.md 4.10) |
| **Boot fastening** | Laces, Two straps with brass buckles, Cloth binding | wizard_detail.md 4.8; paint slots per fastening (the unchosen ones take the plain boot colour) |
| **Sash tails** | Short knot / Two long tails (to mid-thigh, fringed) | cell mask; tails are loose cloth (the clothes layer's sash-tail region) |

12 builds (4 frames x 3 cuts) are generated, each with all its option cells. Their files are split per build
(`data/wizard_builds/<frame>_<cut>.json`, read when first needed, so a duel reads two at most): <= 1.5 MB each,
<= 18 MB in all, parsed in <= 150 ms each on the reference machine (if JSON parsing is slower, the build files become
Godot binary resources; the spec's number stands, not the format). Cell budget: wizard_detail.md 6.2 (<= +10 % over
today's cells for the kept cells of any look).

### 4.4 Head, face and hair

The wizard heads move to **the Wrecksmith head-template form** (data/fine_head.json's: per-cell feature codes,
bits and shade `k`; `noses` as drop/add sets; `hairs` and `beards` as cell sets laid on that face), generated per face
by tools/gen_wizard_head.py. FineHead already composes a face, a nose, a hairstyle and a beard, and colours hair,
beard, brows, iris and skin at run time (`_cells_for`, `_nose_for`, `_look`, `_color`): the maker drives that, with
wizard faces and wizard styles of our own (no gladiator style names, no gladiator heads). Today's wizard heads bake
their colours per cell (`c[10]`); this changes them to roles, so hair and skin colour become choices. The detail
pass's face and hair stamps (wizard_detail.md 4.1, 4.2) are written as feature codes in the same move (section 10
orders the two).

**All faces share one cranium** above the brow ridge and behind the ears (the generator enforces it, within
+-1 fine cell), so every hairstyle and every hat fits every face.

| Choice | Options | Notes |
| --- | --- | --- |
| **Face** | 8: young narrow (the adept's), middle broad (the scholar's), old long (the master's), young round, middle lean, and three women's faces (young, middle-aged, old) | each its own file `data/fine_head_wizard_<face>.json`; age marks belong to the face (wizard_detail.md 4.1) |
| **Nose** | 4 per face: the face's own, straight, hooked, broad | `noses` drop/add sets fitted per face |
| **Eyes** | 3 lid shapes: open, hooded, narrow | paint stamps (lid line, crease, lower lid); the sockets stay in the shape |
| **Iris** | 6: dark brown #3a2a1e, brown #4b3a2a, hazel #5e5a3a, green-grey #4a5a48, blue-grey #3c4a52, grey #5a5e62 | never a saturated or glowing eye (spells are the only saturated thing) |
| **Brows** | 4: thin straight, thick straight, heavy tufted, arched | cell sets per face (+1 cell tufts), coloured from the hair |
| **Hair** | 9: bald, close crop, swept back with a knot at the nape, long and loose to the shoulders, long with one braid, short curls, receding with side hair, bald on top with cropped sides, a low bun at the nape | `hairs` per face; all stay inside the hat envelope (the cranium + 1.5 cm above the brim line), so the hat never cuts through hair |
| **Hair colour** | 12: black #14100e, dark brown #2a1f18, brown #3d2a1c, chestnut #5a3a22, auburn #6e4428, dark blond #7a5a3a, ash blond #9a8a6a, sandy #a38458, grey-brown #6e665c, iron grey #8f877c, silver #a39a8c, white #d8d4cc | C* <= 40, never emissive |
| **Grey** | 4 steps: none, flecked (25 %), streaked (60 %), all grey | each hair cell carries a seeded grey rank in the template; cells under the step turn grey (#a8a29a), clumped in strands, the same on every computer |
| **Beard** | 8: none, stubble (paint), short boxed, full, long braided with a copper ring, forked, goatee, moustache only | `beards` per face; long beards end above y 1.25 m (never over the sash's knot or the wand hand's path) |
| **Beard colour** | as the hair (default) or any of the 12 hair colours; its own grey step | |
| **Spectacles** | none, reading lenses: a narrow rectangular wire frame (brass or dark iron) | head cells (a `specs` set per face). **Never round lenses and never half-moon lenses** (wizard_detail.md 1.3: no Harry Potter); the frame is wire only, no glass tint over the eyes, so the eyes still read |
| **Skin tone** | 10: #f2d6c2, #e8c4a8, #d8b49a, #c99d7c, #b98d6a, #a57653, #8a5d40, #734a32, #5c3a27, #46291b | the hands' mesh takes the same tone (wizard_detail.md 4.3); each tone is at least 0.33 (RGB) from FineBody.FRESH, MUSCLE and BLOOD, so a wound always reads red on any skin |

### 4.5 Hat, boots, accessories, wand, name

| Choice | Options | Notes |
| --- | --- | --- |
| **Hat shape** | 5: straight cone (adept), wide brim with a folded tip (scholar), tallest crooked (master), short cone with a wide flat brim, soft tall slumped | generated once each on the shared cranium (`data/wizard_hats/<hat>_<droop>.json`); height 0.42-0.62 m: every hat reads as a tall pointed hat from 20 m (DESIGN). The hat is cosmetic in the armour system (it stops nothing, weighs nothing) and flies off on a hard blow as today |
| **Droop** | 3: upright, bent, slumped | pre-generated (15 hat files, each <= 180 KB); the clothes layer's hat regions (crown, brim, tip, band: `cloth.hat_tip_t`, `cloth.hat_brim_t`) are by height and hold for every shape |
| **Hat felt** | "As the robe" (default: the robe darkened by `wizard.hat_darken`) or any robe swatch, darkened the same way | the derived colours pass the robe rules too (4.6) |
| **Hat band** | colour: any trim or sash swatch; ornament: none, brass buckle, seal charm, patches | wizard_detail.md 4.7 roles |
| **Boots** | leather colour: 6 (4.6); fastening (4.3) | leather (kind 2) |
| **Belt pouch** | on / off | leather, on the sash at the left hip |
| **Satchel** | none, book satchel, scroll case | wizard_detail.md 4.6 |
| **Amulet** | none, or a small pendant on a cord at the chest in one of the 5 tower emblems (filled shapes), brass or dark stone | 4 x 4 cells at most; never glowing; never a casting glyph (the emblems are filled shapes, B3) |
| **Rings** | 0, 1 (left ring finger), 2 (+ wand hand index) | tori in the hand mesh (wizard_detail.md 4.3, now a choice: section 9) |
| **Wand wood** | 6: ash #c8b48e, oak #9a7a52 (today's), walnut #5e4330, yew #8a4f34, blackthorn #3a2e2a, birch #d6cfc0 with dark bark marks | the drawn wand only (`_wand_draw`); the wand's voxels, length (`wizard.wand_voxels`), grip and tip voxel are unchanged, so the conducting arm, the trace and the charged orb sit where they always do |
| **Wand tip** | 4: plain rounded, brass ferrule, bone cap, carved knot | the tip glows in the school's colour as always; the cap's material never glows itself |
| **Name** | 3-16 characters | see below |

**The name.** Letters of any of the 16 languages' scripts, digits, a space, an apostrophe or a hyphen; trimmed; no
two spaces in a row; control, bidi-override and zero-width characters stripped (Net.clean_name's rules, 16 cells).
Default: the Steam persona name when Steam runs; else a generated academy name from two original syllable lists
(`data/names.json`, e.g. "Aldric Venn": never a name from any wizard book or film); the OS user name is never read.
Typing: a text field with the keyboard; on a gamepad, Steam's floating gamepad keyboard (Big Picture, Deck) when Steam
runs, else Godot's virtual keyboard. Others see the name through Steam's text filter when it is available. Names are
shown only where hud_hub.md allows (hub, lists, the seal card), never over a duellist in a duel (A3).

**Wand hand** is not in the maker: it is a Controls setting (A11, left-handers). The preview follows it.

**Voice** is not offered yet: the wizards' voices are real CC0 human mumbles (CLAUDE.md), and only one voice set
exists. When the voices branch has two or more real voice sets (for example a lower and a higher register), a
"Voice" row is added here with a 1 s sample on focus; until then every wizard uses the one set.

### 4.6 Colours: curated swatches, measured against the schools and the Ward

**There is no free colour picker.** Every colour is a swatch from data/wizard_options.json, chosen by the art
director and measured by a test (8.1). The look stores swatch ids, so no look, saved or received, can carry an
illegal colour. The rules (CIEDE2000 on sRGB D65; the 27 school accents of data/schools.json; the Ward #f3ead2):

| Swatch set | Lightness L* | Chroma C* | Distance from every school accent | From the three dark accents (water #1049c1, shadow #5b4a8a, gravity #3d2b66) | From the Ward |
| --- | --- | --- | --- | --- | --- |
| Robe (and hat felt, derived) | 24-58 | <= 25 | >= 12 | >= 15 | >= 25 |
| Trim, lining, sash, hat band | 14-72 | <= 35 | >= 5 (an accent may never be a school's colour) | - | >= 20 |
| Boots | 8-40 | <= 25 | - | - | - |
| Skin | (4.4) | - | - | - | - |
| Linen (shirt, trousers, under-robe) | **fixed** #b9b2a2 family, not a choice | | | | |

Why: the robe is the large mass the foe's glyph is read against and the wounds are read on; school colours are the
only saturated things in the game (style guide), so a robe that sits within reach of an accent would blur "what is he
casting". The three dark accents get a wider margin because their traces have the least light to stand on. The Ward
stays neutral warm white and nothing on a wizard may read as a Ward. Linen stays fixed because the clothes layer's
readability depends on it (pale, far from skin and blood: clothes.md 5).

**The robe swatches (24)**, all measured (min distance to an accent in brackets):

slate #50535f (15.4), umber #5b4a3f (14.2), moss #3f5446 (26.2), brick #6e3b38 (16.5), wine #5c303e (18.2),
mauve #684750 (18.7), dusty rose #825f68 (20.1), clay #835f5b (14.3), peat #503929 (17.0), ash brown #5b4d45 (14.9),
oat #8d7e75 (14.3), olive #594f37 (13.5), stone #6e685b (12.7), bran #878173 (15.7), lichen #4c533a (20.5),
sage #646b51 (18.2), forest #22452c (30.5), fern #546e5a (24.8), sea #30574f (28.9), juniper #487068 (28.2),
deep teal #144449 (23.9), storm #426f75 (24.0), heather #62505c (16.2), pewter #696673 (17.3).

**One existing colour is adjusted:** the adept's slate #4a4f63 (`look.robe_a_hex`) sits only 12.3 from the shadow
school's #5b4a8a, under the dark-accent margin; it becomes **#50535f** (CIEDE2000 3.8 from the old one: the same
slate, a touch greyer). The second duellist's brick #6e3b38 (`look.robe_b_hex`) passes as it is. Every hat felt
derived from these (x 0.7) stays >= 14 from every accent.

**Trim (12):** parchment #8f8a76, old gold #a08a62, copper #9a6a3e, pewter #8d8f8c, ash #a39d94, slate blue #6f7f8f,
plum #7a6070, teal grey #5f807a, umber #6e5440, rust #8a5a44, moss gold #8a8457, verdigris #6f8a7a. **Lining (8):** ochre grey #8a7f5e, green grey #46524a, rust brown #6a4232, indigo grey #3c4058,
wine #5a3440, teal #3a5452, oat #9c9178, plum #4e3c4c. **Sash (10):** night #2d3040, peat #3a2c24, pine #2a3a30,
wine #3c2a2e, deep blue #2c3a44, olive #403a28, ash #33302c, plum #3a2d3c, ochre #5e4f32, rust #5a3a2c. **Boots (6):**
black-brown #2b2420, dark brown #2a201a, umber #241c16, tan #4a3626, chestnut #3b2a1e, grey #2e2a28. (All measured
against the table above while this spec was written; the test is the authority, and a swatch that fails it is
adjusted in lightness or chroma by the art pass, never shipped failing.)

**Combinations that are forbidden** (wizard_detail.md 1.3: no Harry Potter house pairs): a red-family robe (hue
350-40 degrees, C* >= 12) with a gold-family trim (hue 60-95, C* >= 15); a green-family robe (hue 120-170, C* >= 10)
with a silver trim (C* < 6, L* > 55); a blue-family robe (hue 230-280, C* >= 10) with a bronze or copper trim (hue
40-70); a yellow-family robe (hue 75-100, C* >= 14) with a near-black trim (L* < 30). In the panel the forbidden trim
chips are simply not in the grid for that robe; if a robe change makes the current trim forbidden, the trim moves to
the nearest allowed swatch (no message). Randomise and the network cleaner apply the same table.

**The glyph view.** The foe reads a glyph at no less than 15 % of his screen height at 12 m (CLAUDE.md, the read
decisions). The panel's **Foe's view** (5.2) shows exactly that: the camera at the foe's eye 12 m away in the
Duelling Courtyard's light, and the wizard drawing an MVP glyph. The renders (8.9) put every robe swatch behind the
six MVP schools' glyphs for the critics.

**Clothes keep working, in the chosen colours.** Every colour is a palette slot, so tearing, burning, freezing and
soaking act on it as they do today (clothes.md 2.3: wet darkens the chosen colour, char and frost mix from it, the
torn edge is drawn in the trim's thread colour). The **inside of the cloth** follows the look: the clothes layer's
`cloth_inside` uniform (today the robe x WizardLook.INSIDE_K) becomes the **lining swatch** graded darker inward
(wizard_detail.md 4.4: x 0.85 at the lip to x 0.6 deep), so the inward faces seen through a hole, the sleeve mouths,
the hem lip and both sides of a falling ClothPiece carry the player's own lining. The linen under a tear stays linen;
a wound is still red inside torn cloth.

### 4.7 Presets, Randomise, defaults

- **Six presets**, the archetypes of DESIGN "אישיות", each a complete look that passes every rule: **Apprentice**
  (Lean, Straight, young narrow face, swept knot, slate, parchment trim, straight cone, hood, Elements),
  **Scholar** (Soft, Scholar's cut, middle broad face, receding, short boxed beard flecked grey, umber, old gold,
  wide-brim folded hat, mantle, book satchel, Mind), **Hermit** (Spare, Long, middle lean face, long loose hair, full
  beard, ash brown, ash trim, soft slumped hat, hood, scroll case, Meta), **Duellist** (Lean, Straight, young round
  face, close crop, brick, pewter trim, short cone wide brim, no layer, Forces), **Witch** (Fine, Long, young woman's
  face, long braid, heather, teal grey trim, tallest crooked hat bent, stole, amulet, Life and death), **Old master**
  (Spare, Long, old long face, bald with cropped sides, long braided beard white, moss, copper, tallest crooked,
  stole, scroll case, Life and death).
- **The default look** (first run, old saves, `--duel`, `--hub`): the Apprentice preset, the slate adjusted
  (#50535f). It already looks good: it is today's adept.
- **Randomise** (one button): a seeded random look (seed from the clock; the seed is not saved) that keeps the name,
  draws each choice from its catalogue, keeps the house-pair table, and picks colours in harmony: the robe first;
  trim from the robe's 4 best-contrasting allowed trims; lining and sash from swatches within 20 degrees of hue of the
  robe or neutral (C* < 8); hat felt "as the robe" 70 % of the time. Bots and the academy's stand-ins wear presets or
  Randomise looks seeded by their slot (deterministic), so the foe is never a clone of the player.
- **Undo**: the last 20 changes (Ctrl+Z, gamepad X). "Reset" returns to the look the panel opened with.

---

## 5. The maker panel (one implementation, two places)

`scripts/ordan/look/look_maker.gd` is the panel; the robing room owns the stage. The first-run maker and the robing
room are the same scene state: the player on the dais, the maker open. The only differences: the first run has no
Cancel (only Done) and carries the one line under Done (1.1); the robing room has Cancel and Apply.

### 5.1 Layout

- **The panel:** the parchment column in the left third, as the pause overlay (B8): 30 % of the screen width, at
  least 480 px and at most 640 px wide (1080 high), full height inside the 5 % safe margin; parchment #e8dcc0 at 0.92
  over a dark scrim only behind the column (the 3D preview is never dimmed).
- **Sections** across the top of the column, as icon tabs with their label under the focused one only: **Body**,
  **Face**, **Hair**, **Robe**, **Hat**, **Items**, **Wand**, **Name**. 8 tabs, 56 px icons.
- **Rows** inside a section: a row is a label (24 px) and either a **stepper** (shapes: "< 3 / 8 >", the preview
  shows the shape at once) or a **swatch grid** (colours: 44 px chips, 6 a row, the chosen one ringed in brass, a 2 px
  dark inner border on every chip so the darkest robes still read on parchment). No sliders (everything is a
  catalogue). No text descriptions under rows.
- **The bottom row:** Presets (a stepper over the six), Randomise, Undo; then **Apply** and **Cancel** (robing room)
  or **Done** (first run).
- **The right two thirds** are the 3D view: nothing drawn over it but one small hint strip at its bottom edge, in the
  device's glyphs only: rotate, zoom, Foe's view, flourish (no words).
- **Reading budget:** at most 9 rows a section; at most 40 interactive things visible at once. A section that needs
  more scrolls (Robe: 7 rows; the robe grid is 24 chips in 4 rows).

### 5.2 The live preview

- **His own wizard**, the real Wizard (the same Fighter, FineBody, FineHead, WizardHat, cloth layer) built from the
  look on the dais, not a separate mannequin: what he sees is exactly what the foe will see.
- **Turntable:** drag in the 3D view (mouse) or the right stick to turn him, 180 degrees a second at full stick;
  release keeps the angle; after 6 s idle he turns slowly by himself (8 degrees a second) until any input.
- **Framing** by section, eased over 0.5 s: full body (camera 3.2 m away, the hat's tip in frame) for Body, Robe,
  Items; head and shoulders (1.1 m) for Hat and Hair; the face (0.55 m, 35 mm-equivalent) for Face; the wand hand
  (0.9 m, 3/4 from the wand side) for Wand. The wheel / triggers zoom between 0.55 and 3.6 m freely.
- **The flourish** (F / Y, and once on entering the Wand section): the wizard draws a recorded 1.6 s stroke of the
  fire "M" glyph through WandConduct (the conducting arm moves as in a duel, the thread of light, the trace in the
  world, the sleeve swinging), and the stroke is cancelled at its end (the trace greys and fades as a cancel does): no
  spell is ever cast in the robing room. It shows the arm, the sleeve and the wand in motion.
- **Foe's view** (V / gamepad view button): the camera jumps to 12 m in front of him at the foe's eye height in the
  Duelling Courtyard's light (the courtyard's light rig loaded into the room's environment for that view), he draws
  the flourish, and the glyph reads at its duel size. Press again to come back. This is where the player sees his
  colours as an opponent will.
- **Light:** the robing room's own (3.2): the moon key through the north-east window, the warm candle fill, one warm
  shadowed lamp over the dais. The first-run maker uses the same room, so the first look is judged in the academy's
  light, never in a studio light.
- **Speed:** a colour change repaints in place (the palette slots of the drawn cells, the head's role colours, the
  hands' mesh colour, the wand's material): <= 16 ms, no rebuild. A shape change (frame, cut, face, hair, beard,
  hat, droop, layer, a mask option) builds the new wizard beside the old one (hidden), then swaps them with a 0.15 s
  cross-fade: <= 400 ms on the reference machine, the old one stays on screen until the new one is ready, inputs keep
  working meanwhile (the last request wins).

### 5.3 Input

| Action | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Section | Q / E, Tab / Shift+Tab, click a tab | LB / RB |
| Row | Up / Down, W / S | d-pad up / down, left stick |
| Value | Left / Right, A / D, click a chip or an arrow | d-pad left / right, left stick |
| Turn | drag in the view | right stick |
| Zoom | wheel | LT / RT |
| Flourish | F | Y |
| Foe's view | V | View / Back |
| Randomise | R | right stick click |
| Undo | Ctrl+Z | X |
| Apply / Done | Enter on the button, or Ctrl+Enter anywhere | Start |
| Cancel | Esc | B (on the top level; inside a grid B returns to the row) |

Every control is reachable with the keyboard alone and with the gamepad alone (8.7). Focus is the brass underline on
rows and a brass ring on chips. Sounds (L1): a dry cloth flick on a colour change, a soft wooden tock on a shape
change, a quiet shear snip on Randomise, the confirm tock on Apply / Done, the back tock on Cancel.

### 5.4 Text

Everything the player reads here is in Loc with all 16 languages in the same change (test_loc): the 8 section names,
the row labels (Frame, Robe cut, Robe front, Layer, House, Face, Nose, Eyes, Eye colour, Brows, Hair, Hair colour,
Grey, Beard, Beard colour, Spectacles, Skin, Robe, Trim, Lining, Sash, Hat, Droop, Hat colour, Band colour,
Ornament, Boots, Fastening, Pouch, Satchel, Amulet, Rings, Wood, Tip, Name), the option names for shapes, the six
preset names, the buttons (Presets, Randomise, Undo, Reset, Apply, Cancel, Done), "Change your look", "The Robing
Room" and its card line, "You can change your look at any time in the Robing Room.", "Leave the duel? It counts as a
loss.", "Start", "Continue", "Settings", "Quit", "Where I left". **Swatches have no names on screen** (chips only;
fewer strings, no colour words that fail to translate). Every string is checked in German (the longest) at 1280 x 720
and 1920 x 1080 for clipping (8.7).

### 5.5 Calm and clutter

The panel exists only while the maker is open (no hidden Labels updating, B10). Outside the room the look leaves no
trace on screen: no "look" button in the HUD, no badge. In the hub's calm budget (B1.4: zero screen elements) the
robing room adds nothing until the player is at the mirror.

### 5.6 Apply, Cancel, Done

- **Apply** saves the look (7.1), sends it to the hub instance (7.3), and leaves the maker. The wizard is rebuilt in
  the new look only if the preview was not already him (it was: nothing to rebuild).
- **Cancel** restores the look the maker opened with, byte for byte (the same build key), and leaves. With unapplied
  changes, Cancel asks once: "Leave without applying?" (Yes / No).
- **Done** (first run) = Apply, then the arrival (1.1).
- Leaving by Esc with no changes is Cancel with no question.

---

## 6. Wizard and look code (where the changes go)

- `scripts/ordan/look/wizard_look_data.gd` (class `LookData`): the look dictionary: `default()`, `clean(v)` (7.2),
  `migrate(v)`, `random(seed)`, `preset(id)`, `build_key(look)`, `palette(look)`, `mask(look)`, `head_spec(look)`.
- `data/wizard_options.json`: the catalogue (frames, cuts, faces, noses, eyes, brows, hairs, beards, hats, droops,
  layers, houses, accessories, woods, tips, swatch sets, the pair table, presets, defaults), versioned `"v"`.
- `scripts/ordan/wizard_look.gd`: reads `w.look` (a LookData dictionary) instead of only `w.identity`; the identity
  path stays for old tests and maps an identity to its preset.
- `Wizard.spawn(... look := {})`: the look as an argument; empty = the default; the robe argument stays for bots
  and tests and overrides only the robe swatch.
- `FineBody.variant(bn, pal, mask := 0)`: the mask added to the key; the masked layout drops `opt` cells not chosen
  (and their `cl`, `sub` entries stay per voxel: `sub` is the naked body's, untouched).
- `FineHead`: the wizard faces read through the human-template path (`_cells_for` with the face's own `hairs`,
  `beards`, `brows`, `specs`); the hair grey rank as a per-cell number.
- `WizardHat`: the hat file from the look (shape, droop), colours from the look's roles.
- The clothes layer: `cloth_inside` from the lining swatch (4.6); ClothPiece's material from the variant palette.
- `scripts/ordan/title/title_screen.gd`, `boot_flow.gd`, `title_logo.gd`; `scripts/main.gd` routes (1.4).
- `scripts/ordan/maps/academy_hub.gd`: `_robing_room()`, the door bay, the brass line, the plaque, the mirror spot,
  the dais; arrival points (1.3). `academy_session.gd`: Quit to the title, the three-way arrival, the maker's open
  and close. `hud_hub.md` B2, B3, B8 tables gain the room's row and the new Quit (section 9).

---

## 7. Save and network

### 7.1 In the save

One key, `look`, in Save's data (user://save.json), plus `hub_place`:

```json
"look": {
  "v": 1,
  "frame": "lean", "cut": "straight", "front": "closed", "layer": "hood", "house": "elements",
  "fasten": "laces", "tails": "short",
  "face": "young_narrow", "nose": "own", "eyes": "open", "iris": "green_grey", "brows": "thin",
  "hair": "swept_knot", "hair_c": "dark_brown", "grey": 0, "beard": "none", "beard_c": "", "beard_grey": 0,
  "specs": "none", "skin": "s3",
  "robe": "slate", "trim": "parchment", "lining": "ochre_grey", "sash": "night", "boots": "black_brown",
  "hat": "cone", "droop": 0, "felt": "", "band": "parchment", "ornament": "buckle",
  "pouch": true, "satchel": "none", "amulet": "none", "amulet_mat": "brass", "rings": 0,
  "wood": "oak", "tip": "plain",
  "name": "Aldric Venn"
},
"hub_place": "court"
```

- Ids, never RGB or indices: the catalogue can be reordered and grown without breaking a save. `""` means "derived"
  (beard colour as the hair, felt as the robe). Size: about 700 bytes.
- **Versioned:** `v` is the look format's version. `LookData.migrate` runs on load: a look of an older `v` is brought
  forward key by key; a look of a newer `v` (a save from a newer build opened in an older one) keeps the keys this
  build knows and defaults the rest, and is written back only if the player changes it.
- **Old saves without `look`:** the default look is used wherever one is needed, and the boot flow treats the save
  as a first run (1.1), so the player is offered the maker once with the default filled in. Nothing else in the old
  save is touched. Save's DEFAULTS (Wrecksmith's `"name": "Gladiator"` and the rest) are left as they are; the
  Ordan name is the look's `name`.
- Written with Save's atomic write (tmp + rename + .bak), on Apply / Done only, never while the panel is open.

### 7.2 Cleaning (`LookData.clean`)

The same function cleans a loaded save and a look from the wire, and never throws:

1. Not a Dictionary, or more than 2048 bytes as JSON before parsing -> the default look.
2. Keys not in the catalogue's key list are dropped. Missing keys take their default.
3. Each value is type-checked and range-checked: an id must be in its catalogue set (and, for face-bound sets like
   `nose`, `brows`, `hair`, `beard`, `specs`, present in the chosen face's file); integers are clamped (`grey`
   0..3, `droop` 0..2, `rings` 0..2); booleans accept only bools; anything else -> that key's default.
4. Rules after the values: the house-pair table (4.6) moves a forbidden trim to the nearest allowed one; a layer that
   the cut cannot carry (none today) falls back to none.
5. The name: Net.clean_name rules (4.5), 16 characters; empty after cleaning -> the default name.
6. Earned items the sender does not own (later, with seasons): validated on the host against his record; a guest's
   claim is not trusted, the default for that key is used.

Clamping is enough for safety: every id leads only to drawing (4.2), never to a number in a fight.

### 7.3 On the wire

- A new message **`NetMsg.LOOK := "look"`**: `{t: "look", w: slot, look: {...}}`, client -> host on joining a room or a
  hub instance and on every Apply; host -> all on a match start (both duellists' looks, cleaned by the host) and when
  someone joins a hub instance (everyone's). This is a **contract change** (scripts/contracts/net_msg.gd): per
  CLAUDE.md it is made by the lead, not inside the feature task; the feature branch uses it once the lead has added it
  with its sanitizer (`LookData.clean`).
- **The foe sees your look in an online duel:** at match start the host sends both looks; each computer builds the
  foe from that look during the bow (3 s). The foe's build files are read on "match found" (B2), not at the bow, so
  his wizard is ready before the fight: <= 150 ms of file reading off the frame-critical path (a worker thread), the
  build itself <= 400 ms behind the fade.
- The roster (`Net.room_list`) carries the look's name only; the rest goes in the look message (sent once, ~700
  bytes, reliable).

### 7.4 Determinism with the clothes layer

The clothes ops (clothes.md 3: an anchor cell index in the part's layout, replayed byte for byte) need both
computers to build the same layout for a wizard. With masks, the layout depends on the look, so: both computers build
the foe from the same cleaned look (the host's), the mask keeps cell order, and the same build key gives the same
cell indices. test_cloth_determinism is extended to looks (8.5).

---

## 8. Tests the build must pass, and the renders to deliver

Every new suite goes in tests/GATE.txt (the gate runs at most 8 suites per call: `sh tools/gate.sh <suites>`), and
tests/GATE.min rises by the new passing count. The existing gate stays green.

### 8.1 test_look_catalog (pure suite, tests/run_suites.gd)

- Every swatch in every set meets 4.6's table (CIEDE2000, L*, C*, the Ward), including derived colours (hat felts
  x 0.7, lining grading); every skin tone >= 0.33 from FRESH, MUSCLE, BLOOD; hair C* <= 40; no emissive material in any
  catalogue entry.
- The house-pair table: no allowed (robe, trim) pair falls in a forbidden family; every robe keeps >= 6 allowed trims.
- Every preset and the default pass `LookData.clean` unchanged (they are already clean).
- Every id resolves to data: each face's file has every nose, hair, beard, brow and spec set it is offered with;
  every hat x droop file exists; every build x option code exists in that build's `opt` arrays.
- The language pick: every name in Loc.LANGS has every glyph in its resolved face (`Font.has_char`), on the build's
  bundled fonts.

### 8.2 test_look_save (pure)

Round trip of the default, the six presets and 200 seeded random looks (bytes equal); a save without `look` -> the
default and a first-run flag; a `v` 2 look in a `v` 1 build keeps known keys; unknown keys dropped; wrong types for
every key -> its default; oversize input -> default; the name rules (control, bidi and zero-width characters
stripped, 16 cells, empty -> default).

### 8.3 test_look_net

- Fuzz: 10 000 seeded random Variants (dictionaries with random keys, types, nesting, huge strings, NaN, negative and
  huge numbers) through `LookData.clean`: no error, always a valid look.
- Two peers over local ENet (the test_net_safety pattern): the guest applies a look; the host's copy of the guest's
  wizard has the same build key and head spec as the guest's own; a match start builds both foes, each computer's
  build key for each wizard identical.

### 8.4 test_look_frames (the body stays what it was)

For each of the 12 builds: test_hit_match's measurement (air <= 7 %, sink <= 5 %, miss <= 1 % per part), the
tailored stance (thighs 17.5 +- 4 degrees), the stance's trunk lean within today's adept's +- 3 degrees, the build's
cell counts within wizard_detail.md 6.2's budget with every option on, and a spawn time within +10 % of today's
adept. The body suites (test_inner_flesh, test_organs, test_brain, test_arm_cracks, test_torn_off, test_bleed_out,
test_ordan_wizard_inside, test_ordan_spell_never_hollow) run on a rotation that covers every frame and every cut at
least once per gate run (4 frames x 1 + 3 cuts x 1, 7 builds), so a cut always opens onto cloth, linen, skin, fat,
flesh and bone.

### 8.5 test_look_clothes

On three looks chosen to differ in everything (Apprentice, Witch, Old master): test_cloth_layout, never_hollow,
loose_cutoff, fire, wet, ice, hat (on all 15 hat files), readability, determinism; plus: the inward faces through a
hole are the look's lining colour (graded), never the default robe's and never flesh red; a falling ClothPiece's
colour is the look's robe; a torn edge is the look's trim thread; the cloth ops recorded on one wizard replay byte for
byte on a second wizard of the same look built on another "computer" (a second build from the cleaned look).

### 8.6 test_robing_room and test_title_flow

- The hub builds the room; its pieces overlap no other piece (AABB check against the kit); the door is <= 19 m from
  the spawn along the brass line and the walk takes <= 6.5 s walking, <= 3.6 s at the stride (driven by `walk_path`);
  the prompt "Change your look" shows within 3 m of the mirror and only there; the calm frame budget in the room is
  0 elements away from the mirror; using the mirror puts the player on the dais and opens the maker; Apply changes
  the wizard's build key and the save; Cancel restores the exact build key and the save is untouched; the hub's
  repair (B5) restores a broken mirror.
- The boot flow, headless: first run (empty save) goes LANGUAGE -> TITLE -> MAKER -> COURT and writes the look; a
  second launch goes TITLE -> Continue -> the saved place (each of the 8 points); pause Quit in the hub -> title
  (hub reused, not rebuilt); pause Quit in a duel asks, forfeits, -> title; duel end -> the dais; each dev flag of
  1.4 opens what it says and `--first-run` never touches user://save.json.

### 8.7 test_maker_input and the text checks

- Driving the maker by keyboard events only, then by gamepad events only: every section, every row and every value
  reachable; Apply, Cancel, Undo, Randomise, Foe's view and the flourish each fired; no focus trap.
- test_loc: every new string in all 16 languages (it fails on any gap).
- No clipped text: the title, the language grid, the panel and its card lines in all 16 languages at 1280 x 720,
  1920 x 1080, 1280 x 800 (16:10) and 2560 x 1080 (21:9): every Label's text fits its rect (German checked first).

### 8.8 test_look_readability

For each preset at 12 m in the Duelling Courtyard's light (tests/ordan_look.gd MODE=far): the robe's mean colour
within CIEDE2000 5 of its swatch (wizard_detail.md 7); no emissive cell on the wizard; the drawn MVP glyph's trace
covers >= 15 % of the screen height at 12 m whatever the look (the look never changes the glyph's presentation).

### 8.9 Renders to deliver (1600 x 900, 30 fps, H.264 yuv420p)

1. **title.mp4** (60 s): launch on black, the logo reveal, the 42 s three-shot loop, focus moves over the three
   items, Settings opened and closed. Plus stills at 2560 x 1080 and 3440 x 1440 (ultrawide) and 1280 x 800 (Deck)
   showing the safe areas.
2. **first_run.mp4** (~90 s): the language pick (moving across the 16 names, picking Deutsch, then English), the
   title with Start, the walk into the robing room, the maker: three presets, Randomise x 3, a frame, a face, hair
   and beard, robe colours, the hat and droop, the face zoom, the flourish, the Foe's view, Done, the arrival through
   the arch with the apprentice's bow.
3. **robing_room.mp4** (~45 s): from the spawn along the brass line into the room, the plaque card, the mirror's
   prompt, a robe and hat change, Apply, walking out; then in again, changes, Cancel (the look returns exactly).
4. **presets sheet** (PNG): the six presets, front / 3/4 / back / face, in the robing room's light, and each at 12 m in
   the courtyard's light drawing a glyph.
5. **swatch x glyph sheet** (PNG): the 24 robes behind the six MVP schools' glyphs (fire, water, earth, air, ice,
   telekinesis) at the 12 m read size, plus the colour-blind modes (deuteranopia, protanopia, tritanopia) and
   greyscale of the same sheet.
6. **clothes_on_looks.mp4** (~30 s): two custom looks duelling: a slit, a burnt sleeve, a cut-off skirt, frozen cloth,
   soaked cloth, each showing the look's own lining inside and linen under, a wound framed in torn cloth.
7. **online_look.mp4** (~20 s): two local peers side by side, each seeing the other's custom look in the bow and the
   first exchange.

Renders go through the rule of the house: one Godot process at a time on the shared machine, wait for free memory,
encode to H.264 yuv420p and wait until ffprobe reads the final file.

### 8.10 Critics

An independent **UI critic** (never the builder) judges the title, the language pick and the panel against
hud_hub.md (no clutter, the focus language, 16 languages, safe areas, gamepad), and an independent **character art
critic** judges the presets and Randomise output against wizard_detail.md (never blocky, never a gladiator, no Harry
Potter, readable at 12 m). Their findings are fixed and re-judged until they pass; what cannot pass is reported to
Guy honestly.

---

## 9. What this changes in other docs

- **hud_hub.md B2:** a row for the robing room (place, plan, door at (12.5, 0.5), 12.5 m, 6.0 s walk / 3.3 s stride,
  what is there). **B3:** its signature light, emblem (a filled robe) and door sound. **B6:** its plaque lines.
  **B8:** Quit returns to the title (a duel asks first); "Arrive in" becomes three-way (where I left / court / great
  hall). **B11:** the title, the maker and the robing room are a step after the hub's greybox.
- **wizard_detail.md:** the identities become presets of a catalogue (4.10's house is the player's choice; rank stays
  on band count only); rings (4.3) become a choice, not a rank mark; the heads move to the head-template form (4.4
  here); the generator's paint-class table gains the boot fastening and option slots; the `opt` per-cell array sits
  beside `cl` and `acc`.
- **clothes.md:** `cloth_inside` is the look's lining swatch, graded (4.6 here); the cloth layout is per build key
  (frame, cut, mask, palette), not per identity.
- **DESIGN.md "האקדמיה כתפריט":** a short paragraph (added with this spec).
- **The adept's robe** `look.robe_a_hex` becomes #50535f (4.6).

## 10. Build order

Each step ends with its tests green, the gate green and its stills.

1. **Title and boot flow** (sections 1, 2): main.gd routing and the dev flags, the boot state machine, the title
   camera and its three shots over today's hub, the logo generator and its reveal, the three items, the language pick,
   the music key, Quit to the title. Tests 8.6 (flow), 8.7 (text). Render 1. *This step needs nothing from the look
   work and can land first.*
2. **The look data** (section 7, 4.6): data/wizard_options.json with today's three identities as presets, LookData,
   the save key and migration, the cleaner, the colour tests. Tests 8.1, 8.2, 8.3 (fuzz).
3. **The robing room** (section 3) and **the panel on today's options** (section 5): robe, trim, sash, boots, hat
   felt and band colours (palette only), the three identities' bodies and heads as Frame / Face, the flourish, the
   Foe's view. The first-run maker goes live here. Tests 8.6 (room), 8.7 (input). Renders 2, 3 (first versions).
4. **Heads in the template form** (4.4), together with the detail pass's step 1 (face and hair stamps): the 8 faces,
   their noses, hairs, beards, brows, specs; hair, skin and iris colours; grey. Tests 8.1 (resolution), 8.4 (head
   suites).
5. **Builds as frames x cuts with option masks** (4.3), together with the detail pass's steps 2, 3, 5 and 6 (robe
   value, bands and motifs, materials, layers and accessories): 12 builds, `opt`, FineBody.variant with masks. Tests
   8.4, 8.5. Render 6.
6. **Hats x droops** (4.5) with the detail pass's step 7. Test 8.5 (hats).
7. **Network** (7.3) once the lead adds `NetMsg.LOOK`. Test 8.3 (peers). Render 7.
8. **Critics** (8.10), the presets and swatch sheets (renders 4, 5), the fix loop, then the report to Guy with the
   music choice (2.6) asked plainly.

---

## 11. As built (v1, branch ui/title-and-maker)

What the first build does differently from the sections above, and why. Everything else is as written.

- **Catalogue v1** (data/wizard_options.json, tools/gen_wizard_options.py): the shapes the wizard generator has today:
  3 frames (Lean, Soft, Spare = the adept, scholar and master builds), 3 faces (Young, Broad, Elder) with their own
  hair, beard and brows, 3 hats (Tall cone, Folded tip, Crooked). Every colour row is as specified (robe 24, trim
  12, lining 8, sash 10, boots 6, skin 10, hair 12, iris 6, wood 6), checked by CIEDE2000 against the 27 schools and
  the Ward. Two swatches moved to pass their own rules: copper trim #9a6a40 (C* 34.3), skin s9 #5a3a2a (clear of the
  wound red). Waiting for the generator: the 12 frame x cut builds, the Fine frame, the other two women's faces of
  the eight, separate hair styles and beards, the cell-mask options (hood, mantle, accessories: the Items
  section), droop, grey ranks, spectacles, wand tips. The maker's sections are Body, Face, Hair, Robe, Hat, Wand, Name.
- **After the lead's review of the first sheet** (20 Dec): three women's faces drawn by tools/gen_wizard_head.py on
  the adept's skull (so every hat fits every face): `fair_long` (young, long straight hair parted in the middle, over
  the ears to the shoulders), `braided` (in her prime, rolls over the ears, one thick braid down the back) and
  `old_fine` (old, long thin grey hair, ragged ends). Their hair hangs below the head's box behind and beside the neck
  (never in front of the throat) and below the brim of any hat, so hair now shows under the hat; below the beard row it
  takes the hair's colour whatever the beard colour says (`hair_below`, WizardLook.head_tint). Each brings its own hat:
  `wide_brim` (0.58 m, wide, bent back), `low_crown` (0.42 m, squat) and `long_droop` (0.62 m, the tip falling), so
  the catalogue has 6 faces and 6 hats. The sixth preset is the **Witch** of 4.7 (the braided face, heather, teal grey,
  the wide brim; on the Lean frame until the Fine frame is generated); the Wanderer stand-in is gone, and the Hermit
  wears the long droop. Randomise names someone new each time (a generated name, a woman's first name for a woman's
  face, never past 16 letters) unless the player typed the name himself; a generated name also follows the face when
  it changes between a man's and a woman's. Its seed is mixed first (near seeds had given near looks). The title's
  menu stands above the end of the brass line to the hall (2.3), not across it; the lining at a sleeve's lip is darker (`look.lining_lip_k` 0.7), so a sleeve seen end-on reads
  as cloth, not a lit ring.
- **The preview** rebuilds the real wizard on every change (0.12 s after the last one), colours too; the in-place
  repaint and the cross-fade are later work. The swatch rows step with Left/Right (no in-grid 2D navigation yet). The
  flourish and the Foe's view are not built yet.
- **The robing room** sits at plan x 13..19, y -1.9..2.0 (the section 3.1 rectangle ran into the wand house's path and
  the lab tower), its door in the court's east wall at y 0.5. In the maker the wizard stands on the dais facing the
  room (the camera stands in the room's open length; the mirror shows his back); the camera keeps the frame's height
  whatever the walls allow (a short ray, the field of view following).
- **Title -> Start** fades to the dais (no camera flight yet); the mirror's [E] fades to it the same way.
- **Pause > Quit** reads "Quit to the title" (the title's own Quit exits the program), so neither is ambiguous in
  any language.
- **Music**: the theme is `title.theme` = art/audio/music/menu.ogg until Guy picks the Ordan theme (one tuning value).
  It carries on into the academy, fades out into a duel and back on return.
- **The wire**: `NetMsg.LOOK` is added to the contract (to be confirmed by the lead), with `LookNet.pack / unpack`
  (cleaned by `LookData.clean`) and `LookNet.send_mine` on Apply. The host (net.gd) takes a look only from a guest in
  the room, cleans it, keeps it with him (`peers[id].look`) and passes it on to the others with whose it is (`f`);
  the game takes it from `Net.message`. Building the foe from it during the bow waits for Ordan's online duel.
- **Fonts**: HubFonts shares one SystemFont per list and weight across every language's face (one per language
  each loading the CJK files grew past 2 GB with the maker's 16 languages). Bundling Noto CJK and Noto Thai Looped is
  still the shipping plan; this machine resolves every name through WenQuanYi Zen Hei and Loma.
- **The logo's mark** (2.2) is the ring with a small diamond at its heart on the rule; the stroke up through the ring's
  top is left out of the logo, because alone and lit over the hall it read as a power-button icon. The hub's banners
  keep the full mark.
- **Throwaway saves**: tests and probes each play on `user://test_save_<pid>.json` (and `--first-run` on
  `user://first_run_save_<pid>.json`), removed when the run ends. Every clone of the project shares `user://`, and one
  shared file was rewritten by a run elsewhere in the middle of the maker's save round-trip.

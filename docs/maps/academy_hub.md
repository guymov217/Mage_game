# The academy hub (as built)

What `scripts/ordan/maps/academy_hub.gd` builds, against docs/style/hud_hub.md part B. Run it with
`godot --path . -- --hub` (the session: hub, duel, back) or the probe `-- --probe academy_hub` (stills and videos).

## Built

| Place | Plan (m, spawn (0, 0), +y north) | What works |
| --- | --- | --- |
| Arrival arch, entrance court | x -12.5..12.5, y -2..19 | spawn on the rondel facing the hall; the ward's lattice shimmers in the arch on arrival; brass lines to every door; the Waystand off the axis; benches, lamp posts, braziers at the steps |
| Hall steps | y 19..25, 6 risers to 0.96 m | a ramp under the drawn steps |
| Great hall | x -14.5..14.5, y 25..58 | the open portal and the warm pool spilling down the steps (the main sign); Duel dais (queues on standing, 12 candle cups, the local match after `hub.local_match_s`, the bell, the grille lifts onto the lattice light, `[F] Enter the duel` or stay on the dais); Ranked dais sealed with wax; Training dais by its side arch; the duel board (slate, chalk sigils); the seeing pool; side doors; clerestory windows; tie beams; slate roof |
| Library | vestibule x -20.5..-12.5, y 2.5..14.5; the library mass behind | the spellbook lectern: `[E] Open the book` moves the camera over the pages; a placeholder spread (Loc, 16 languages); the library's own door closed ("Not open yet.") |
| Lab tower | 12-sided, centre (24, 8.5) | its passage from the court; the cool-white lamp at the top; door closed |
| Wand house | x 14..31, y -18..-5 | forge-lit windows, closed and dim (wands do not exist yet) |
| Five towers | Elements (-32, 46), Forces (-24, 70), Mind (0, 78), Life and Death (24, 70), Meta (32, 46) | each its own roof and banners; doors closed with their plaque card |
| Practice yard | x -39..-15, y -29..-5, gate (-15, -7) | casting is free here (the crosshair shows only here); straw dummies, targets, a marble column, a low wall, screens, barrels, crates, staves, a water trough; what breaks is repaired by the academy (below) |
| The ward | x -48..36, y -34..84 | four lattice planes that shimmer as a wizard nears them or a bolt strikes them |

## Rules kept

- Everything is a `Breakable` (`HubKit.piece`): every wall bay, pier, gable, roof slab, stair section, arch, prop. Floors are bedrock with their voxel tops (FloorLayer is the destruction system's, not built yet).
- **The academy repairs** (`HubRepair`, B5): a piece left alone `hub.repair_quiet_s` (6 s) trembles and sheds dust, its pieces fly back bottom-up along curved paths, what is missing is woven back as a lattice that fills, a brass glint runs over the seams. Not while a wizard stands in its footprint; at most `hub.repair_live_max` pieces fly at once.
- **Calm screen** (B1): nothing on screen in the calm hub. Prompts only near what you can use, plaque cards the first 3 times you stop and look (then on `[E] Read`), the queue seal top-right only while queued, the pause overlay on Esc / Start.
- **Wand sheathed** outside the practice yard: the buttons draw nothing, a faint shimmer at the tip.
- The hub stride is the Fighter's sprint pace (3.8 m/s) with no fatigue; Shift toggles walking (2.1 m/s).
- No readable text in the world: plaques carry emblems; words are only in the UI, through `Loc.t()` (i18n/catalog.json, 16 languages, tests/data/test_loc.gd).

## Stand-ins and conversions owed

- **Destruction system** (maps/everything-breaks): the hub uses plain Breakables (one per masonry piece) and its own `HubRepair`. When the structure system lands: convert walls/roofs to its masonry pieces with the support graph, the floors to FloorLayer, the ward to its AcademyWard, and keep HubRepair as the hub's rule on top.
- **Practice bolt** (`PracticeBolt`): a stand-in projectile for any recognized stroke in the yard until the spell runtime exists.
- **Offline matches** use the Student bot on the Duel and Training daises. Each match is best of three. The pause menu suspends play. A confirmed forfeit counts as a loss. Both a completed match and a forfeit return you to the same dais. Press F for a rematch or step off and back on to queue again. Ranked remains sealed.
- **Not built yet** (B2, B4, B7, B9): the apprentice and his guidance, the Council portraits, the tower walk colonnade, the seeing pool's live view, the duel board's live sigils, the lab's dummy ring and combination slate, lesson desks and recordings, other players, the return seal card, interiors as streamed sub-scenes.
- Fonts: Alegreya (bundled) with system CJK/Thai fallbacks; bundling Noto CJK/Thai is still owed (see HubFonts).

## Art

`tools/gen_hub_art.py` (own generator on tools/voxlib.py and the map kit): `python3 tools/gen_hub_art.py [names]` writes
`art/voxel/hub_*.glb` and their `_chunks.glb` pieces (about 85 MB in all; the practice yard's chunks are read when the hub
is built, every other model's at its first blow).

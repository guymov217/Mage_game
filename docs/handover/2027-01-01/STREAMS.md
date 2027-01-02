# Ordan: every open branch, exactly as it stands (1 January 2027, 18:30 UTC)

Companion to [the handover](../HANDOFF_CHATGPT_2027-01-01.md). One chapter per branch. A usage limit cut ten workers off at 17:07 UTC; what they had not committed was committed as "Work in progress" and is UNTESTED unless a line says otherwise. Collected by readers of the code, the logs and the workers' last steps; no test was run for it.

Paths such as `out/...`, "the scratchpad" and "the old machine" are on the cloud machine of the last session and are not in git. Every branch named here is now on GitHub under its own name (lines that say "not pushed" were written just before that). `wip/all-streams` is a safety copy: never merge it, never branch from it.

## Contents

- **harder-crash (a telekinetic throw smashes harder into things)**: `game/harder-crash-2026-12-31`
- **base-red (old failures of the handover base repaired)**: `game/base-red-2026-12-31`
- **freefall-leg (portal as a real hole, body alive in the air, Freefall breaks one leg)**: `game/freefall-leg-2026-12-31`
- **map-graveyard (stone angel and breakable tombs)**: `game/map-graveyard-2026-12-31`
- **heart-proof (tree boss beatable by its hints; wounds never hollow)**: `game/heart-proof-2026-12-30`
- **join2**: `integration/2026-12-30-cc`
- **join3, first half (seven branches joined, and the lead's list after them)**: `integration/2026-12-30-cc`
- **cactus (the old cactus of the greenhouse)**: `game/map-cactus-2027-01-01 (local branch; not pushed under its own name. Its head is an ancestor of origin/wip/all-streams, a safety copy that must never be merged)`
- **ice (the lake's hanging block of ice)**: `game/map-ice-2027-01-01 (local branch; not pushed under its own name. Both of its last commits are ancestors of origin/wip/all-streams, a safety copy that must never be merged)`
- **heave: lift and throw furniture with a Telekinesis Bolt (stage 1)**: `game/heave-2027-01-01 (also contained in origin/wip/all-streams)`
- **bots: bots that throw people, the last landing seen by the guest, furniture on the lake**: `game/bots-throw-2027-01-01 (also contained in origin/wip/all-streams)`
- **friends (School Lab spells in friends' rooms)**: `game/lab-to-friends-2026-12-31`
- **wave1a (spell review, first wave, team a: Even Step, Tumble, Springboard, Carousel, Momentum Mine, Repelling Palm, Wall Wrestler, Weathering)**: `game/spell-wave1a-2026-12-31`
- **wave1b (spell review, first wave, team b: Rainbow, amber statue, black sun, smoke lid, Fool's Gold, lens parade, stale light, sundial)**: `game/spell-wave1b-2026-12-31`
- **wave1c (spell review, first wave, team c: Time Crown, Frozen Dead, rolling saw, Pure Edge, Even Current, Material Swap, Fish, Effigy)**: `game/spell-wave1c-2026-12-31`
- **book (spellbook in the off hand in every battle)**: `game/spellbook-2027-01-01`
- **look (richer look for the spellbook and the four favourite ribbons, then building the choosing)**: `game/favourites-sketch-2027-01-01`

## harder-crash (a telekinetic throw smashes harder into things)

Branch `game/harder-crash-2026-12-31`. Head: 1d12011a. **MERGED into integration/2026-12-30-cc as cac8c6c9 (evening of 1 January); see join2. Do not merge it again.**

**Goal.** Guy: throw them even harder into things. In social rooms an aimed Telekinesis throw breaks what the man hits and wounds him where he hit it, but never takes his legs or spine, and he stands within 3.4 s of the grip.

### Done and measured

- Finished and committed. 8 commits are not in 3d04bc38. An older state of this branch (e9da5b2c) is already in the integration branch through the bell branch (game/fun2-2026-12-30).
- Every blow of a social throw spares the spinal cord: the gripping Bolt, the crash, the floor, falling stone, a man he is thrown against. Helper: Fighter.cord_mark / cord_back / _read_cord in scripts/fighter/fighter.gd, wrapped by PartySmash.mark / spare, which also covers the pelvis.
- The gripping Bolt severs nothing in social rooms (tuning key grip_spares).
- Fresh broken stone is dark and rough, no longer white (Breakable.lit_layers, DustFx.grit).
- PartySmash._arms_free reads its list once per arm and drops freed bodies.
- Commit 488a015b is titled 'Work in progress ... not tested', but its game code was tested afterwards and did not change. 1d12011a only repairs the probe.
- Measured on the final code, 12 series on all seven social maps: 63 throws flew, in 58 he lived and was upright within 3.13 s, in 5 he died; one more died in the grip. 0 severed, 0 weakened cords.
- The lead saw the film harder.mp4 and sent it to Guy. The film is not in the repository.

### Seen passing

- Reported on the final code: test_party_smash 8, test_crash_wounds 13, test_party_throw 5, test_party_furniture 15, test_party_rooms 12, test_ordan_spell_hits 5, test_ordan_sever_any 9, test_ordan_knockback 19
- Reported on the final code: test_party_slam_wire 3, test_duel_world 7, test_blast_landing 1, test_party_wreck 3, test_court_breaks 5, test_lib_breaks 4, test_breakable 8, test_cloth_determinism 2, test_anvil_hollow 5, test_living_bosses 17, test_organs 24

### Failing, or never run

- FAIL: 2 of 528 pure tests: test_solid_matter_data.test_alchemy_maps_every_forge_material and test_vfx_toolkit.test_spell_cue_calls_have_bundled_sounds. Known old failures; base-red holds changes for both
- Not run: the full gate; a comparison of ranked, exam and campaign play; frame times on a machine that draws

### Next steps, in order

- Merge it first (see entry join2).
- After the merge repeat three throws in a row on one man, 16 series (tests/harder_edges.gd, mode series). On 3d04bc38 alone such a man can bleed to death or lose his legs.

### Traps

- Do not give out 3d04bc38 without this branch: the check of the first join found deaths and cut cords from throws alone.
- One step of 62.0 ms (courtyard, seed 215, second throw) is not explained.
- Repeated throws may kill: six men died on the 5th to 7th attempt (accepted by the lead). In one shorter run a man died after three.
- 12 of 76 attempts got no grip. Only one case was traced: the Bolt stopped on things behind him.
- game/heave-2027-01-01 and game/bots-throw-2027-01-01 already contain this branch.

### Temporary files

- None in the repository. Untracked docs/handover/ordered_pairs.* in the worktree is import litter: do not commit it.

**Key files.** `scripts/duel/party_smash.gd`, `scripts/spells/crash_wounds.gd`, `scripts/spells/knockback.gd`, `scripts/spells/spell_hits.gd`, `scripts/fighter/fighter.gd`, `scripts/ordan/maps/party_furnish.gd`, `docs/tech/knockback.md`, `tests/harder_edges.gd`, `tests/test_party_smash.gd`, `tests/test_crash_wounds.gd`

## base-red (old failures of the handover base repaired)

Branch `game/base-red-2026-12-31`. Head: 374a6d60. **MERGED into integration/2026-12-30-cc as 5068d51d (evening of 1 January); see join2. Do not merge it again.**

**Goal.** Repair the tests that were already red in the 30 December handover, in the game code where the game was wrong.

### Done and measured

- Finished and committed. 43 commits are not in 3d04bc38.
- Court bells and lanterns stand at the foot of the walls, out of the duel lanes (tuning court.bells_at, court.lantern_at).
- Alchemy knows rust and pyrite. The sound cue flat_slap exists. Ice and Blades (scripts/duel/pairs/glass_cut.gd) parses again. Bot suites compile again.
- The Springboard throws three metres up and lets a friend down on his feet (b80b3f70, later 2024cce5 and b4261f88).
- Steered Prop: the woken thing looks for the floor below itself. Woken furniture slides along what it meets.
- Slanted cuts on pit beasts: 45 of 150 never severed before, 6 of 150 after (all crocodile legs). Hand or foot cut across the palm or heel: 34 of 112 never severed before, 1 after.

### Seen passing

- Reported green on the final game code: test_pairs_steered_prop 11, test_pairs_junk_heap 11, test_pairs_wicker 12, test_pairs_red_springs 13, test_pairs_iron_march 13, test_pairs_light_puppet 12, test_pairs_live_conductor 12, test_pairs_cinder_chair 11, test_destructible 7, test_ordan_sever_any 12, test_compile 2, test_pairs_freight_gate 11
- Green after the cut repair, before the furniture sliding: test_ordan_bisect 4, test_blade_same_cut 1, test_organs 24, test_limb_floor 4, test_flaps 1, test_weak_cuts 5, test_blade_cuts 7, test_duel_injuries 3, test_cloth_flaps 3, test_pairs_dead_cut 12, test_blade_forms 6

### Failing, or never run

- FAIL: test_pairs_unwatched, 12 passed and 2 failed, both in test_actual_moving_target. It was red before the last repairs too
- Not run as a whole: test_pair_beasts (well over 15 minutes; it has never been seen to finish in one process). Parts of it were green
- Not run: the full gate; the suites of hinge_guard, tumbling_chair, arc_walker and falling_bench, which share the changed walking step

### Next steps, in order

- Merge it second (see join2).
- Decide whether the Unwatched chair or its test is wrong (test_actual_moving_target).
- Raise tests/GATE.min after the next full gate. This branch added tests but left the number at 12582.

### Traps

- It was cut from an older base (db8e8866) and is 129 commits behind the integration branch. Conflicts are few, but files merged by themselves were never run together.
- Its Springboard work and game/spell-wave1a-2026-12-31 both rewrote scripts/duel/pairs/springboard.gd.
- Slants over 40 degrees on pit beasts were not measured.

### Temporary files

- None in the repository. Untracked docs/handover/ordered_pairs.* is import litter.

**Key files.** `scripts/fighter/fighter.gd`, `scripts/ordan/courtyard.gd`, `scripts/duel/pairs/springboard.gd`, `scripts/duel/pairs/glass_cut.gd`, `scripts/duel/pairs/clutter_hand.gd`, `scripts/duel/pairs/clutter_walker.gd`, `data/vfx.json`, `tests/pair_wave_kit.gd`, `tests/test_pair_beasts.gd`, `tests/test_court_props_lane.gd`, `tests/test_blade_same_cut.gd`

## freefall-leg (portal as a real hole, body alive in the air, Freefall breaks one leg)

Branch `game/freefall-leg-2026-12-31`. Head: cbd8e831. **MERGED into integration/2026-12-30-cc as c84e8919 (evening of 1 January); see join2. Do not merge it again.**

**Goal.** Guy: the portal must look more impressive and it must hurt; yes, let it break a leg. A whole Freefall breaks exactly one leg and he limps afterwards.

### Done and measured

- Finished; the lead accepted it. 65 commits are not in 3d04bc38. It contains game/portal-2026-12-31 (e72acaa9) and game/air-body-2026-12-31 (8675722b) whole, so those two need no merge of their own.
- Portal with torn mouths, shaft and crater (scripts/duel/passage*.gd). One shared piece for thrown or lifted bodies (scripts/fighter/air_body.gd). Broken leg and limp (scripts/fighter/broken_leg.gd).
- Measured by the builder and an independent check: about 40 whole falls each. Exactly one shin broke every time, nothing came off, everybody got up.
- His own camera: the band across the far mouth is gone in the repeated pictures (seeds 613 on High and 704 on Low).
- Getting up after an ordinary push: of 114 pushes, 2 took more than 4 s (4.68 and 5.82 s), none sank again. Before: 5 of 68 over 4 s.
- Limp on whole courtyard floor: ahead 0.53 to 0.69 m/s, sideways 0.41 to 0.73, backwards 0.39 to 0.58. The lead accepted this pace (injury.limp pace 1.0 / 1.7 / 2.0).

### Seen passing

- Seen in the logs on the final code (1 January 16:35): test_air_body 12, test_freefall 19, test_ordan_knockback 19, test_landing 14, test_rise_pinned 3, test_fractures 18, test_pairs_limp_fall 12
- Reported on 0dd7fc86, before three numbers of the rise changed: test_passage 6, test_pairs_shell_game 8, test_native 21
- Reported on f704cf1a, earlier: test_duel_pose 5, test_fine_body 14, test_cloth_never_hollow 2, test_cloth_wound_framed 2, test_cloth_loose_cutoff 2, test_cloth_flaps 3, test_cloth_hat 2, test_cloth_light_hits 2

### Failing, or never run

- FAIL (not run again at the end): test_duel_injuries (medium cut on the casting arm); test_compile (glass_cut.gd line 79, mended on base-red); test_cloth_budget (about 3.6 ms against a budget of 0.3 ms); test_cloth_no_damage_change (28 against 18 voxels); 2 pure tests (rust and pyrite, flat_slap; both mended on base-red)
- The first, third and fourth of these were also seen failing in other streams' logs
- Not run: the full gate

### Next steps, in order

- Merge it third (see join2).
- After heart-proof is joined: look at the broken, bent leg before a magenta wall from 8 sides. The heart change leaves a limb drawn bent at a break without the new flesh behind its wounds. If it looks hollow, give bent limbs that flesh too.

### Traps

- A man wedged under something in the courtyard still takes 3 to 5.8 s to rise, in about 2 of 114 pushes. It is on the list of old faults.
- Raised broken slabs may still slow the limp; the falls in seven arenas were not repeated after the repair.
- Rising after a beam fall rests on one test only.
- The film freefall_leg.mp4 still shows black stripes at about 2.25 s. It was shot before the repair; the lead wants no new film.
- A Ward counts only if it is up before the floor opens (lead's decision).
- The black underside of raised paving slabs is an old fault and was left alone.

### Temporary files

- None in the repository. Untracked docs/handover/ordered_pairs.* is import litter.

**Key files.** `scripts/duel/passage.gd`, `scripts/duel/passage_art.gd`, `scripts/duel/passage_twin.gd`, `shaders/passage_hole.gdshader`, `shaders/passage_rim.gdshader`, `scripts/duel/pairs/freefall.gd`, `scripts/fighter/air_body.gd`, `scripts/fighter/broken_leg.gd`, `scripts/fighter/fighter.gd`, `scripts/fighter/fine_body.gd`, `data/tuning.json`, `tests/test_freefall.gd`, `tests/test_air_body.gd`, `tests/test_passage.gd`

## map-graveyard (stone angel and breakable tombs)

Branch `game/map-graveyard-2026-12-31`. Head: c1e9ea7a. **MERGED into integration/2026-12-30-cc as cbc12094 (evening of 1 January); see join2. Do not merge it again.**

**Goal.** The graveyard's special thing: a stone angel falls when a man is thrown into its tomb. Other tombs break open and hold a skeleton, a dead wizard, or nothing. Social rooms only.

### Done and measured

- Finished; the lead accepted it. 14 commits are not in 3d04bc38.
- No dashed line on the floor under the angel (Guy's word). marks = false in tomb_angel.gd; its own darker shadow tells the place.
- The thrown man lies behind the stone head, his hand on the face. Measured over 26 throws and 6 dashes: trunk and upper arms never in the stone, his head at most in the third 2.5 cm layer for 0.07 s.
- What a tomb holds comes from the round's seed, the same for host and guest. A guest who comes late finds the same as the host.
- Men struck by the falling angel: 36 measured, up after 2.27 to 2.91 s.

### Seen passing

- Reported by the worker on the final code, one run: test_thing_grave 13, test_map_things 11, test_open_arena 5, test_fun_gate 4, test_duel_pose 5, no script errors. No log of this run was found; the last log found (14:39) has test_thing_grave at 12 passed, 1 failed, and is older than 9cf3fbb4

### Failing, or never run

- Not run on the final code: pure suites, full gate, any other scene suite. The pure suites on a5d4520f had 2 failures (rust and pyrite, flat_slap), which base-red mends

### Next steps, in order

- Merge it fourth (see join2).
- At the join: one finger cell of the bony left arm floats. Part 'forel' in art/voxel/grave_things.json has 88 + 1 cells. Join it in tools/gen_grave_art.py (the arms are made with the name 'fore' + side) and build the JSON again.
- Run test_thing_grave once after the merge to confirm the 13.

### Traps

- The match-end clock of special things stopped on this branch. The mend is already in the integration branch's scripts/ordan/maps/map_things.gd: keep that side.
- This branch left older versions of map_things.gd and relic_view.gd; the integration branch has the newer ones.
- Not measured: a man who dies in the hole; the step time of the new check.
- Small white pieces float in the air inside a tomb. The cause is not known.
- A thigh or shin may graze the stone head by up to 5 cm when he jumps free.

### Temporary files

- None in the repository. Untracked docs/handover/ordered_pairs.* is import litter.

**Key files.** `scripts/ordan/maps/things/tomb_angel.gd`, `scripts/ordan/maps/things/grave.gd`, `scripts/ordan/maps/things/grave_goods.gd`, `scripts/ordan/maps/things/grave_art.gd`, `scripts/ordan/maps/things/grave_stone.gdshader`, `scripts/ordan/maps/arena_relics.gd`, `art/voxel/grave_things.json`, `tools/gen_grave_art.py`, `tests/test_thing_grave.gd`, `tests/film_graves.gd`, `docs/tech/map_things.md`

## heart-proof (tree boss beatable by its hints; wounds never hollow)

Branch `game/heart-proof-2026-12-30`. Head: 5126daea. **MERGED into integration/2026-12-30-cc as 8307ab7c (evening of 1 January); see join2. Do not merge it again.**

**Goal.** The tree boss 'Heart of the Pot' can be won by following its hints, and its words can be read in time. No wound in any wizard may look hollow.

### Done and measured

- Finished and committed. 28 commits are not in 3d04bc38.
- Twelve fights by the hints with a scripted player, seeds 1 to 12: 11 won, mean win 62.2 s. Run before the last small mends.
- Each line of the boss's strip stays at least 0.8 s.
- The living flesh behind a wound is drawn, and the robe's inside beside it is wet with blood. This is shared body and cloth code: every wizard's wounds look different now, in duels too.
- The first wound of a trunk took 53 ms at first; the cheaper look-up took 5 ms on the same busy machine.
- 'Leave the gold lane' is replaced by 'Leave the glowing lane' in all 16 languages.

### Seen passing

- Reported on the final code: test_heart_fair 11, test_ordan_wizard_inside 3, test_wounded 3
- Reported after the last change to body, strip and boss data: test_fine_body 14, test_cloth_never_hollow 2, test_cloth_wound_framed 3, test_hints 6, and the cloth suites layout, pieces, loose_cutoff, hat, wet, light_hits
- Reported earlier on this branch: test_campaign_quiet 10, test_inner_flesh 6, test_cloth_determinism 2, test_ordan_spell_never_hollow 1, test_ordan_sever_any 9, test_cloth_flaps 3, test_pairs_false_wounds 11, test_pairs_wound_draw 11, test_greenheart 7

### Failing, or never run

- FAIL, older than this work: test_cloth_budget (3613 us, budget 300); test_pairs_cloth_wake (7 passed, 4 failed)
- FAIL: test_cloth_no_damage_change (28 against 18 voxels). Another stream saw the same numbers on older code
- test_compile failed earlier on glass_cut.gd line 79 (mended on base-red); not run again
- Not run: the full gate; the twelve fights after the last small mends; the fights of the less heedful player (last result 7 of 12) and of the one who never steps off (0 of 6)

### Next steps, in order

- Merge it fifth (see join2).
- After the merge run test_heart_fair, test_fine_body, test_cloth_never_hollow, test_cloth_wound_framed.
- Then check the broken leg for hollowness (see freefall-leg).
- Later: make the other bosses beatable by their hints alone (Devouring Cloud, Moth Mother, Ink Whale, Forgotten Lecturer). Not started.

### Traps

- ClothSurface flag 128 was LEATHER (never read) and is now SOAKED. Any code that uses 128 must be joined by hand.
- _ring() in scripts/body/cloth_layer.gd must end with 'return surf.open_wound(keep)', whatever version of the search above it is kept.
- No real person has played this version.
- The cost of a blow was measured only on a busy machine.

### Temporary files

- None in the repository. Untracked docs/handover/ordered_pairs.* is import litter.

**Key files.** `scripts/fighter/fine_body.gd`, `scripts/fighter/hit_chips.gd`, `scripts/body/cloth_surface.gd`, `scripts/body/cloth_layer.gd`, `shaders/voxel_body.gdshader`, `scripts/creatures/trial_view.gd`, `data/creatures/living_bosses.json`, `data/tuning.json`, `tests/test_heart_fair.gd`, `tests/heart_person.gd`, `tests/drawn_eye.gd`, `docs/bestiary/living_bosses.md`, `docs/tech/clothes.md`, `docs/tech/heart_input_he.md`

## join2

Branch `integration/2026-12-30-cc`. Head of the game code: 89ce8304 (a0c30f27 changes one test, later commits only documents). Not pushed by the worker.

**Goal.** Second part of the join: the five finished branches brought into integration/2026-12-30-cc and proven together, then the unfinished branches one by one as they are completed. Only after a full gate may main move.

### Done and measured

- Merged, each as its own commit: harder-crash cac8c6c9, base-red 5068d51d, freefall-leg c84e8919, map-graveyard cbc12094, heart-proof 8307ab7c, and the three late commits of fun4-boot-hat 85e3af48 (the palm flat on the bald crown). DuelArenas.VERSION is 17, tests/GATE.min 12725.
- Mended after the merges, because the join broke it:
- 64f3aeee: the merge left PartySmash with two `mark` and two `spare`; the crash branch's pair stays (it covers the pelvis).
- 340330e5: ClothLayer._ring opens the wound once; `ring_cells` only names the cells. The recipe that stood here ('the last line is return surf.open_wound(keep)') was wrong: `ring_cells` must return the list.
- 4dedd808: the engine's list of collision exceptions keeps a pair it is given twice twice, and takes one out at a time. Several pieces now put limbs aside (PartyRise, PartySmash, AirBody, Fighter), so after a wreck 32 pairs stayed behind and his legs went on passing each other. `_legs_apart` and `_limbs_pass` now give each pair once and take back what they gave.
- 4ccc26e7: a broken, bent limb keeps the flesh behind its wound (it was hidden while the limb was bent). Seen in pictures from eight sides before a magenta wall, with and without it: without it the wall shows through the shin, with it the leg is full. In four of the eight views his robe covers the break.
- f2158417: the loose finger cell of the bony left arm (map-graveyard) is joined; only the part 'forel' of grave_things.json changed.
- One full offline match on each of the seven social maps (fun_census, 2 seats, tier 3, 3 rounds, seed 11), on the code of 4ccc26e7: all seven ended, 21 rounds, no script error, no 'Lambda capture' line.
- The harder throw into the special things, 12 tries each (tests/thing_throws.gd), on the code of 4ccc26e7: boiler 12 of 12 set off, stone angel 10 of 12, tombs 10 of 12 (the other four got no grip). 0 died, 0 parts lost, 0 spines weakened. From the set-off until he stands 1.84 to 3.05 s.
- 89ce8304 (tested afterwards, so its title 'not tested' no longer holds): a telekinetic throw takes no leg that is bad already, also not by coming down from it (`Knockback.thrown_hard`, used in Fighter._land_hard). Before it one series of 16 (library, seed 211) ended with a leg of 0.03 and a man who never stood again; the same series after it: both legs 0.5, he stands. Found here, not known to be caused by the join.
- Tests brought up to the joined game in the same commit: thing_grave throws a whole man at each tomb (one man through all four bled to death at the fourth with the harder crash) and asks 7 instead of 8 of 9 hands within 0.1 m (32 throws measured: 28 within 0.1 m, farthest 0.15 m); thing_boiler_land knocks him down again at 80 % instead of 95 % of the rise (he stands at 85 % now); grip_part measures the plain throw's lying with party.smash off (the harder throw has its own time, checked in party_smash).
- Three throws in a row, 16 series (tests harder_edges, serA and serB): 46 throws, 2 without a grip. Nobody left without legs (least leg 0.42), 0 parts lost, 0 spines torn, 0 'Lambda capture' lines, 0 script errors. (Older code; see 2 January below.) Standing 2.76 to 3.16 s after the grip, one 3.72 s (graveyard seed 204, second throw, into a tomb: see the limit below).
- He who is thrown against his thrower: alchemy_lab, 2 seats, seed 7: 2.92 s and 2.71 s. In 24 such throws (alchemy_lab and courtyard) 5 had somebody over 3.4 s, the longest 5.83 s (code of 4ccc26e7). harder-crash alone, same script: 4 of 24, one of them 6.4 s, in two the thrower was not up when the script stopped. So it is old, not mended.

### Half done, or found and not mended

- **The 3.4 s with a special thing.** docs/tech/map_things.md and `MapThings._in_time` count from the first TOUCH of the thing; CLAUDE.md and the lead's note of 1 January 18:35 say from the GRIP. About 1.1 s lie between them, so from the grip it is 2.8 to 4.18 s, mostly 3.8 to 4.1 s. Older than this join and not changed: counting from the grip would shorten what the boiler, the angel and the tombs do with him, and ice and cactus are built on the same board. The place to change is `MapThings._lose` (its `t0`).
- Two men who lie in each other after a throw against the thrower can need more than 3.4 s (numbers above).
- MENDED on 2 January (798073a7), it was worse than written here: of 35 series of five throws (seven maps, seeds 301 to 347, tests/harder_edges.gd mode series) 13 men died, at throw 3 (1), 4 (5) and 5 (7), nine of bleeding. Each gripping Bolt dug on in the hole of the last one until his bowels ran out. Now the Bolt that grips takes cloth and skin only, and each throw has one bill (docs/tech/knockback.md, 'One throw has one bill'). The same 35 series after it: nobody died in 173 throws, the least blood left after the fifth was 74 of 100, the least trunk 31 and head 28 of 100, the worst leg 0.53, all could stand. Longer than 3.4 s from the grip: 4 throws (longest 4.75 s), before it 6 and one man who did not stand again.
- Open from it: a man thrown into a market bell left the print of his face in 10 of 16 throws before and in 5 of 16 after it. Too few throws to tell it from chance, and the cause is not known: giving the Bolt its old push on his trunk back (`Fighter.apply_hit`) left it at 5 of 16, so that was not kept.
- The same commit: in a landing on his feet the good leg no longer takes the spent leg's half as well (`Fighter._land_hard`).
- `scripts/spells/spell_hits.gd` is touched in three places of `apply` only, for who joins heave: the line `PartySmash.light(f, part, h)` under `if gripping:`; `falls` and `kept` round `f.apply_hit`; and the `spare` after `HitChips.after`. A thrown piece of furniture that is to be on the throw's bill must go through `PartySmash.mark(f, part, h)` and `spare`.
- New lasting check beside the gate: `tests/test_party_evening.gd` (about two minutes): on each of the seven maps four rounds in one process with throws, the map's own thing, falls through the floor and rounds that end in the flight, in the grip and in the hole.
- After a hard throw into the boiler about one man in six (4 of 23) had a forearm folded back: measured before this join, not measured again.

### Seen passing

- On 89ce8304: compile, crash_wounds, party_smash, party_rise, party_throw, party_furniture, party_spring (3 tests of it were red before the join), party_crab, party_dance, party_group, party_pose, party_return, party_roster, party_rules, party_slide, landing, landing_beat, air_body, ordan_knockback, freefall, grip_part, thing_grave, thing_boiler, thing_boiler_land, map_party, bell_market, pair_bot, duel_full_replay, ordered_ground, order_guide, mixed_floor_live, pairs_scavenger, pairs_shiver, pairs_usurp, pairs_mirror_spring, pairs_sniper_shatter, hat_wick, pairs_furniture_door, pairs_last_crash, pairs_through_the_hat, and the pure suites: 536 tests, 0 failed (the two red ones of fb5d497a are cured).
- On the commits just before it (4dedd808 to 4ccc26e7; what changed since is `Knockback.thrown_hard` and three tests): duel_bot, team_bots, duel_match (its red test of part one is green), duel_world, duel_pose, duel_injuries, fun_gate, party_rooms, party_wreck, party_slam_wire, rise_pinned, body_bell, map_things, passage, fine_body, all cloth_* suites, heart_fair, living_bosses, greenheart, hints, campaign_quiet, organs, inner_flesh, wounded, fractures, native, open_arena, college_arenas, arena_ui, ordan_column_topple, ordan_sever_any, ordan_bisect, ordan_wizard_inside, ordan_spell_never_hollow, limb_floor, flaps, weak_cuts, blade_cuts, blade_forms, blade_same_cut, destructible, breakable, court_breaks, lib_breaks, court_props_lane, blast_landing, anvil_hollow, smash, hat_fall, glass_cut, spring_pair, spring_paid, school_bolt, school_contact, school_floor, school_picker, wind_machine, tether_air, paper_birds, hanging_signs, no_self_playback, and the pairs limp_fall, shell_game, steered_prop, junk_heap, wicker, red_springs, iron_march, light_puppet, live_conductor, cinder_chair, freight_gate, dead_cut, springboard, false_wounds, wound_draw.
- On a0c30f27: ordan_no_wrecksmith (red since the social furniture came in, on 046b4069 too: its list of Ordan's own kits did not know `party_` and `grave_`; both are made by tools/gen_furniture_art.py and tools/gen_grave_art.py).
- On 64f3aeee: hat_gesture, ordan_spell_hits.

### Failing, or never run

- FAIL, and red before the join too (equally on 046b4069): test_party_shaving (2 tests: fresh_wood_catches_the_caster_once_and_a_guest_only_draws_the_warning, only_the_first_wizard_on_the_strip_rides_it), test_lifeline.test_a_hauled_foe_stops_at_a_flower_bed ("he is dragged at the bed"; the test then waits on a freed cast and prints 194 'Lambda capture' lines of its own).
- test_passage passes but prints one 'Lambda capture at index 1' line, from the test's own wait (tests/pair_kit.gd until); it did so on freefall-leg alone.
- Nothing is known to be red because of the join.
- Not finished: test_pair_beasts ran into my limit of 900 s with no failure up to there (alchemy_toad). Run apart, its three shorter tests (a placed pair under a great beast, the room's own spells, the room's own furniture walks to the creature: the one base-red mended) are green. test_small only in part, test_large, test_pot_heart and test_moth_mother were not seen to their end: give them more time.
- Not run: the full gate; suites that no merged branch touches; the three-in-a-row throws of a boiler, angel or tomb; a network match by hand.

### Next steps, in order

- 1. Push this branch (if the lead has not done it) and run the full gate on it (tools/gate.sh), then raise tests/GATE.min to what it counts. Main moves only after that.
- 2. Decide the 3.4 s question for special things (above).
- 3. As each is finished, the unfinished branches. Suggested order: map-cactus, map-ice, heave, bots-throw, lab-to-friends, spell-wave1a, 1b, 1c, spellbook, favourites-sketch. What is written below was found by trial against 3d04bc38; the five branches of this join are in now, so read 'in the chain' as what you will meet.
- map-cactus (f7a51163): alone data/tuning.json, tests/GATE.min; in the chain also docs/tech/map_things.md, tests/GATE.txt. Keep our party.boiler (it has "swing"), add party.cactus, keep all doc sections.
- map-ice (76b7216c): alone data/tuning.json, tests/GATE.min; in the chain also art/CREDITS.md, docs/tech/map_things.md, tests/GATE.txt. Keep our party.boiler, add party.ice_block, keep both texts.
- heave (3b5fd29f): alone data/tuning.json, docs/plans/telekinesis_objects.md, scripts/duel/party_smash.gd, scripts/spells/crash_wounds.gd, scripts/spells/knockback.gd, scripts/spells/spell_hits.gd, tests/GATE.min, tests/test_party_rooms.gd; once harder-crash is in, only data/tuning.json, docs/plans/telekinesis_objects.md, tests/GATE.min. In party.fun add "heave": true to our line, add party.heave; in the plan keep its new 'Stage 1 as built' section.
- bots-throw (4986d6c9): alone data/tuning.json, scripts/duel/bot/duel_bot.gd, scripts/duel/duel_match.gd, scripts/duel/landing_beat.gd, scripts/duel/party_smash.gd, scripts/spells/crash_wounds.gd, scripts/spells/knockback.gd, scripts/spells/spell_hits.gd, tests/GATE.min; in the chain data/tuning.json, duel_bot.gd, duel_match.gd, landing_beat.gd, scripts/ordan/maps/party_furnish.gd, tests/GATE.min. Keep our party.hat_hand, add party.bots_throw. duel_bot.gd: keep both _beware(me) and the _throws block. duel_match.gd: populate(c, opts.arena, opts.get("public", false)) AND the map_things.place line. landing_beat.gd: only the comment; take theirs, it says what happens over the network. party_furnish.gd: keep both _within and _ice and add both to what is returned.
- lab-to-friends (965398b2): alone scripts/duel/bot/duel_bot.gd, scripts/duel/duel_arenas.gd, scripts/duel/duel_world.gd, tests/GATE.txt; in the chain also scripts/duel/league/league_client.gd, scripts/duel/league/league_server.gd, scripts/ordan/maps/party_furnish.gd, scripts/spells/duel_raise.gd. Keep both sides' variables and preloads; the match options need both "public" and "full_magic"; VERSION is our highest plus one, never its 12. duel_raise.gd needs thought: keep base-red's paving() search and its lake-ice floor rule.
- spell-wave1a (6409e0ad): alone no conflict; after base-red data/tuning.json (lab.springboard), scripts/duel/pairs/springboard.gd (10 places), scripts/ordan/courtyard.gd. Both rewrote the Springboard: read both versions before choosing.
- spell-wave1b (16caa3fd): alone no conflict; in the chain data/tuning.json and tests/pair_wave_kit.gd. Keep one clear_rune list, its extra line for lens_parade and pyrite_floor, and both extra blocks (freefall and dark_adapt).
- spell-wave1c (10845421): alone no conflict; after 1a or 1b only scripts/duel/pairs/true_push.gd.uid. true_push.gd is the same file in all three; keep the uid that is already in (uid://b7avlmxww3rix).
- spellbook (a3ebd0b4): alone no conflict; in the chain scripts/duel/duel_arenas.gd (it took VERSION 17: take the highest plus one), scripts/duel/duel_commands.gd (keep both blocks), scripts/ordan/book/glance_pages.gd (lab-to-friends filters the rows inside the function spellbook rewrote: carry its filter over, including open_magic and the banned schools).
- favourites-sketch (e1a67ce1): no conflict, alone or in the chain.

### Traps

- GATE.min rule: ours + theirs - merge base. map-things, graveyard and base-red never raised it for their own new tests, so it is lower than it could be.
- A merge without conflict is not a tested merge. Here two of the faults (two `mark` in PartySmash, the pairs left behind) came without any conflict. After a merge look for a function that stands twice in one script: nothing compiles then, and the message points elsewhere.
- Whoever puts limbs aside with add_collision_exception_with must first ask get_collision_exceptions, keep his own list, and take back only that.
- MapThings calls crash.crash in _meet and crash.step while a thing holds him: keep both. MapThings._carry skips the parts listed in h.led.
- Each DuelArenas.VERSION must be new: an older room has to be refused.
- Files with a .uid added on both sides: keep the one already in HEAD.
- The dashed floor mark stays off for angel, ice and cactus (marks = false). danger() stays for bots. The boiler keeps its line until Guy answers.
- After match_over the guest sees people lying for good, because duel_pair.gd stops sending poses. The bots-throw stream owned this; whether it is complete there was not checked here.
- Not joined: game/map-things-drawings-2026-12-31 (drawing tools) and game/spell-films-2026-12-31 (tests/film_seven.gd) hold no game code to join.
- Do not push main before the full gate. Never force push.

### Temporary files

- Untracked docs/handover/ordered_pairs.* in several worktrees: import litter, do not commit.

## join3, first half (seven branches joined, and the lead's list after them)

Branch `integration/2026-12-30-cc`, from 76a46cf0. Seven real merges, then repairs. Wave 2 of the spells branched from d8e59035: from there on only new commits, no amend and no rebase.

**Goal.** Bring the growing wizard, the whole mover, the School Lab's spells for friends, spell wave 1 a/b/c and the bots that throw into one tree that compiles and passes its suites, then the lead's list a to g.

### Done and measured

- The merges, in order: f4cb2905 growing wizard, a6f51b83 whole mover, d789445c lab to friends, 510e735f wave 1a, ab4bd06b wave 1b, 20751d60 wave 1c, febe23e4 bots that throw. Later repairs on 1a, 1b, 1c are NOT in.
- DuelArenas.VERSION is 21, above every parent's.
- a. The sundial grows its giant with the true GrowingWizard; grown_body.gd is gone.
- b. test_glass_cut is green: 7e440121 came in with the growing wizard's branch, no cherry-pick.
- c. Stars for a man whose head, chest or upper arm meets masonry (PartyThrow.Stars): four, yellow, 0.85 s. 4 of 15 scouted throws into masonry gave them. Film: out/join3/stars.mp4, two throws, his face shown after each.
- d. The broken Ice Bolt seen in the dark library: out/join3/ice_library.png. Pale blue-white, lit by the room, reads as a broken block; its large pieces are round heaps of cubes more than splinters.
- e. test_duel_bot 6 of 6 on the joined tree; nothing to mend.
- f. Boots of glass, bot duels for two, the seat that draws the rune against the same seeds without it (tests/boots_balance.gd): 54 of 96 with it (56 %), 42 of 96 without (44 %). Counted in the second half only (48 duels): 64 runes drawn in all, somebody wore the boots in 28 duels, 6 times somebody sat down. Over 55 %, so the sit is weaker: 0.7 s, was 0.9 (`lab.glass_slip.sit_s`). NOT measured again after that. With 96 duels one point over the limit is no more than luck, and the boots themselves did not carry it: that seat won 13 of the 28 duels in which they were worn and 15 of the 20 in which they were not.
- g. Face prints in the market bell: 10 of 16 throws (6 before), voxels lost 311.0 in all (318.3 before), nobody dead. His head and both upper arms go first by 5 m/s when a bell stands in his way.
- From the lead's look at the first film: a head that meets a wall is scraped (one layer, at most 3 % of it, was up to 13 %), never on eyes, nose, mouth or beard, and no sliver sticks in a head (HitChips.graze). Shreds of him no longer stay up in the hole he made in the wall: they lay on the broken bricks inside it, now they slide out (Chunk._off_ledge; three throws tested, none left over 0.9 m).
- The "dark brown splinters" over the lower half of his face were no wound: the bruise of a hit (BodyOverlay) was drawn on the head's own large voxels, which the fine head hides, so a second, square jaw stood in front of his. It lies on the fine voxels now. True of every flash, rime and wet on a wizard's head.

### What was decided where two branches met

- `duel.landing_up_s` added; `duel.replay_s` stays removed; `lab.springboard.coil_m` / `coil_s` are dropped (nothing reads them).
- The lake keeps the ice cutters' sled and the benches of the bots' branch. The heave branch's two tea tables on the lake are dropped.
- A public match has no standing furniture and no PartyHeave. The School Lab keeps its lane clear: none of heave's pieces stand in it.
- iris_art.gd is deleted, as wave 1b did.
- GATE.min is 12783.

### Failing, or never run

- Merges 5, 6 and 7 got no suites of their own: they were run on the joined top. Merge 5 was imported, 6 and 7 only as the top.
- No suite is red at the end among those run on the last tree: test_compile, party_slam_wire, party_throw, party_smash, party_heave, duel_world, body_bell, crash_wounds, landing_beat, bots_throw, friends_boots, pairs_sundial_read, duel_pose, and the pure suites (537 tests).
- The other suites of the seven branches were green on d8e59035 and the test mends after it, not run again after the last changes (HitChips.graze, Chunk._off_ledge, BodyOverlay): duel_bot, growing_wizard, grip_part, party_furniture, party_rooms, glass_cut, whole_mover, friends_march / doors / bots, pair_bot, and the pairs of wave 1.
- Tests changed because their place changed, not their claim: bots_throw looks at 8 throws instead of 3; landing_beat starts without heave's pieces; party_heave counts the duel's sled as both seats'; party_smash grips him from behind, where there is robe.
- Old and not from here: test_party_shaving (2 tests), test_lifeline.test_a_hauled_foe_stops_at_a_flower_bed, and the one Lambda line test_passage prints.
- No full gate was run on this tree.

### Traps

- Heave's pieces stand by both seats in the courtyard. A suite that throws a man along z = 4.6 or -4.8 may meet a cabinet: `Tuning.entry("party.fun").value.heave = false` before the match starts (test_party_throw, test_landing_beat).
- Only the courtyard and the library have walls of stone a man can meet. In the greenhouse, the market, the graveyard and the laboratory the ward stops him, so nobody sees stars there.
- A piece of MASONRY may still lie in the hole it came from, two metres up, and is frozen there. Only what comes off a man slides out.
- Once in this work the engine aborted with "realloc(): invalid old size" in a probe of throws; the same probe ran clean several times after it. A branch of its own works on such a crash (engine-crash, e1a518dc); whether it is this one was not checked.

### Next steps, in order

- The second half: heave 8034ada0, cactus eeb08ae5, ice e9e1979b, engine-crash e1a518dc, get-up, the book, and the repairs of wave 1 (1a 676ecf20, 1b 43cfe0fd, 1c 3f226d9f).
- Then the full gate.

**Key files.** `scripts/duel/party_smash.gd`, `scripts/duel/party_throw.gd`, `scripts/spells/crash_wounds.gd`, `scripts/fighter/hit_chips.gd`, `scripts/voxel/chunk.gd`, `scripts/ordan/vfx/body_overlay.gd`, `scripts/duel/glass_boots.gd`, `scripts/duel/party_furniture.gd`, `tests/film_stars.gd`, `tests/boots_balance.gd`, `tests/bell_faces.gd`

## cactus (the old cactus of the greenhouse)

Branch `game/map-cactus-2027-01-01`. Head: f7a51163. Nothing uncommitted except import litter. Cut from faa80eb4.

**Goal.** One special physical thing for the social greenhouse map: a thrown wizard sticks to the big cactus, they lean back together, nothing moves, and it throws him home, towards the one who threw him. The top snaps off and breaks into rounds, and the red flower settles on a head. Nobody is without control for more than 3.4 s, nobody is unable to stand, nobody is left inside it, and host and guests see the same.

### Done and measured

- The builder finished and committed it: rules, look, shader, sounds, tuning (party.cactus), docs, film probe, two suites in tests/GATE.txt.
- No dashed line on the floor (marks = false). Its lean, falling earth and a soft shadow show where the top comes down.
- Film and still were seen by the lead ('excellent') and sent to Guy. They are on the old machine only, not in git.
- Builder's measurement: 66 throws in rooms of 2, 4 and 6; 65 reached it, all 65 stuck and were sent home. Time without control 2.28 / 2.77 / 3.39 s (least / median / longest). In 21 landings of the top the longest was 2.97 s. The full 66-throw test was run before the floor line was replaced by the shadow (the builder calls that a change to the look only).
- Independent check, run on a copy whose cactus.gd, map_things.gd and tuning.json are identical to f7a51163. The checker wrote no report; what follows is read from its logs.
- Checker, 3.4 s limit: ANSWERED, and it does not hold in the room of 6. 38 of 39 new throws reached the cactus (12 of 13 in the room of 2, all 13 in the rooms of 4 and 6). The thrown man was down at most 2.84 s (2 seats), 3.01 s (4) and 3.01 s (6). Others were down at most 2.50 s (2) and 2.97 s (4), but one person in the room of 6 was down for 6.11 s.
- Checker, nobody unable to stand: ANSWERED, held. In those 38 throws nobody was dead, maimed, lame or never up again.
- Checker, last round ending in the middle: ANSWERED, a fault was found (see half_done). Everybody stood up again in time; the longest was 3.38 s.
- Checker, host, guest and late guest the same: ANSWERED, passed in a room of 6 with guests joining from packets 0, 9, 23, 38, 64 and 140. Positions differed by 0.002 m at most. Up to ten shells stood up or came down one packet apart, which the checker's test allowed.
- Checker, does it hide the foe: MEASURED by rays from each seat's camera at the start, not judged. With 2, 3 and 5 seats nobody is hidden. With 4, 6 and 8 seats the person straight across is fully behind it (6 of 6 body points) for every seat.

### Half done, or found and not mended

- FOUND, not repaired: when the round or match ends just before the top lands, people under it stay standing inside the fallen rounds. 7 of 10 ends between 1.90 and 2.17 s after the touch left somebody in a round for about 4 s, until the test stopped. This run finished at 17:18, after the cut, so the checker never saw it. An earlier run found the same at 2.10 and 2.20 s with 4 seats.
- Likely cause, from reading the code only, not proven: aftermath() in scripts/ordan/maps/things/cactus.gd clears people only if the round was already over at land_s - 0.35 = 1.88 s. _land() runs only in step(), at land_s = 2.23 s. If the round ends between the two, neither happens.
- FOUND, not explained: one person without control for 6.11 s. Room of 6, throw #4, slot 1 thrown by slot 4 at 11.2 m/s; slot 0 went down 2.23 s after the touch, which is when the top lands. The checker counts a second fall within 0.25 s as the same loss, so it may be two falls in a row. A tracing run was written but never started.
- FOUND, not repaired: in normal play in the room of 6, two people ended up standing with a shin inside a fallen round (throws #1 and #2, slot 0 both times).
- FOUND once each in 20 early tests of a match end, not repeated: the man himself with a shin in the stump (end at 1.08 s, 2 seats) and the man inside two shells of the cactus (end at 0.45 s, 4 seats). In 16 further ends between 0.10 and 1.12 s nobody was left in it.
- NOT ANSWERED: whether the film is funny and understood at once with the sound off, ugly frames, anything hollow. The checker opened contact sheets of the film but wrote no verdict.
- NOT ANSWERED: how it looks from every seat. The checker's picture probe made the hall of 2 and two start pictures of the hall of 4, then stopped with an error (index 2 out of bounds). The hall of 6 is missing. No verdict was written.

### Seen passing

- Builder, on the final code: test_thing_cactus with test_thing_cactus_many 11 passed, 0 failed (small count: 9 throws, 21 landings).
- Builder, in the same turn (exact commit not known): test_map_things 14 passed, test_fun_gate 4 passed, test_thing_boiler with test_thing_boiler_land 13 passed.
- Checker's own guest test on the final code: passed.

### Failing, or never run

- FAIL, checker's own throw test on the final code: room of 6, 3 bad results (one 6.11 s, two people in a round). Rooms of 2 and 4 had none.
- FAIL, checker's own match-end test on the final code: 4 bad ends of 20. In the later, denser test, 7 of 10 ends just before the landing were bad (that test only prints and does not fail by itself).
- The branch's own suites do not catch these faults.
- Pure suites (tests/run_suites.gd), by the builder: 528 tests, 2 failed: test_solid_matter_data.test_alchemy_maps_every_forge_material (rust and pyrite not mapped) and test_vfx_toolkit.test_spell_cue_calls_have_bundled_sounds (fish.gd calls flat_slap). The builder counts both as older failures that game/base-red-2026-12-31 is for.
- Not run: the full gate on this branch, the full 66-throw count on the final code, cost on a real graphics card.
- Not run: the checker's tracing of the 6.11 s case and its 36 further throws (18 each in rooms of 6 and 4, seed 888).

### Next steps, in order

- 1. Write a test into tests/test_thing_cactus_many.gd: end the round or match at 1.90 to 2.20 s after the touch with somebody 1.0 to 2.5 m out along way(); nobody may still stand in a round afterwards. It should be red at first.
- 2. Repair aftermath() in scripts/ordan/maps/things/cactus.gd so that people are also cleared when the round ends between land_s - 0.35 and land_s. Run the test again.
- 3. Find the 6.11 s case: a room of 6, throws at 9 to 12.5 m/s, with people standing where the top lands; log every change of state. Decide whether it is one fall or two, then repair it.
- 4. Move people out of the rounds after the landing in normal play too. _move_away() stops after 0.9 s or as soon as the torso is out of the ground named by _under_it(); rounds also lie outside that ground. Whether that is the cause is not known.
- 5. Run THROWS=22 LANDINGS=21 with -- --test test_thing_cactus on the repaired code.
- 6. Look at the play from every seat in rooms of 2, 4 and 6. Decide whether the cactus may fully hide the person straight across with 4, 6 and 8 seats.
- 7. Watch the film again with the sound off and write the missing verdict. Then join, and measure the times again with the harder telekinetic throw.

### Traps

- The builder's report says 'finished'. The independent check found faults that are still open. Do not merge it as finished.
- The checker's tests (test_rchk_cactus.gd, test_rchk_ends.gd, rchk_views.gd) are only in the old machine's scratchpad, not in git. They must be written again from the numbers above.
- The checker's 'in a round' means: the middle of a body part is less than 0.36 m from the round's axis and inside its height. The game's own _inside test did not report these people, so MapThings._inside alone will not catch the fault.
- Longest time 3.39 s (builder) and 3.38 s (checker, match end) against the 3.4 s limit. The harder throw and the live body in the air are not in this branch.
- Names match as substrings: '--test test_thing_cactus' runs both suites.
- Joining with the ice branch conflicts in art/CREDITS.md, docs/tech/map_things.md and tests/GATE.txt (git merge-tree, checked). Keep both sides.
- tests/GATE.min is 12642 on both branches, each raised by 11 from 12631. After the join it must be raised by both (12653 from these two alone). Git will not warn about it.
- The ice branch changes shared map_things.gd (no broken pelvis in falls caused by things). Run the cactus suites again after the join.
- No .uid files are committed for tests/test_thing_cactus.gd and tests/test_thing_cactus_many.gd. An import may create them; commit them then.
- A wizard who dashes into the cactus sticks and is thrown back too. The builder kept this on purpose.

### Temporary files

- None committed on this branch.
- docs/handover/ordered_pairs.*.translation and ordered_pairs.csv.import (untracked import litter; do not commit)

**Key files.** `scripts/ordan/maps/things/cactus.gd`, `scripts/ordan/maps/things/cactus_view.gd`, `scripts/ordan/maps/things/cactus_flesh.gdshader`, `scripts/ordan/maps/map_things.gd`, `scripts/ordan/maps/map_thing.gd`, data/tuning.json (party.cactus, party.things), data/sounds.json (world.cactus_*), `tools/build_cactus_sounds.py`, `tests/test_thing_cactus.gd`, `tests/test_thing_cactus_many.gd`, `tests/film_cactus.gd`, `tests/GATE.txt`, `tests/GATE.min`, `docs/tech/map_things.md`

## ice (the lake's hanging block of ice)

Branch `game/map-ice-2027-01-01`. Head: 76b7216c = 'Work in progress' commit, which only adds the throwaway tests/zz_ice_check.gd. Last real commit: 66dc17a2. Cut from faa80eb4.

**Goal.** One special physical thing for the social lake map: a clear block of ice hanging in the ice cutters' tripod. A body thrown at it (also a dash, a strong blow, fire, or thawed ice under it) sets it off. It falls, white cracks run out, slabs of the lake rear up and tip people off, the tripod folds, and one last piece slides to the thrower. Nobody is without control for more than 3.4 s. Nobody dies, loses a limb or his legs, or is left inside something solid.

### Done and measured

- The whole thing is built and committed: rules, look, shaders, sounds, tuning (party.ice_block), holes cut in the lake floor (FrozenLake.tear / in_hole / mend_holes), boots soaked in holes (lake_ice.gd), docs, film probe and two suites that are listed in tests/GATE.txt.
- No dashed line on the floor: marks = false in ice_block.gd. Each slab's own white outline is the warning.
- Falls caused by map things no longer break a pelvis (scripts/ordan/maps/map_things.gd, _lose, _struck_down, _watch). This is shared code.
- Film and still were made about 15:20 to 15:37 UTC on 1 January, seen by the lead and sent to Guy. They are on the old machine only, not in git. The lead called the film excellent, except for its last 2.5 s.
- Measured on the final game code (run finished 17:23 UTC, THROWS=20 LANDINGS=7): 57 of 60 throws set it off in rooms of 2, 4 and 6. 84 falls lasted 2.16 / 2.81 / 3.34 s (least / median / longest). On rising slabs, 53 falls lasted 2.32 / 2.86 / 3.37 s. All are under the 3.4 s limit. No failure was reported for death, lost limb or lost legs.

### Half done, or found and not mended

- People left inside a solid. Commit 66dc17a2 lifts a caught person out of a hole first, frees him after 0.8 s instead of 1.2 s, and keeps looking for caught people for 1.5 s after the play ends. This cut the many-throws cases from 5 to 2, but did not solve it. The worker was cut off right after this result came in; nothing was tried after it.
- The 2 cases left in throws, printed as [seats, throw, slot, shell, torso height, state]: [4, 6, 3, 9, 1.6, stand] and [6, 11, 0, 26, 1.1, stand].
- The 2 cases left in landings, printed as [seats, round, slot, shell, [slab, how], state]: [4, 0, 1, 11, [5, walk], stand] and [4, 4, 1, 4, [3, down], stand].
- Shell numbers in ice_block.gd: 0 block, 1 heap, 2 to 7 leg halves, from 8 on the slabs, the last one is the sliding piece. With 18 slabs (2 and 6 seats) shell 26 is the sliding piece. So the cases are two slabs, one leg half and, in the room of 6, the sliding piece.
- test_lake_routes: the edit that switches the block off in this suite (Bells.gag) removed 17 of 19 failures. Two are left and unexplained: 'bank stays available if the main floor thaws'.
- Pictures from every seat: hall of 2 (before and after) and hall of 4 (before only) were rendered at 17:25 to 17:28 by the run that went on after the cut. The worker never looked at them. Hall of 4 after the play and hall of 6 are missing. The pictures are not in git.

### Seen passing

- On ice_block.gd as it is in 66dc17a2, run between 16:33 and 16:46 UTC: test_map_things 14 passed, test_lake_ice 5 passed, test_lake_cargo 1 passed, test_thing_boiler (with its _land suite) 13 passed, test_hanging_signs 5 passed, test_fun_gate 4 passed, test_loc 3 passed.
- test_thing_ice_block: 9 passed, 0 failed, but on the code BEFORE the last repair. Its log was created at 16:31:47 and ice_block.gd was changed at 16:32:03. It has not been run on the final code.

### Failing, or never run

- FAIL test_thing_ice_block_many, final game code, 17:23 UTC: 0 passed, 2 failed (test_many_throws and test_slabs_rise_under_people), both only on 'nobody is left in a solid'.
- FAIL test_lake_routes, final code, 17:23 UTC: 4 passed, 2 failed checks, both in test_open_lake_has_eight_clear_lanes_and_dry_return_points ('bank stays available if the main floor thaws', twice). The block is switched off in this test. Whether the base faa80eb4 fails the same way is not known.
- Not run on the final code: test_thing_ice_block.
- Not known: whether test_thing_ice_block_many passes at the gate's own smaller counts (4 throws and 3 landings per room).
- No result found for the pure suites (tests/run_suites.gd). The full gate was not run on this branch.
- No independent check has been made of this stream.

### Next steps, in order

- 1. Delete tests/zz_ice_check.gd. It is only a load check.
- 2. Repair 'left in a solid' in scripts/ordan/maps/things/ice_block.gd. Start with _free_people, _caught, _let_through, _clear_under and _spot_for. First find out whether these people are still being led out when the test looks (it waits 1.7 s at most), or are never noticed, or walk back in. The cause is not known.
- 3. Run again: THROWS=20 LANDINGS=7 with -- --test test_thing_ice_block_many (use SEATS=4 or SEATS=6 while repairing), then test_thing_ice_block, on the same code.
- 4. test_lake_routes: run it once on faa80eb4. If it is green there, print which bank point fails safe_return and why (Courtyard.safe_return in scripts/ordan/courtyard.gd, FrozenLake.safe_return). If it is red there too, record it as an older failure.
- 5. Look at the block from every seat in rooms of 2, 4 and 6 before and after the play: HALL=n ARENA=lake AT=0.01,3.6 STILLS=folder with -- --probe shots_boiler_seats.
- 6. Only if a new film is made anyway: keep the sliding piece and the two hats in the middle of the picture and let it bump into a shin at the end, or cut 1.5 s off the end. The lead also asked for a little more ice and less mist (harder edges on two or three faces, a few inner cracks) if cheap.
- 7. Run the pure suites, get an independent check with new seeds, then join. Measure the times again after joining the harder telekinetic throw.

### Traps

- The two many-throws tests fail on final code. Do not call this stream finished.
- The green test_thing_ice_block result belongs to older code.
- Names match as substrings: '--test test_thing_ice_block' also runs the _many suite. The worker used 'test_thing_ice_block.gd' to run only the first.
- Joining with the cactus conflicts in art/CREDITS.md, docs/tech/map_things.md and tests/GATE.txt (git merge-tree, checked). Keep both sides.
- tests/GATE.min is 12642 on both the ice and the cactus branch, each raised by 11 from 12631. After the join it must be raised by both (12653 from these two alone). Git will not warn about it.
- The longest times are 3.34 and 3.37 s, close to the 3.4 s limit.
- The change in map_things.gd affects every map thing. Test the boiler, cactus and angel after the join.
- With three seats and more the block stands in the middle on purpose, so a straight shot across the middle meets it. That is why test_lake_routes runs without it.
- Do not commit docs/handover/ordered_pairs.* import files. They show up as untracked.

### Temporary files

- tests/zz_ice_check.gd (committed in 76b7216c; delete it)
- docs/handover/ordered_pairs.*.translation and ordered_pairs.csv.import (untracked import litter; do not commit)

**Key files.** `scripts/ordan/maps/things/ice_block.gd`, `scripts/ordan/maps/things/ice_block_view.gd`, `scripts/ordan/maps/things/ice_clear.gdshader`, `scripts/ordan/maps/things/ice_slab.gdshader`, `scripts/ordan/maps/things/ice_water.gdshader`, `scripts/ordan/maps/map_things.gd`, `scripts/ordan/maps/frozen_lake.gd`, `scripts/ordan/maps/lake_ice.gd`, `scripts/ordan/maps/lake_sheet.gdshader`, data/tuning.json (party.ice_block), data/sounds.json (world.iceblock_*), `tools/build_ice_block_sounds.py`, `tests/test_thing_ice_block.gd`, `tests/test_thing_ice_block_many.gd`, `tests/ice_block_kit.gd`, `tests/test_lake_routes.gd`, `tests/film_ice_block.gd`, `tests/shots_boiler_seats.gd`, `docs/tech/map_things.md`

## heave: lift and throw furniture with a Telekinesis Bolt (stage 1)

Branch `game/heave-2027-01-01`. Head: 3b5fd29f (work-in-progress commit: one temporary test file only). Last real commit: 32d260fd. Base: 1d12011a (game/harder-crash-2026-12-31).

**Goal.** Guy's idea. In social rooms a Telekinesis Bolt that hits a piece of furniture grips it, lifts it, lets it hang, then throws it where the caster looks. It bursts on a man, a prop or stone. Who is hit is hurt at that spot. A thrown thing alone never kills and never cuts off a part. Nobody is without control longer than 3.4 s. Ranked, exams, trials, campaign and the public casual queue must stay as they are. Plan: docs/plans/telekinesis_objects.md. Only stage 1 is ordered now. Stage 2 (taking the thing back in the air) is not part of this work.

### Done and measured

- Committed: the rule in scripts/duel/party_heave.gd and the drawing in scripts/duel/party_heave_fx.gd. Numbers are in data/tuning.json (party.heave; switch party.fun.heave).
- Committed: extra furniture inside the courts for the foe to stand near (PartyFurnish.WITHIN in scripts/ordan/maps/party_furnish.gd).
- Committed: network rows 'heave' in scripts/duel/duel_world.gd, and again() for a guest who comes back.
- Committed: suite tests/test_party_heave.gd (14 tests), its line in tests/GATE.txt, tests/GATE.min raised from 12630 to 12644.
- Measured at 15:16 UTC with tests/measure_heave.gd, 7 rooms, 2 to 8 seats: 123 tries, 103 lifts. 49 hit the man aimed at, 12 hit another man. Grip to burst 0.76 to 1.71 s, middle 1.25 s. Nobody died. Worst single step 98.7 ms. Game code (scripts, data) has not changed since commit b7a74a80 (14:57), so these numbers are for the present game code.
- The plan document has a section 'Stage 1 as built' with these results (commit 397e8347).
- A first film (12.8 s, 1600x900, sound) and a four-panel sketch were made. They lie only on the old machine, not in git. The lead sent the sketch to Guy. The lead wants the film taken again.

### Half done, or found and not mended

- tests/test_tmp_heave_cause.gd (the whole last commit) is a diagnosis probe. It never ran: it does not compile. Line 6 calls _bare() and _room() inside a conditional expression without their own 'await' (log of 17:18: 0 passed, 1 failed). It was meant to tell whether the changed numbers of the older throw tests come from the PartyHeave node, from the extra props, or from the physics solver's order.
- Commit 32d260fd made two older furniture tests pass by building the court without the new pieces (_bare() in tests/party_furniture_kit.gd switches party.fun.heave off while the room is built). Before that they failed with the new pieces present: 'with a share of his speed: 9.86 of 10.12' and 'no more than from nearer: 43.9 N s after 35.5'. Why the new pieces change these throws is not known.
- The film retake the lead ordered at 17:06 UTC is not begun.
- One older test still fails (see tests).

### Seen passing

- test_party_heave: 14 passed, 0 failed (15:10 UTC; game code same as head).
- test_party_furniture: 15 passed, 0 failed (17:02 UTC, on 32d260fd).
- test_party_rooms: 12 passed, 0 failed (16:28 UTC, on 397e8347; not run again after 32d260fd, which only added _bare() to the shared kit).
- test_crash_wounds 13 passed, test_party_slam_wire 3 passed, test_party_wreck 3 passed (15:54 UTC, on 08948d5b; game code same as head).

### Failing, or never run

- FAILS: test_party_throw.test_physical_bolt_turns_to_latest_network_aim_and_bounces_once, 'direct bolt lifts rival' (17:00 UTC, on 32d260fd; 4 passed, 1 failed). The same suite passes 5 of 5 on the sister branch without heave. The log says the Bolt met a party_study (72.2 kg) and was refused with reason 'opening' (the fight was younger than party.heave opening_s = 2.0 s).
- Likely cause, calculated from the code and not run: the test's option clear_lane moves seat 1 to (6, 0, -7.5) in duel_match.gd, so WITHIN places a study at about (8.36, 0, -4.20), right beside the man at (8.0, 0, -4.75).
- tests/test_tmp_heave_cause.gd: does not compile, never ran.
- Pure suites (tests/run_suites.gd) on this branch: no run found in the files read. The full gate was not run.
- test_fun_gate was named in a run list, but no such file exists in tests/.

### Next steps, in order

- 1. Repair test_party_throw: build its room without the extra court pieces (the same way as _bare() in tests/party_furniture_kit.gd), or move the throw away from the study. Run test_party_throw alone. Do not weaken the check.
- 2. Decide about the open question: either repair tests/test_tmp_heave_cause.gd (write 'await _bare()' and 'await _room()' in a plain if/else), run it once and note the cause, or leave the cause as unknown. Then delete tests/test_tmp_heave_cause.gd in a commit.
- 3. Take the film again, as the lead ordered: same four beats (table, cabinet, Ward as answer, answered with his own spell), 12 to 14 s, camera one third closer. Use a bright social map that has a table and a bookcase (bell market or greenhouse were named), not the courtyard at night. The first blow must not be hidden behind the near column. After the bookcase, one closer shot of him crawling out, or cut on. End on the two people, not on dust. Scenes are the rows of SCENES in tests/film_heave.gd; other rows can be given as JSON in ORDAN_FILM_HEAVE.
- 4. Run once more together: test_party_heave, test_party_furniture, test_party_throw, test_party_rooms.
- 5. At the join: raise DuelArenas.VERSION by one (new props and a new network row).

### Traps

- WITHIN depends on the seat positions. Any test or mode that moves the seats also moves these pieces, and they can stand in the way of a throw.
- Merging with game/bots-throw-2027-01-01 conflicts in scripts/ordan/maps/party_furnish.gd and tests/GATE.min (tried with git merge-tree). Both branches change places(). Keep both: WITHIN for heave, and the ice pieces plus the 'open' argument for the public queue.
- GATE.min after joining both: 12630 + 14 + 12 = 12656, if nothing else is added.
- This branch has DuelArenas.VERSION 13. The integration branch already has 16.
- The public casual queue: the bots branch adds the option 'public'. Heave has no such check on its own branch. Whether heave is closed in the public party queue is not known; check test_every_other_room_stays_as_it_was and close it with 'public' at the join.
- The lead asked about one grey segment in the violet ring. By the code, party_heave_fx.gd draws notches in the holder's hat colour, so it is probably intended. Nobody answered him.
- Plan document, 'Not built': the mark at the screen's edge, fading the held thing for its holder, bots that answer a thrown thing, the light stool.
- The measured worst step of 98.7 ms is high; it was measured on a shared, busy machine.

### Temporary files

- tests/test_tmp_heave_cause.gd (committed by the save; delete it)
- docs/handover/ordered_pairs.* import files are untracked litter in the worktree; do not commit them

**Key files.** `scripts/duel/party_heave.gd`, `scripts/duel/party_heave_fx.gd`, `scripts/duel/duel_world.gd`, `scripts/duel/duel_match.gd`, `scripts/duel/duel_pair.gd`, `scripts/ordan/maps/party_furnish.gd`, `scripts/ordan/maps/party_furniture.gd`, `scripts/spells/solid_pieces.gd`, `scripts/spells/crash_wounds.gd`, `data/tuning.json`, `docs/plans/telekinesis_objects.md`, `tests/test_party_heave.gd`, `tests/measure_heave.gd`, `tests/film_heave.gd`, `tests/party_furniture_kit.gd`, `tests/test_party_throw.gd`

## bots: bots that throw people, the last landing seen by the guest, furniture on the lake

Branch `game/bots-throw-2027-01-01`. Head: 4986d6c9 (no uncommitted work, no save commit on top). Base: 1d12011a (game/harder-crash-2026-12-31).

**Goal.** Three things, social rooms only. (1) Bots grip a foe with telekinesis on purpose and throw him into the best thing near, readable before it happens, about one throw in ten seconds per bot, never the same victim twice in a row. Bots also answer such a throw. (2) In party rooms the phase stays 'over' until the last landing is done or 1.6 s pass, so a guest sees it too. (3) A sled and a bench of the ice cutters out on the lake, with 4 m round the centre free. Then measure about 20 bot rounds before and after, and film three real throws.

### Done and measured

- Committed: bots throw on purpose (scripts/duel/bot/bot_throw.gd, hooks in scripts/duel/bot/duel_bot.gd and scripts/duel/party_throw.gd, numbers in party.bots_throw).
- Committed: a bot that has just thrown lifts nobody for ten seconds, whatever its hand slips into (0967864a).
- Committed: the deciding round's landing for guests (scripts/duel/landing_beat.gd, duel_pair.gd, party_roster.gd).
- Committed: party_sled and party_bench (art/voxel/, made by tools/gen_furniture_lake.py).
- Committed: the public casual queue keeps its old clock and its old lake. The match option 'public' is set by LeagueServer and LeagueClient (a6373271).
- Committed: tests/test_bots_throw.gd and tests/test_landing_guests.gd with lines in tests/GATE.txt; tests/GATE.min raised from 12630 to 12642. Document docs/tech/bots_throw.md.
- Measured, 21 rounds before (BOTS=0, 11:39 UTC): 0 throws, 1 thing broken, 17 deaths, mean round 43.5 s, 1.51 s without control per seat.
- Measured, 21 rounds after (12:06 UTC, BEFORE commits 0967864a and a6373271): 26 throws, 20 things broken by bodies (5 of them furniture), 21 deaths, mean round 43.9 s, 2.07 s without control per seat, longest 3.73 s, no victim twice in a row.
- Measured, 6 rounds with newer code (15:01 UTC; courtyard, greenhouse, library): 6 throws, 8 things broken, 3 deaths, longest without control 3.56 s.
- Measured: in ordinary duels for two, four seeded rounds are step for step the same with BOTS=1 and BOTS=0 (11:03 to 11:07 UTC, before the last commits).

### Half done, or found and not mended

- The census after the last code changes is not done. The 21 rounds on the present head were queued and never ran. So the ordered 'after' numbers for the present code do not exist.
- The 3.4 s limit is not proven. The old measure shows up to 3.56 s (15:01) and 3.73 s (12:06), but it follows a flight past the moment he stands. Commit 4986d6c9 adds a stricter-to-the-point measure (off_worst_s, off_thrown_s: gripped or off his feet). That new measure has never been run.
- Search for good throws to film: 5 of 12 planned fights were scanned (logs on the old machine only). No film was made and there is no output folder for it.
- The lead's order of 15:00 UTC is only partly met. The phase waits for the landing, and poses go out until then. But duel_pair.gd still stops sending poses at match_over. So a guest may still see people lie who stand on the host. 'Send poses until everybody is up or 4 s have passed, party rooms' is not in the code.

### Seen passing

- test_bots_throw: 5 passed, 0 failed (15:44 UTC, on the code of the head).
- test_landing_guests: 5 passed, 0 failed (15:23 UTC; game code same as head).
- test_landing_beat: 7 passed, 0 failed (15:10 UTC; game code same as head).
- test_party_rooms: 14 passed, 0 failed (16:07 UTC, head).
- test_arena_evaluation: 3 passed, 0 failed (16:16 UTC, head).
- test_party_throw: 5 passed, 0 failed (14:12 UTC, before commit a6373271).

### Failing, or never run

- FAILS: test_duel_bot.test_archmage_beats_initiate_by_the_body: 4 body victories in twelve rounds, the test wants at least 7 (14:25 UTC; 5 passed, 1 failed). The same suite passed 6 of 6 on 31 December on the base-red work and its check. It was not run on this branch's base 1d12011a, so whether this branch or the harder-crash branch causes it is not known. The unchanged ordinary duels (see done) speak against the throwing code.
- NOT RUN to the end: test_match_queue. It was stopped or never reached; there is no result. It matters, because LeagueServer and LeagueClient were changed.
- Pure suites (tests/run_suites.gd): no run found in the files read. The full gate was not run.

### Next steps, in order

- 1. Run test_match_queue.
- 2. Run the census on the head over all seven maps, three rounds each: godot --headless --fixed-fps 120 --path . -- --probe bots_census (environment MAPS, ROUNDS, SEED, SEATS). Read off_worst_s and off_thrown_s against the 3.4 s limit. If somebody is over it, mend that first. Known case: greenhouse seed 100, a man down 242 steps and rising 180 steps (3.52 s), not thrown.
- 3. Build the lead's order: in party rooms poses go on after match_over until everybody is up or 4 s have passed (scripts/duel/duel_pair.gd, the condition m.phase != "match_over" near line 658). Add a check to tests/test_landing_guests.gd.
- 4. Find the cause of the test_duel_bot failure: run that one test on 1d12011a. Do not lower the number.
- 5. Film: bots only, three good throws as they really happened, 1600x900, 10 to 16 s with sound. Probe film_bots, rows in ORDAN_FILM_BOTS: [map, seats, rank, seed, which throw, seconds after the crash]. Best candidates from the scan: lake 4 seats rank 4 seed 503 (sled broken at 8.79 s, bench at 15.01 s, sled again at 16.85 s). Look at the pictures before calling it good.
- 6. At the join: raise DuelArenas.VERSION (new props on the lake).

### Traps

- The scan logs count 'throw' tries, not hits. 'FILM look' means the bot aims. Only 'throws' and 'broke' in the 'FILM end' line tell what happened.
- Scan results: alchemy_lab 611 no throw; bell_market 612 one throw into a wall; library 613 one throw; lake 614 one throw, nothing broken; greenhouse 615 was cut off.
- film_bots runs at --fixed-fps 24 and the census at 120. Whether the same seed gives the same fight in both is not known.
- bot_throw.join returns null outside social rooms, and also for teams, cup, co-op, School Lab, scroll trial, rival lesson, Rector and public rooms. Keep it so: ranked must stay as it is.
- Bots use the map's special thing only through colliders with the meta 'map_thing' (court.things). That comes from the map-things work and was not tested together on this branch.
- Merging with game/heave-2027-01-01 conflicts in scripts/ordan/maps/party_furnish.gd and tests/GATE.min. Keep both sides. GATE.min for both: 12656.
- This branch has DuelArenas.VERSION 13. The integration branch already has 16.
- The ice block of game/map-ice-2027-01-01 stands in the lake's middle. 4 m round the centre are kept free for it; check this after the join.

### Temporary files

- None committed. docs/handover/ordered_pairs.* import files are untracked litter in the worktree; do not commit them
- tests/bots_census.gd and tests/film_bots.gd are probes and are meant to stay

**Key files.** `scripts/duel/bot/bot_throw.gd`, `scripts/duel/bot/duel_bot.gd`, `scripts/duel/landing_beat.gd`, `scripts/duel/duel_pair.gd`, `scripts/duel/party_roster.gd`, `scripts/duel/party_throw.gd`, `scripts/duel/league/league_server.gd`, `scripts/duel/league/league_client.gd`, `scripts/ordan/maps/party_furnish.gd`, `scripts/ordan/maps/party_furniture.gd`, `scripts/ordan/maps/furniture_mess.gd`, `tools/gen_furniture_lake.py`, `data/tuning.json`, `docs/tech/bots_throw.md`, `docs/plans/fun_plan_he.md`, `tests/test_bots_throw.gd`, `tests/test_landing_guests.gd`, `tests/bots_census.gd`, `tests/film_bots.gd`, `tests/test_duel_bot.gd`

## friends (School Lab spells in friends' rooms)

Branch `game/lab-to-friends-2026-12-31`. Head: 965398b22c0f65619330533de4872d4d512168d5 (1 Jan 2027, 16:43:55 UTC). Working tree clean: nothing uncommitted. Not pushed under its own name; the commit is a parent of origin/wip/all-streams (a safety copy, never merge that branch). Base: c52ab302. 14 commits, 91 files, +5883/-141.

**Goal.** Guy's yes of 31 December: spells that worked only in the School Lab also work in battles with friends (party rooms of 2, 3 or 4 seats, and two pairs), the same for host and guest. Ranked, exams, cup, co-op, campaign, deathmatch and the public party queue stay as they were. Bots fight on. The order to finish: every test_friends_* suite green, plus one film of 15 to 25 s, 1600x900 with sound, of the five funniest or most impressive moments.

### Done and measured

- The switch is committed: DuelMatch.opts.full_magic, decided only by Friends.accepts() in scripts/duel/friends_magic.gd. The table of open spells is party.magic in data/tuning.json; a missing row means closed.
- Committed: space doors (one pair per caster), glass boots, furniture that wakes and walks, mirages, corks, rings, marks, cords, raise (wind, ice pillar, geyser), doubles, singles, and bot tricks (scripts/duel/bot/academy_tricks.gd).
- Committed: the network rows (scripts/duel/friends_wire.gd) and a once-a-second 'book' word for who missed something. Measured in the suite: 1483 bytes a second over 5.2 s; the once-a-second word is 304 bytes.
- Committed: the frozen lake's sheets count as a floor for what rises and for a cord's end.
- Committed: all 15 test_friends_* suites stand in tests/GATE.txt (lines 1526 to 1540).
- Committed: docs/tech/friends_magic.md (switch, table, who does what, network, rules of a hold, how to open another spell, checks).
- Measured: layout, log, world and pose hashes of a duel, a ranked match, an exam and a public room were identical on this branch and on base c52ab302. This was an earlier run (test_zz_base, a scratch suite, not in the repository); the exact commit it ran on is not known.
- The last commit gives the two-machine probe its own name (tests/magic_pair_probe.gd, tools/magic_pair_probe.py) and puts tests/friends_probe.gd back as it is in c52ab302, because tools/league_probe.py and tests/full_friends_probe.gd use that old one.
- A film of 23.75 s, 1600x900, 570 frames, with sound was cut at 17:09 UTC on the old machine: ice pillar, glass boots, space doors, fruit stall, furniture march. It is NOT in the repository. Its captions are broken (see half_done).

### Half done, or found and not mended

- The two-machine probe never passes. Doors, the guest's crossing and the glass boots work on both sides. Then the guest's Animation bolt misses the table in all 6 tries, so 'a table that walks' never happens. That a guest can wake furniture over a real connection is therefore NOT proven. The in-process suites test_friends_march and test_friends_wire do pass.
- What the last probe run shows: the table's aim point is (-8.4, 0.87, -1.95). The host sees the guest's eye at (-4.55, 3.82, 2.36) with yaw -2.113 and pitch -0.380, and the bolt goes to the wall at (-10.0, 1.27, -0.93). By my arithmetic, from that eye the table needs yaw about -2.41 and pitch about -0.47. Cause not known: a fault of the probe, or the guest's camera and the host's copy of it stand in different places (that would be a real aiming bug for guests). The guest's own eye position is not printed.
- The film's captions are cut off. The cutting script escaped the colon wrongly, so the picture says 'Alchemy rune\', 'Space\', 'Animation\', 'Animation twice\' with a stray backslash. The worker was cut off before seeing it. Only 'Ice, raised' is right.
- Whether the lead or Guy has seen this film: not known. The lead's notes do not mention it.
- The cutting script lived only in the scratchpad. The film's scenes are in the repository (tests/film_friends.gd).

### Seen passing

- All 15 test_friends_* suites, 59 tests, 0 failures. Run from 15:40 to 15:55 UTC in one engine process, on the code of 18bff536 (plus probe edits that touch no suite). Commits after that change only tests/film_friends.gd, the probes, tools and docs, so the game code at head is the code that was tested.
- Same run, also green: test_duel_raise, test_school_marks, test_ice_mark, test_school_tether, test_tether_ice, test_school_orbit, test_hour_orbit, test_glass_boots, test_double_support, test_double_perception, test_enemy_mirage, test_mirage_choice, test_duel_ward, test_duel_world, test_duel_loopback, test_duel_pose, test_party_furniture. Whole run: 173 passed.
- Probe comparison, run of 17:13 UTC on head: 226 moments alike on host and guest, 0 different, 0 rejected rows. This covers doors and boots, not walking furniture.

### Failing, or never run

- tools/magic_pair_probe.py, last run 17:13 to 17:14 UTC on head: FAIL. Host: 'never: a table that walks'. Guest: 'never: ["animation"] of the guest'.
- The same probe with --rejoin: last run 16:38 UTC under the old name friends_probe.py: FAIL with the same two reasons. Not run on head.
- tools/league_probe.py --friends 3 --port 27710, last run 17:15 to 17:16 UTC on head: reported 'Probe failed cara'. But server, alice, bob and cara each wrote passed:true. The tool stopped on an engine line 'ERROR: Method/function failed. Returning: -0x6C00' (packet_peer_mbed_dtls.cpp:48) at cara's exit. Whether the base prints the same line is not known. An earlier failure (Nil 'm' in friends_probe.gd) came from the changed probe and is gone since 965398b2.
- test_party_spring: 3 tests fail (test_drawn_square_vaults_a_low_wall_and_replicates_only_the_cover, test_low_ceiling_shields_and_room_boundaries, test_wide_slab_takes_two_riders_and_stops_when_broken). The same 3 fail on base c52ab302.
- test_school_bolt.test_drawing_pays_for_a_mixed_launch_and_moves_a_real_target fails. It fails on base c52ab302 too.
- The full gate (tests/GATE.txt) was not run on this branch. No run was made joined with the integration branch.

### Next steps, in order

- Find out why the guest's bolt misses. In tests/magic_pair_probe.gd, function _throw, print the guest's own pair.m.cams[1].global_position, yaw and pitch just before the click, and compare with the host's line 'HOST the guest shoots from'. If the two eyes differ, the game has an aiming bug for guests and it must be mended. If not, mend the probe's aim.
- Run: GODOT=<godot 4.7.2> python3 tools/magic_pair_probe.py --logs <dir>, then the same with --rejoin --port 27672. Both must pass.
- Run tools/league_probe.py --friends 3 again. Decide whether the DTLS line at exit is old noise by running it once on the base.
- Make the film again or cut it again with right captions. The source recording is not in the repository. Record: SCALE3D=0.8 FILM_NOTES=1 <godot> --path . --resolution 1600x900 --fixed-fps 24 --quit-after 9000 --write-movie f.avi -- --probe film_friends pillar boots doors stall march. The run prints 'CUT in/out <frame>' for the cuts. Put captions in a text file (drawtext textfile=) or leave out the colon. The scene took about 23 minutes on the old machine.
- Join into integration/2026-12-30-cc. A trial merge conflicts in four files: scripts/duel/bot/duel_bot.gd, scripts/duel/duel_arenas.gd, scripts/duel/duel_world.gd, tests/GATE.txt. Then run the 15 friends suites and the full gate.

### Traps

- DuelArenas.VERSION is 12 here. Integration has 16, the book branch 17, ice 14, heave and bots 13. After the join it must be higher than every one of them.
- This branch is 67 commits behind integration 3d04bc38.
- Use tools/magic_pair_probe.py, not tools/friends_probe.py (renamed). tests/friends_probe.gd is the older probe of private rooms and must stay as it is.
- Never use Fighter.team to ask who is a foe: it is the seat. Use friends.foes(slot) and SpellHits.teammate.
- One bad row refuses a whole network batch. The host checks its own rows with the same function and logs what it drops.
- A table is open between its legs. An Animation bolt must meet the top, or the floor within party.march.near_m of it.
- On the lake the wooden screens block the tests' shots. tests/friends_kit.gd switches their collision off unless 'cover' is asked for.
- Two rooms of one seed differ slightly in body positions (up to about 0.13 m in the TWICE print). The test accepts it.
- Not open yet, by design: the other marks, the Air and Nature tethers, ordered pairs with an academy glyph, and bots in the seats of a networked room.

### Temporary files

- None are in git. All of these are on the old machine only, under /tmp/claude-0/s/000975821764/scratchpad: out/friends/friends_spells.mp4 (21 MB, broken captions), frs/f.avi (133 MB, source of the film), frs/s.avi, frs/*.jpg, frp/ and frp3/ (probe logs), frn*.log, frf.log, frp.log, fr_*.sh.
- hitches.txt in the worktree is ignored by git.

**Key files.** `docs/tech/friends_magic.md`, `scripts/duel/friends_magic.gd`, `scripts/duel/friends_wire.gd`, `scripts/duel/friends_mirage.gd`, `scripts/duel/furniture_march.gd`, `scripts/duel/bot/academy_tricks.gd`, `scripts/duel/duel_arenas.gd`, `data/tuning.json`, `tests/friends_kit.gd`, `tests/magic_pair_probe.gd`, `tools/magic_pair_probe.py`, `tools/league_probe.py`, `tests/film_friends.gd`, `tests/test_friends_march.gd`, `tests/test_friends_wire.gd`

## wave1a (spell review, first wave, team a: Even Step, Tumble, Springboard, Carousel, Momentum Mine, Repelling Palm, Wall Wrestler, Weathering)

Branch `game/spell-wave1a-2026-12-31`. Head: 6409e0ad (adds only two .uid files; the last real work is 3e607883). Cut from integration/2026-12-30-cc at c52ab302. Not merged into the integration branch. On the remote it was seen only inside origin/wip/all-streams, a safety copy that says 'Never merge this branch': take the commits by hash from there.

**Goal.** Build eight pairs by the decisions of the spell review. Each pair needs code, effect, all eight forms, bot reason, numbers in data/tuning.json, design entry in data/interactions.json, and a suite with a test of what is new. Then one film of 4 to 6 s per pair. The first cut of the film was seen by the lead and sent to Guy. The last order was: mend only the lead's four film remarks, film those pairs again, run the suites, report.

### Done and measured

- All eight pairs are built and committed. Each pair's own suite passed on the code of its time; see tests_pass.
- air+arcane Even Step: rebuilt. Commit 3e607883 is the answer to the lead's remark 1: only the feet stop at the line, the crockery flies on, the row goes over like dominoes, the man last. Its suite passes on this code. NOT finished as a picture: see half_done.
- air+levitation Tumble: done (51c9e097 and earlier). Filmed.
- alchemy+levitation Springboard: done (d9dbf7d7, then the saved work 6e679214). Filmed. The lead called it strong.
- levitation+gravity Carousel: done (28fc2a6a and earlier). Filmed. The lead called it strong.
- levitation+arcane Momentum Mine: done (6502f6a9). Filmed. The lead called it strong.
- arcane+metal Repelling Palm: done (inside 6e679214). Filmed. The lead called it strong.
- necromancy+telekinesis Wall Wrestler: mechanic done (dd8dd161, ad18c060, dde03a61). Filmed. The throw was called strong. Its camera is still to be changed.
- air+time Weathering: done (e610d4e3). 3e607883 adds long cracks that run on while the wood stands, with a groan and a pinch of dust. Its suite passes on this code. Its take in tests/film_wave1a.gd was shortened from 5.6 to 4.3 s.
- Shared pieces: scripts/duel/pairs/true_push.gd (pushes above the 3.6 m/s cap) and scripts/duel/pairs/loose_room.gd (moves whole furniture).
- docs/tech/pairs_plan.md has the new text for Even Step.
- First film team_a.mp4 (35.7 s, all eight pairs) was made at 11:31 on 1 January from the code before 3e607883. It lies only in the scratchpad, not in git.

### Half done, or found and not mended

- Film remark 1, Even Step: code written and suite green. Trial stills were rendered at 17:16 to 17:18 UTC, but the worker was cut off before looking at them. I looked at a few: the take's current camera, eye (8.6, 1.7, 2.6), sees only a black surface. The eye (4.4, 1.9, 4.7) looking at (3.9, 0.9, 0) gives a clear picture. In the two stills I saw from that eye (1.6 s and 3.4 s) it is hard to read that the row fell like dominoes: the man stands among wreckage. Judge it in the moving film.
- Film remark 2, Wall Wrestler hidden behind the cabinet: camera NOT changed yet. tests/film_wave1a.gd still has the old eye (3.2, 1.7, 5.2). Trial stills from four eyes exist. The eye (3.2, 3.4, 4.0) looking at (5.6, 0.8, 0) shows him in the broken cabinet at 1.4 s and standing up at 3.6 s. The eye (9.2, 2.2, 3.2) is blocked by a wall. I did not look at the other two.
- Film remark 3, Weathering's 2.5 idle seconds: cracks added and take shortened. Not filmed and not looked at.
- Film remark 4, lifted floor slabs nearly white: not done here on purpose. The cure is DustFx.grit / Breakable.lit_layers on game/harder-crash-2026-12-31, to come at the join.

### Seen passing

- On 3e607883 (1 January, 17:22 to 17:23 UTC): test_pairs_even_step 13 passed, 0 failed.
- On 3e607883 (same run): test_pairs_weathering 11 passed, 0 failed.
- test_pairs_wall_wrestler 13 passed, 0 failed at 11:29 UTC, on the code of dde03a61.
- On the code committed around 10:00 UTC (51c9e097 to ad18c060), runs of 09:50 to 10:11: test_pairs_carousel 13, test_pairs_momentum_mine 13, test_pairs_repelling_palm 14, test_pairs_springboard 18, test_pairs_tumble 8, all with 0 failed.

### Failing, or never run

- Pure suites (tests/run_suites.gd), last complete run 10:17 UTC: 536 tests, 2 failed. test_solid_matter_data.test_alchemy_maps_every_forge_material (rust and pyrite) and test_vfx_toolkit.test_spell_cue_calls_have_bundled_sounds (fish.gd calls flat_slap). Both are older than this branch; game/base-red-2026-12-31 has commits for them (088f082d, 1005f932).
- Pure suites were not run again after that. A second run was killed by the limit before it gave a result.
- Not run since loose_room.gd changed in 3e607883: test_pairs_carousel, test_pairs_momentum_mine, test_pairs_repelling_palm, test_pairs_springboard, test_pairs_tumble, test_pairs_wall_wrestler. The first four use loose_room.gd.
- test_pair_bot on this branch: no run seen, not known.
- The full gate was never run on this branch.

### Next steps, in order

- Edit tests/film_wave1a.gd. even_step: eye (4.4, 1.9, 4.7), mark (3.9, 0.9, 0). wall_wrestler: eye (3.2, 3.4, 4.0), mark (5.6, 0.8, 0). Check each with STILLS first.
- Film even_step, wall_wrestler and weathering again with the probe film_wave1a (PAIRS=...), 1280x720. Look at dense sheets. Ask of Even Step: does a stranger see a row that goes over like dominoes? If not, say so or give it another end.
- Run test_pairs_carousel, test_pairs_momentum_mine, test_pairs_repelling_palm, test_pairs_springboard, test_pairs_tumble and test_pairs_wall_wrestler once on the head, then the pure suites.
- Cut and join the eight takes again. The old film is not in git, so the other five takes must be filmed again if the scratchpad is gone.
- Then the branch is ready for the join. Join it with wave1b and wave1c (see traps).

### Traps

- true_push.gd is byte for byte the same in all three wave branches. loose_room.gd exists only here.
- data/interactions.json, data/pairs.json and data/tuning.json are changed by all three wave branches. They share no other files except true_push.gd and its .uid.
- Springboard also exists on game/base-red-2026-12-31 (b80b3f70, 2024cce5, b4261f88: springboard.gd, its suite, a film probe). Here d9dbf7d7 has the same subject line as b80b3f70, with more added later. Join by hand, keep one mechanism.
- The film probe stages things and the rival stands still. The lead's rule: no second without something happening, the victim never hidden at the end.
- true_push has one ceiling: combo.true_push.max_mps. Do not raise combo.max_push instead.
- No dashed danger lines and no replay. These are Guy's words.

### Temporary files

- Untracked import litter in the worktree: docs/handover/ordered_pairs.csv.import and ordered_pairs.*.translation. Do not commit.
- Only in this machine's scratchpad, lost to the next developer: out/wave1/team_a.mp4 and eight stills team_a_<pair>.jpg, w1a_f/ (trial stills and the last test logs), t2-w1a/ (older logs), the film and cut scripts w1a_film.sh, w1a_join.sh, w1a_cuts.txt.
- tests/film_wave1a.gd and tests/room_stuff.gd are committed helpers of the film and tests, not suites of the gate.

**Key files.** `scripts/duel/pairs/even_step.gd`, `scripts/duel/pairs/even_step_art.gd`, `scripts/duel/pairs/weathering.gd`, `scripts/duel/pairs/weather_age.gd`, `scripts/duel/pairs/weather_art.gd`, `scripts/duel/pairs/wall_wrestler.gd`, `scripts/duel/pairs/tumble.gd`, `scripts/duel/pairs/springboard.gd`, `scripts/duel/pairs/carousel.gd`, `scripts/duel/pairs/momentum_mine.gd`, `scripts/duel/pairs/repelling_palm.gd`, `scripts/duel/pairs/true_push.gd`, `scripts/duel/pairs/loose_room.gd`, `tests/film_wave1a.gd`, `tests/room_stuff.gd`, `tests/test_pairs_even_step.gd`, `tests/test_pairs_weathering.gd`, `tests/test_pairs_wall_wrestler.gd`, `data/tuning.json`, `data/interactions.json`, `data/pairs.json`, `docs/tech/pairs_plan.md`

## wave1b (spell review, first wave, team b: Rainbow, amber statue, black sun, smoke lid, Fool's Gold, lens parade, stale light, sundial)

Branch `game/spell-wave1b-2026-12-31`. Head: 16caa3fd (1 January 17:00 UTC). Only two commits over c52ab302: 15e47c50 (saved work, holds all eight pairs) and 16caa3fd. Working tree clean. Not merged into the integration branch. On the remote it was seen only inside origin/wip/all-streams ('Never merge this branch').

**Goal.** Build eight pairs by the decisions of the spell review, then the film team_b.mp4. Last order: everything is in one saved commit, split nothing, finish pair by pair. If not all fit, finish fewer wholly and name what is left.

### Done and measured

- Code, numbers, design entries (8 rows in data/interactions.json), bot reasons and new tests are written and committed for all eight pairs. NONE of them is confirmed on the head: 16caa3fd changed several pairs and no test has run on it.
- water+light Rainbow (rainbow.gd, rainbow_arch.gd): built. 10 tests passed, 1 failed on earlier code. In stills of 12:05 the man runs over a solid seven-band arch; it reads very well.
- time+light amber statue (amber_print.gd, amber_statue.gd, light_print.gd): built. Own suite 12 of 12 on earlier code.
- light+shadow black sun (dark_adapt.gd, black_sun.gd): built. In the stills the great black disc with a burning rim and the closing white ring read well. Its suite passed 10 of 10 at 09:42, but black_sun.gd and dark_adapt.gd changed at 11:34 and 11:44, after that run.
- shadow+levitation smoke lid (smoke_lid.gd): built. Own suite 10 of 10 on earlier code. This pair's own files were not changed in 16caa3fd.
- illusion+alchemy Fool's Gold (fool_plate.gd, gilt.gd): built. Own suite 16 of 16 at about 11:20. gilt.gd changed at 13:10 and fool_plate.gd at 17:00, after that run.
- illusion+size lens parade (lens_parade.gd, pea_parade.gd, pea_art.gd): built. Own suite 11 of 11. Its own files were not changed in 16caa3fd.
- light+time stale light (stale_light.gd, late_image.gd): built. Own suite 12 of 12. Its own files were not changed in 16caa3fd.
- shadow+size sundial (sundial.gd, sundial_art.gd): built. Own suite 9 of 9 on earlier code.

### Half done, or found and not mended

- 16caa3fd is written and untested. It lets a shot's own momentum count against the gold, the amber statue, the rainbow arch and the sundial's block (new met_J in unique_pairs.gd and blow_J in pair_cast.gd). It raises lab.sundial slab_J from 34 to 90 to match. It makes a shot that stops on something lying on the gold set the gold off.
- 16caa3fd also holds the intended cures for three of the five failures of the last test run: the amber pane is drawn again (_gates in amber_print.gd), the black sun's rim is drawn for the headless outline test (tests/pair_wave_kit.gd), and the test of the caster on his own arch uses lab_match (tests/test_pairs_rainbow.gd). None was run.
- Film: the probe tests/film_wave1b.gd has takes for all eight pairs, shortened and re-staged in 16caa3fd, not run since. No film exists: team_b.mp4 was never made.
- Fool's Gold: in a headless take before 16caa3fd the second shot did not set the gold off. The change in fool_plate.gd is meant to cure that. Not checked.

### Seen passing

- All of these are from 12:14 to 12:41 UTC, on code before 16caa3fd (a few files also changed until 13:10): test_pairs_amber_print 12, test_pairs_lens_parade 11, test_pairs_smoke_lid 10, test_pairs_stale_light 12, test_pairs_sundial 9, test_pairs_pyrite_floor 11, test_pairs_sundial_read 1, test_pairs_wave3aq 3, test_pairs_wave3at 2, test_pairs_wave3aw 2, test_pairs_wave3ce 2, test_pairs_wave3w 2, and the provenance suites aq 12, at 26, aw 18, ce 18. All with 0 failed.
- From 11:08 to 11:20 UTC, older code: test_pairs_fool_plate 16, test_pairs_fog_troupe 9, test_pairs_aw_contacts 16, test_pairs_ba_provenance 18, test_pairs_ck_provenance 18, test_pairs_w_returns 4. All with 0 failed.
- From 09:31 to 09:42 UTC, older still: test_pairs_dark_adapt 10 with 0 failed.

### Failing, or never run

- NOTHING has been run on the head 16caa3fd. A dry run of all takes and a test run were waiting in the queue when the limit came; their logs do not exist.
- Last run (12:14 UTC): 277 passed, 5 failed.
- test_pairs_rainbow.test_the_caster_rides_his_own_arch: 'paid rainbow raise' (the drawn Raise was not accepted). Cure written, not run.
- test_pairs_wave3ba.test_wall_outlines_at_twelve_metres: dark_adapt has no visible silhouette. Cure written, not run.
- test_pairs_wave3ck.test_wall_outlines_at_twelve_metres: amber_print has no visible silhouette. Cure written, not run.
- test_pair_bot.test_each_pair_has_its_one_reason (gravity pairs) and test_pair_bot.test_stock_for_a_prop_trees_and_a_floating_shadow: not from this branch's pairs. The same failures are in older logs of other streams. game/base-red-2026-12-31 changes tests/test_pair_bot.gd.
- Pure suites at 12:47 UTC: 536 tests, 2 failed, the same two old ones as on wave1a (rust and pyrite in alchemy; flat_slap in fish.gd). Not run on the head.
- The full gate was never run on this branch.

### Next steps, in order

- Run on the head, in one engine run: test_pairs_rainbow, test_pairs_amber_print, test_pairs_dark_adapt, test_pairs_fool_plate, test_pairs_sundial, test_pairs_stale_light, test_pairs_wave3ba, test_pairs_wave3ck, test_pairs_w_returns. Form: godot --headless --fixed-fps 120 --path . -- --test a,b,c
- Because unique_pairs.gd and pair_cast.gd are shared by every pair, also run test_pairs_smoke_lid, test_pairs_lens_parade, test_pairs_pyrite_floor and a few suites of pairs of other teams.
- Run the takes headless: DRY=1 PAIRS=rainbow:bolt,amber_print:bolt,dark_adapt:bolt,smoke_lid:bolt,fool_plate:bolt,lens_parade:bolt,stale_light:bolt,sundial:bolt,amber_print:wall with --probe film_wave1b. Look above all for 'went_off' at fool_plate.
- Mend what fails, commit. Then film the eight takes at 1280x720 with sound, look at dense sheets, cut 4 to 6 s each with the pair's English name, and join them to team_b.mp4.
- Run the pure suites once, then hand over for the join.

### Traps

- slab_J 90 belongs to the new way of counting momentum. If you take back blow_J, put 34 back.
- met_J is set only while a contact is told (touch) and put to 0 right after. Read it only inside felt().
- The saved commit 15e47c50 mixes all eight pairs. The lead said: do not split it.
- Lead's rule for the film: no second without something happening, the victim never hidden at the end.
- In the stills of 12:05 the rainbow take was empty at the end, since the man had left the picture. That is why the caster now follows him over the arch in the take.
- true_push.gd is the same file as on wave1a. loose_room.gd is not on this branch.
- iris_art.gd was deleted on purpose (the old look of dark_adapt).
- The join with wave1a and wave1c meets in data/interactions.json, data/pairs.json and data/tuning.json.

### Temporary files

- Nothing untracked was seen in the worktree.
- Only in this machine's scratchpad (folder teamb/), lost to the next developer: test logs t1.log, t2.log, t3.log, pure.log, still sheets g_<pair>.jpg, and the helper scripts w.sh, run1.sh, cut.py.
- tests/film_wave1b.gd is a committed film probe, not a suite of the gate.

**Key files.** `scripts/duel/pairs/rainbow.gd`, `scripts/duel/pairs/rainbow_arch.gd`, `scripts/duel/pairs/amber_print.gd`, `scripts/duel/pairs/amber_statue.gd`, `scripts/duel/pairs/light_print.gd`, `scripts/duel/pairs/dark_adapt.gd`, `scripts/duel/pairs/black_sun.gd`, `scripts/duel/pairs/smoke_lid.gd`, `scripts/duel/pairs/fool_plate.gd`, `scripts/duel/pairs/gilt.gd`, `scripts/duel/pairs/lens_parade.gd`, `scripts/duel/pairs/pea_parade.gd`, `scripts/duel/pairs/pea_art.gd`, `scripts/duel/pairs/stale_light.gd`, `scripts/duel/pairs/late_image.gd`, `scripts/duel/pairs/sundial.gd`, `scripts/duel/pairs/sundial_art.gd`, `scripts/duel/pairs/unique_pairs.gd`, `scripts/duel/pairs/pair_cast.gd`, `tests/film_wave1b.gd`, `tests/pair_wave_kit.gd`, `tests/test_pairs_rainbow.gd`, `tests/test_pairs_dark_adapt.gd`, `tests/test_pairs_fool_plate.gd`, `data/tuning.json`, `data/interactions.json`, `data/pairs.json`

## wave1c (spell review, first wave, team c: Time Crown, Frozen Dead, rolling saw, Pure Edge, Even Current, Material Swap, Fish, Effigy)

Branch `game/spell-wave1c-2026-12-31`. Head: 10845421 (saved work of the cut; small changes to Fish, one number of the ice statue, and the film probe). The last finished commit before it is aa8cb264. Cut from c52ab302. Not merged into the integration branch. On the remote it was seen only inside origin/wip/all-streams ('Never merge this branch').

**Goal.** Build eight pairs by the decisions of the spell review, then the film team_c.mp4. Last order: finish pair by pair, film, report.

### Done and measured

- All eight pairs are built and committed, each with forms, bot rows, numbers, design entry and new tests.
- water+time Time Crown (time_crown.gd, held_air.gd, crown_art.gd): done. Its suite passes. Its take was filmed at 16:08 and the worker looked at it.
- ice+necromancy Frozen Dead (frozen_dead.gd, ice_statue.gd, ice_statue_art.gd, body_print.gd): done in aa8cb264. Its suite passes. After that only the look changed: glass.bend from 0.7 to 0.2.
- metal+blades rolling saw (disc_saw.gd, saw_roll.gd, disc_saw_art.gd): done (d93a1005). Suite passes. Filmed and looked at.
- blades+arcane Pure Edge (pure_edge.gd, held_cut.gd): done. Suite passes. Only its film take was re-staged.
- lightning+arcane Even Current (even_current.gd, bank_lines.gd): done (afb95deb). Suite passes. One of its tests was failing on the base before this work and now passes.
- space+alchemy Material Swap (material_swap.gd, traded_matter.gd): done (7fc5b406). Suite passes. Filmed and looked at.
- beasts+alchemy Fish (fish.gd, fish_wand.gd): the wand becomes a fish and comes back. The new test passes on the head. Two older tests of its suite still fail; see tests_fail_or_not_run.
- blood+illusion Effigy (poppet.gd, blood_doll.gd): done (edb01edc). Suite passes.

### Half done, or found and not mended

- The saved commit 10845421: the fish lasts 2.5 s instead of 2.0 (lab.fish.fish_s), drops downwards at the end, and can be picked up as soon as it lies. This was run at 17:22 UTC and the new test passes. The commit message 'not tested' is too pessimistic for Fish.
- Design text of Fish in data/interactions.json is only half updated: 'risk' says two and a half seconds, but 'result' still says 'Two seconds later' and 'forms' says 'bolt: ... 2 s'.
- Film: a take of every pair exists in the scratchpad. even_current, pure_edge, poppet and frozen_dead were filmed again between 17:12 and 17:21 with new staging, and nobody has looked at them. Their logs show that the staged thing happened: Even Current banks twice and hits the man, the Effigy's shove reaches 6.0 m/s, Pure Edge cuts and slides.
- team_c.mp4 and the eight stills were never made. The cut list was written but never run.

### Seen passing

- On the code of aa8cb264, run finished 16:00 UTC before the commit: test_disc_saw 15, test_frozen_bone_contact 6, test_pairs_even_current 14, test_pairs_frozen_dead 13, test_pairs_material_swap 15, test_pairs_poppet 14. All with 0 failed.
- At 12:02 UTC, on the code saved in b9de695b: test_pairs_time_crown 11, test_pairs_pure_edge 12, test_pairs_frozen_dead 13. All with 0 failed. Time Crown's and Pure Edge's own scripts were not changed by later commits.
- On the head's code (17:22 UTC): test_pairs_fish 12 passed, among them test_the_bitten_wand_is_a_fish_and_comes_back. The suite as a whole is red; see the next field.

### Failing, or never run

- test_pairs_fish.test_all_endings_on_a_moving_toad FAILS: the nova takes no matter off the toad ('blocked_floor'). It failed the same way on the base c52ab302.
- test_pairs_fish.test_other_seat_and_real_ward FAILS: the fish does not reach the other seat. It failed the same way on the base. game/base-red-2026-12-31 commit 23b11076 is about this (the fish cast from the other seat in a lane without a bronze bell).
- Pure suites, last run 11:03 UTC: 536 tests, 1 failed, the old one: test_solid_matter_data.test_alchemy_maps_every_forge_material. Not run since, so the later work on Time Crown, Frozen Dead and Pure Edge is not covered.
- test_pair_bot: no run seen on this branch, not known.
- test_pairs_frozen_dead was not run after the change of glass.bend, which is only a look.
- The full gate was never run on this branch.

### Next steps, in order

- If this machine's scratchpad is gone, film all eight scenes again with the probe film_wave1c (SCENE=time_crown, frozen_dead, disc_saw, pure_edge, even_current, material_swap, fish, poppet), 1280x720, 24 fps. If it is there, look first at the four new takes.
- Judge: does Even Current show both corners and the man? Do the bones in the ice statue read? Is the Effigy's doll still in the picture when the man flies?
- Cut 3 to 4 s of each with its name, join to team_c.mp4, look at a dense sheet, report.
- Make the Fish text in data/interactions.json say 2.5 s everywhere.
- Run the pure suites and test_pair_bot once on the head.
- Join after or together with game/base-red-2026-12-31, then run test_pairs_fish again: both red tests may be cured by it. That is not proven.

### Traps

- fish.gd on this branch no longer calls the sound cue flat_slap. base-red registers that cue (1005f932) and its fish.gd still calls it. Keep this branch's fish.gd.
- true_push.gd is the same file as on wave1a. loose_room.gd is not on this branch, so furniture in flight is not held by the Time Crown. The worker had judged that not feasible in general.
- body_print.gd is shared by Frozen Dead and the Effigy. It changed in aa8cb264; both suites passed with that change.
- Even Current's film take depends on two marble pillars and on the exact place of the wand tip. The probe reads the way twice before firing. Small changes of pose break the picture.
- data/interactions.json, data/pairs.json and data/tuning.json are also changed by wave1a and wave1b.
- The Fish suite was red before this work too. Do not count its two failures as new, and do not call the suite green.

### Temporary files

- Untracked import litter in the worktree: docs/handover/ordered_pairs.csv.import and ordered_pairs.*.translation. Do not commit.
- Only in this machine's scratchpad, lost to the next developer: w1c/film/*.mp4 (the eight takes) and sheets, w1c/*.png stills, draft/ (test logs e1 to e5, shoot.sh, cut.py), w1c_drafts.tgz in keep/.
- tests/film_wave1c.gd, tests/film_wave1c_probe.gd and tests/wave1c_kit.gd are committed helpers, not suites of the gate.

**Key files.** `scripts/duel/pairs/time_crown.gd`, `scripts/duel/pairs/held_air.gd`, `scripts/duel/pairs/crown_art.gd`, `scripts/duel/pairs/clear_matter.gd`, `scripts/duel/pairs/clear_matter.gdshader`, `scripts/duel/pairs/frozen_dead.gd`, `scripts/duel/pairs/ice_statue.gd`, `scripts/duel/pairs/ice_statue_art.gd`, `scripts/duel/pairs/body_print.gd`, `scripts/duel/pairs/disc_saw.gd`, `scripts/duel/pairs/saw_roll.gd`, `scripts/duel/pairs/disc_saw_art.gd`, `scripts/duel/pairs/pure_edge.gd`, `scripts/duel/pairs/held_cut.gd`, `scripts/duel/pairs/arc_edge_art.gd`, `scripts/duel/pairs/even_current.gd`, `scripts/duel/pairs/bank_lines.gd`, `scripts/duel/pairs/material_swap.gd`, `scripts/duel/pairs/traded_matter.gd`, `scripts/duel/pairs/fish.gd`, `scripts/duel/pairs/fish_wand.gd`, `scripts/duel/pairs/poppet.gd`, `scripts/duel/pairs/blood_doll.gd`, `tests/film_wave1c.gd`, `tests/film_wave1c_probe.gd`, `tests/wave1c_kit.gd`, `tests/test_pairs_fish.gd`, `data/tuning.json`, `data/interactions.json`, `data/pairs.json`

## book (spellbook in the off hand in every battle)

Branch `game/spellbook-2027-01-01`. Head: a3ebd0b40139ddeb5ec7d036ee9329b819abb728 (1 Jan 2027, 18:12:29 UTC), 'Work in progress, saved when the usage limit cut the work off: not tested, not finished'. It is the ONLY commit on top of integration 3d04bc38: 46 files, +2011/-734. Working tree clean. Not pushed under its own name; the commit is a parent of origin/wip/all-streams (a safety copy, never merge that branch).

**Goal.** Guy, 1 January 2027: connect the book to the regular game in all kinds of battles. Hold F (left shoulder on a pad): the wizard opens a real book in his empty hand with up to four of his own spells. The wheel leafs. He can draw while it is open. The price: no Ward while he reads. Local, ranked, casual, friends' rooms of 2 to 8, open arena, bots, campaign and bosses, practice ground, School Lab. Guy later said yes to the four favourites too, with a richer look. That part belongs to the other stream, game/favourites-sketch-2027-01-01. This stream keeps input, rules, network, pose, grip and tests.

### Done and measured

- Nothing is finished in the sense of 'all tests green'. What follows is code that is written and was partly measured at 16:43 UTC on an almost identical tree.
- Rules, scripts/ordan/book/off_hand_book.gd (new, 189 lines): one node on every duellist's body. Open or not, and why it was shut. The Ward's button stows it at once and lowering the Ward gives the page back. A blow, push, fall, grip, hold, lost hand, broken arm or the round's end shuts it. Its tests for the Ward and for what shuts it passed at 16:43.
- Input, scripts/ordan/caster_input.gd: read_book() takes F, the left shoulder, the wheel and the D-pad; new signals off_hand, book_key, book_leaf, book_asked. Without a book nearby the keys are left alone. Hold, let go, leaf and put away passed.
- The reader's half, scripts/ordan/book/combat_glance.gd (rewritten): keys, page and leafing on his own screen only. It closes when the spell of the open page is cast. Another spell leaves it open (passed).
- Which pages, scripts/ordan/book/glance_pages.gd, pages(caster): spells named by the player, then the latest cast, then taught symbols as plain Bolts. Never an untaught or banned symbol. Passed. Favourites would be a third source in front, in this one function.
- The book itself, scripts/ordan/book/held_volume.gd (largely rewritten): 3D covers, pages, ink, moving pen, captions fitted to the page, turning leaf, clap shut, a page that flies out, scribbles for everybody else. Stills exist for graveyard (right-hander) and lake (left-hander) at 1280x720. They show readable pages beside the body, clear of the rival. In those pictures the book reads smaller after F is let go.
- Installed in: scripts/duel/duel_match.gd (_duellists), scripts/duel/open_arena.gd (new body), scripts/creatures/creature_director.gd (campaign and bosses), scripts/ordan/spell_practice.gd, scripts/ordan/book/spell_lab.gd. Tests for a room of two, a friends' room of four, the open arena and a boss room passed.
- Arm pose, scripts/ordan/wizard.gd (drive_input reads meta ord_book) and book.arm_mark in data/tuning.json. scripts/duel/hat_gesture.gd: no hat straightening while the book is open.
- Network, protocol 17: one more input op, DuelCommands.BOOK, as (BOOK, 1 or 0, 0), at the end of the enum; "book": true in a fighter's pose only while open; the page is never sent. Files: scripts/duel/duel_commands.gd, duel_pose.gd, duel_pair.gd, duel_arenas.gd. scripts/contracts is not touched.
- Recorded matches: scripts/duel/replay_archive.gd stores one flag bit per seat and scripts/duel/replay_stage.gd draws the open book. No test of this was seen.
- The hint: scripts/creatures/trial_guide.gd and book_after (2) in data/creatures/trial_guidance.json. Told once, in chapter 1, after two drawings in a row came to nothing. Passed. F is also named in the practice court's key line and on the campaign's page of keys (scripts/creatures/trial_view.gd).
- Languages: 13 new lines in i18n/catalog.json and in the 15 translation files. The test that every line fits the page in every language passed; 135 of 14336 spell names are shortened.
- Docs: docs/tech/spellbook.md (one page), and one line changed in docs/handover/00_START.md.
- The old trial tests/offhand_book.gd is removed; tests/film_book.gd (new) replaces it.

### Half done, or found and not mended

- Three failing tests were edited after the 16:43 run and never run again: see tests_fail_or_not_run.
- A new test, test_opening_it_costs_less_than_a_frame, was written and never run.
- Edits to held_volume.gd after the 16:43 suite run: an ornament taken off the spine or boards, and for a spell of one symbol the finishing words moved to the middle of the second page. The lake pictures show the second edit working. The suite has not run on them.
- The film book_in_battle.mp4 does not exist. Its scene is written (tests/film_book.gd, _battle()) and was never run.
- Of the lead's wishes at 16:22 these are not built, seen in the code and the pictures: ONE red start dot on the first symbol only; a faint link from the first to the second symbol and an ending arrow that begins where the last symbol ends; palm under the spine with a thumb on the page (today a strap at the book's corner goes to the hand); no red bookmark in the gutter (it is still in _spine_cells); the cover in the academy book's red-brown with thin gold (today dark purple with thick gold corners).
- The lead wanted an empty book not to say 'No spells' to a beginner. Taught symbols now fill the pages, but with nothing taught the page still says 'No spells yet'.
- Ink and cover drawing are in separate functions, as the lead asked, so that the new look (scripts/ordan/book/book_look.gd on the favourites branch) can replace them. The two branches are not joined.
- The pictures at Low quality, in other languages and of the courtyard are not complete. The probe has switches for them: low, lang=xx, left.

### Seen passing

- Only one suite was ever run on this work: test_combat_glance, log of 16:43 UTC, 11 passed and 3 failed. It ran on an uncommitted tree close to the head, before the later edits named in half_done.
- Passed there: test_hold_let_go_leaf_and_put_away, test_the_ward_takes_the_hand_at_once_and_gives_the_page_back, test_another_spell_leaves_it_open, test_what_shuts_it_and_loses_the_page, test_which_pages, test_every_line_fits_the_page_in_every_language, test_a_guest_reads_in_a_room_of_two, test_a_friends_room_of_four, test_a_new_body_in_the_open_arena_has_its_own, test_a_boss_room, test_he_is_told_once_and_only_in_the_first_chapter.
- Opening time measured in the picture probe on a software renderer: 9.2 and 10.7 ms in the courtyard, 11.0 ms on the lake, 22.9 ms in the graveyard. The limit is 16 ms, so the graveyard value is over it. Whether that is the busy machine is not known.

### Failing, or never run

- test_combat_glance.test_drawing_with_it_open_is_the_same_drawing: FAILED at 16:43 because the test asked RecognitionResult for 'confidence', which does not exist. Changed to 'accuracy' (it exists). Not run again. So 'drawing with the book open is exactly the same' is NOT proven.
- test_combat_glance.test_a_jump_and_a_dash_keep_it: FAILED at 16:43: 'his own leap shuts nothing (blow)'. Something counted as a blow shut the book after a dash and a leap. Cause not known. The test now prints what struck him and checks the dash apart. Not run again. This may be a real fault in the game.
- test_combat_glance.test_a_duel_without_it_is_the_duel_it_was: FAILED at 16:43. Round log, lost voxels and mana were equal; the two bodies were not (wizard 0 by about 0.00003 m, the bot by about 0.5 m after 7.5 s). The test was then rewritten: three duels, two without the book and one with it shut; it now demands equal log, voxels, mana and focus and only PRINTS the body differences. Not run. Whether the book changes the duel, or two equal duels already differ, is not known.
- test_combat_glance.test_opening_it_costs_less_than_a_frame: new, never run.
- test_hat_gesture and test_held_guide were planned after it and were not run. No network, pose, replay, creature, trial guide, practice, compile or language suite was run. No pure suites, no gate.
- No real pair of two machines was run. The room tests pass packets inside one process.
- The head commit itself has never been run as a whole.

### Next steps, in order

- Import, then run: <godot> --headless --fixed-fps 120 --path . -- --test test_combat_glance. Read the lines '   struck:' (what shuts the book after a dash or leap), '   body 0/1:' (do two duels without the book differ as much as with it) and '   opened with' (milliseconds).
- Mend the leap. If his own landing counts as a blow in _blow() of off_hand_book.gd, decide what may shut the book.
- If the body differences without the book are zero and with it are not, the book disturbs the duel and that must be found: ranked and replays need the same duel for the same seed. If they differ without it too, write that down and keep the rewritten test.
- Then run the neighbours: test_hat_gesture, test_held_guide, test_duel_pose, test_duel_loopback, test_duel_world, test_duel_ward, the replay suites, the trial guide and trial view suites, spell practice, test_compile, and the pure suites. Commit in small steps.
- Look at the graveyard's 22.9 ms. _prepare() in combat_glance.gd should have built and drawn everything beforehand.
- Merge game/favourites-sketch-2027-01-01 (a trial merge shows no conflicts in text), then put its look and the four ribbons into the hand's book: pages() in glance_pages.gd for the choice, held_volume.gd for the drawing. That branch's head is an untested work in progress too. Build in the lead's five wishes listed in half_done.
- Check Low quality, the longest language on the page, running and jumping, and a left-hander. Then film: -- --probe film_book battle (1280x720, 24 frames a second, 15 to 25 s).

### Traps

- VERSION in scripts/duel/duel_arenas.gd is 17 here. After all joins it must be higher than every branch. DuelCommands.BOOK is the last number of the input enum and _valid() checks 'e.x > BOOK': another branch that adds an input op will clash silently in number.
- Run the book's tests before you change looks. It is one big commit and no part of it has been accepted.
- docs/tech/spellbook.md and the line in docs/handover/00_START.md describe the book as connected to every kind of battle. Read that as the plan: the tests are not green.
- The weakened duel test no longer fails when the bodies differ. Read its printed numbers.
- Which page a player reads must never be sent to others. They see covers and scribbles.
- scripts/ordan/book/held_volume.gd turns the pages to the reader's own camera. Everyone else sees another orientation, so check both views.
- F means 'use' in the academy's halls. The book takes F only where a QuickBook is attached.
- On a guest's machine his own key is believed for book.confirm_s (0.6 s) before the host's word settles it.
- The lead's earlier sentence 'favourites only after Guy says yes' is out of date: Guy said yes at 16:44 and 16:52 UTC and asked for a better look.
- Pictures on a machine without a graphics card take seconds per frame. film_book.gd switches the 3D world off between shots.

### Temporary files

- None are in git. On the old machine only, under /tmp/claude-0/s/000975821764/scratchpad/book: t/test_combat_glance.log (the only suite log), grave/, ice/, yard/ (stills; yard has only 4), g1.jpg, g2.jpg, s1.jpg, grave.log, ice.log, yard.log, suite.sh, look.sh, film.sh, first.sh, home.* folders.
- Pictures of the favourites that Guy approved: /tmp/claude-0/s/000975821764/scratchpad/out/book/fav_*.png. They belong to the other stream.

**Key files.** `docs/tech/spellbook.md`, `scripts/ordan/book/off_hand_book.gd`, `scripts/ordan/book/combat_glance.gd`, `scripts/ordan/book/glance_pages.gd`, `scripts/ordan/book/held_volume.gd`, `scripts/ordan/caster_input.gd`, `scripts/ordan/wizard.gd`, `scripts/duel/duel_match.gd`, `scripts/duel/duel_commands.gd`, `scripts/duel/duel_pose.gd`, `scripts/duel/duel_pair.gd`, `scripts/duel/duel_arenas.gd`, `scripts/duel/open_arena.gd`, `scripts/duel/replay_archive.gd`, `scripts/duel/replay_stage.gd`, `scripts/creatures/creature_director.gd`, `scripts/creatures/trial_guide.gd`, `data/tuning.json`, `data/creatures/trial_guidance.json`, `i18n/catalog.json`, `tests/test_combat_glance.gd`, `tests/film_book.gd`

## look (richer look for the spellbook and the four favourite ribbons, then building the choosing)

Branch `game/favourites-sketch-2027-01-01`. Head: e1a67ce1 ("Work in progress, saved when the usage limit cut the work off: not tested, not finished"). Worktree clean. Last commit before it: 724fac58. Branched from 3d04bc38. On origin I found the commit only as an ancestor of wip/all-streams (safety copy, "Never merge this branch"), not under its own branch name. To get it: git branch game/favourites-sketch-2027-01-01 e1a67ce1

**Goal.** The owner saw pictures of four favourite spells as coloured ribbons in the spellbook and said: "yes, but improve the look". First make both books (the academy's big book and the small book in the off hand) look like one precious old wizard's book: leather, brass, real paper, silk ribbons, ink that glimmers in drawing order, wax and brass buttons. Then judge it with two critics, build the choosing of four favourites for real, check it, repair it. What he approved must stay: four coloured ribbons out of the left edge with the spell's symbols, chosen spells first in the list, a small ribbon on the spell's page to put in or take out, the question which of the four comes out for a fifth, the open book in the left hand with one big symbol on each leaf.

### Done and measured

- Commits 3bda1e03, 873d1959, 724fac58: the SKETCH behind the pictures the owner approved (tests/favourites_sketch.gd, tests/fav_book_page.gd, tests/fav_book_hand.gd). It is a probe only. Nothing is installed in the game.
- Textures are baked and committed in e1a67ce1: 13 webp pictures with .import files under art/book/ (about 0.8 MB on disk): open_book, hand_book, hand_back, astrolabe, silk, ink, wash, brush, rule, seal, slit, focus, three buttons. Their generator is tools/bake_book_look.py (needs numpy, scipy, Pillow). The generator ran without error for them. An import of the worktree ended rc=0, errs=0 at about 17:00 UTC, before book_model.gd and solid.gdshader were written.
- The worker looked at the textures on two flat sheets made with Pillow, not by the engine, and said paper, leather and brass are where he wants them. I looked too: dark red pebbled leather with a gold tooled border, brass corners and clasp, warm stained paper with a dark gutter and a stack of page edges, an engraved brass astrolabe ring with the symbols on it, brass plate, teal leather tab, paper slip, red wax seal, stitched slit. Clearly richer than the old flat book. No text, ribbon or ink is on those sheets.

### Half done, or found and not mended

- EVERYTHING BELOW IS WRITTEN AND COMMITTED, BUT HAS NEVER RUN. The only engine run of the new look (about 17:09 UTC) failed to compile. No ribbon, ink, button or page in the new look has ever been seen.
- scripts/ordan/book/book_look.gd (the shared look: ink, silk ribbon, button skins, colours). It does NOT compile: its inner 'class Skin' hides Godot's native class Skin. This is still so at HEAD.
- scripts/ordan/book/book_view.gd (the REAL academy book, opened by scripts/ordan/hub/hub_ui.gd) is rewritten to use book_look.gd: painted book instead of rectangles, leather tabs over the head, list rows as entries, astrolabe, wash, wax seal, running light. Because book_look.gd does not compile, the real spellbook cannot load at this head. Do not merge this head.
- scripts/ordan/book/ribbon_view.gd (the book with four ribbons: put in, take out, a fifth asks, swap). Its own header says NOT INSTALLED YET. Missing: saving the favourites, the 16 languages of its texts (SAYS is plain English), order of the four by drag or key. hub_ui.gd still opens book_view.gd.
- scripts/ordan/book/book_model.gd (the hand's book in 3D in the same look: one start bead, a faint dotted link to the second sign, red arrow from the line's end, silk ribbons, no red bookmark). Written at 17:01, never run. It has no hand. It is not connected to held_volume.gd. Its .uid file is missing, and so is the one of art/shaders/book/solid.gdshader.
- art/shaders/book/ (stroke, ink, silk and solid shaders): written, never seen on a screen.
- tests/book_look.gd (probe with modes stills, words, film, cost, plain, model): written, never ran to a real picture.
- Repairs of the old sketch in the same commit, by another worker who was also cut off: fav_book_hand.gd got a drawn grip hand, one red dot, an arrow from the last sign's end and no red bookmark; favourites_sketch.gd got the same stroke and ending direction in both books and a 'Put a ribbon in' still; fav_book_page.gd got the line 'Ribbons open with F in battle. Other spells still work.'. The hand and battle parts ran at 17:08 to 17:14. fav_book_page.gd no longer compiles: it uses PAPER (lines 54 and 154) and _star() (line 117), which the new book_view.gd removed.
- PICTURES THAT EXIST (scratchpad only, not in git): no look_* file was ever made. out/book/fav_choose.png, fav_choose_put.png, fav_choose_fifth.png (17:00) show the OLD flat book with the repaired words: beige page, boxed rows, flat bars as ribbons, red bookmark at the top, thin ring with ticks. fav_battle.png, fav_battle_1280.png (16:16) and fav_strip.png (16:06) are still from before the repair: two red dots, a red bookmark in the gutter, a loose arrow, a lantern behind the top ribbon. Newer raw frames in the scratchpad folder bk (17:08 to 17:14, bell market) show the repaired old-style hand book: one red dot, arrow from the line's end, no bookmark, four fingers behind the cover from outside. They were not copied to out/book and no new strip was put together.
- CRITIC (sketch:check), NOT YET MENDED OR NOT YET SEEN. (1) Grip, should_fix: better in the sketch but not good. From behind only a small thumb or finger shows at the lower edge of the spine, and the arm pose is borrowed from 'straighten the hat'. book_model.gd has no hand at all.
- CRITIC (2) Link from first to second sign, should_fix: the sketch has one dot and an arrow but no link. The dotted link exists only in book_model.gd, never run.
- CRITIC (3) The two books do not look like one book, note: mended only in code that has never run. The sketch's hand book is still plum with thick yellow corners.
- CRITIC (4) Old red bookmark on the academy page, note: still in the delivered pictures. The new _paint() has no bookmark. Not seen.
- CRITIC (5) Crowded head of the left page, note: the new code moves Ink scrolls, Achievements and Academy seal to tabs and drops a line. Not seen.
- CRITIC (6) The compass star touches the letters of the 'Bolt / Ray' line, note: the new layout moves both. Not seen.
- CRITIC (7) The signs on the battle ribbons are at the limit at 960 wide and the ribbons stand edge to edge, note: not mended. The critic's remedy: signs only on the open ribbon.
- CRITIC (8) The book while running or being hit could not be judged, note: still not done.
- CRITIC, mended in the sketch and visible in newer frames: the 'Put a ribbon in' still, words that say what the ribbons are for, the same stroke and direction in both books, one red dot only, arrow from the line's end, no bookmark in the hand's gutter, outside views. In the new look each of these must be looked at again.

### Seen passing

- No test suite was run for this stream on any code, as far as the saved steps show.
- Only checks inside the SKETCH probe tests/favourites_sketch.gd, about 17:12 to 17:14 UTC, on the sketch files now in e1a67ce1: 'drawn from the open page: the spell is on the wand, the book still open' ok; 'the rival holds a charged spell' ok; 'the book is open in his hand' ok. In the same runs fav_book_page.gd failed to compile, so the choosing part did not run there. These say nothing about the new look.

### Failing, or never run

- FAILS: probe book_look (stills), about 17:09 UTC, on the code now in e1a67ce1. First cause: 'Parse Error: Class "Skin" hides a native class' in scripts/ordan/book/book_look.gd. Follow-on errors: book_view.gd and ribbon_view.gd cannot be resolved. Separate cause: PAPER and _star() missing in tests/fav_book_page.gd. The pictures it saved are empty.
- NOT RUN: the second probe run (mode model) was stopped while waiting in the queue.
- NOT RUN after book_view.gd was rewritten, and it cannot load now: test_book_flow, test_grimoire, test_ending_help, test_academy_awards, test_ink_scrolls, test_scroll_duel, test_rank_scrolls, test_rival_ink (all use book_view.gd). scripts/qa/screen_evidence.gd and tests/film_pairs.gd use it too.
- NOT RUN: test_compile, the localisation suites, test_combat_glance, test_glance, test_pairs_glance on this branch.
- NOT MEASURED: script time per frame of the open book (limit 2 ms), the hitch at first opening, German and Russian text in the new layout, reading at 1280x720 and 960 wide.
- NO SUITE EXISTS yet for choosing favourites, and nothing new is registered in tests/GATE.txt.

### Next steps, in order

- 1. FIRST STEP: make it compile. In scripts/ordan/book/book_look.gd rename 'class Skin' (for example to PlateBox) and its uses (return type of skin(), Skin.new()). Then mend tests/fav_book_page.gd (PAPER, _star), or take tests/book_look.gd off it: book_look.gd preloads tests/favourites_sketch.gd, which depends on that page. Import, commit the two missing .uid files (book_model.gd, solid.gdshader), run test_compile.
- 2. Render for the first time: <godot> --path . --resolution 1920x1080 --audio-driver Dummy -- --probe book_look with SHOT_DIR=<folder> set, under xvfb-run with VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json. Modes after the probe's name: none (stills choose, full, fifth), words (German, Russian), plain (filter, scrolls, awards, primer), model (the hand's book alone), cost, film.
- 3. STAGE LOOK, by the brief. At least four rounds: render, look at full size AND at 960 wide, beside the old picture and the best book interfaces you know, name the three weakest things, mend, again. Wanted: leather with grain, worn corners, gilded border, metal corners and clasp; page edges as a stack; paper with fibres, darker rims, a soft curve to the spine; never so busy that text suffers. Silk ribbons with weave, fold, shadow, swallow tail that sways a little, stitched edge, embroidered symbols, the chosen one lit. Putting one in: it slides out of the spine with a little swing; with reduced motion it is just there. An empty place is a thin stitched slit.
- STAGE LOOK, continued. Ink whose width breathes, with a little glow of the school's colour, in an engraved astrolabe, and a light that runs along it in drawing order. List rows like written entries with a small painted vignette. Buttons as seals, tabs or brass plates, plainly clickable, with hover, focus (pad and keyboard) and disabled states. Head of the left page thinned out. German and Russian must fit. Under 2 ms script time a frame for the open book, textures made once. Everything drawn by the engine or by textures made with code; no image generators, no downloaded art.
- STAGE LOOK, the hand's book: same leather, paper, ink and ribbons; symbols as large and clear as now; ONE red start dot, on the first symbol only; a faint link to the second symbol; the ending's arrow begins where the line ends and points as on the academy's page; no red bookmark; palm under the spine, a thumb on the page, fingers behind the cover. In this stage do not edit held_volume.gd, combat_glance.gd or glance_pages.gd: the book stream (branch game/spellbook-2027-01-01) owns them.
- 4. Deliver 1920x1080 stills: look_choose.png (two of four ribbons in, a spell's page without one: 'Put a ribbon in'), look_full.png (four in), look_fifth.png, look_battle.png (the game's own camera, real courtyard or market), look_battle_close.png (hand and book close, so the grip is seen), and look_ribbon.mp4 (5 to 8 s: the mouse goes to the small ribbon, it slides in, sways, the ink glimmers). Keep the old pictures. Commit.
- 5. STAGE JUDGES: two critics who did not make it look at each picture at full size and at 960 wide beside the old one, and change nothing. ART: clearly richer and more beautiful, or only noisier? Are leather, silk, paper, ink, brass believable? Light from one side? Depth? One hand for both books? Does it fit a stylised voxel game with painted light? Name the three weakest spots and what to do. USE: in three seconds, what is chosen, how, what are the ribbons for; every text readable at 1280x720; contrast; what is clickable; focus with a pad; clutter; the symbol in battle at a glance; does the book look held; do dot, link and arrow teach one continuous line; nothing cut or overlapping, in German and Russian too. must_fix is what the owner would reject or misread. Then repair, render the same pictures and the film again to the same names, commit, and say what was not taken and why.
- 6. STAGE BUILD, in the academy's book on this branch. (a) book_view.gd uses the new look on every page: spells, primer, ink scrolls, seals and medals, details, lab, rename. Nothing it can do today is lost; mouse, keyboard and pad.
- STAGE BUILD (b) Four favourites: put in, take out, a fifth asks which one leaves, order of the four by drag or by a simple key. Kept in the player's profile the way scripts/ordan/book/grimoire.gd keeps the book. An old save without them loads. A favourite whose spell vanished or whose symbol was redrawn is handled. Never more than four, never a spell he has not discovered.
- STAGE BUILD (c) One function gives the hand's book its pages: favourites first, in their order; then today's filling (spells he named, then the most recent); then the taught symbols for a beginner. Write it beside scripts/ordan/book/glance_pages.gd as grimoire's function and say which one line the book stream needs. If game/spellbook-2027-01-01 is finished, merge it into this branch, connect it, put ribbons and the new look on held_volume.gd too, and repeat its suites.
- STAGE BUILD (d) The book opens with the same key in the friends' waiting room, if that is cheap; otherwise say so. (e) All new words in the 16 languages, no Hebrew; 'Battle ribbons' says in a few words what they are for (hold F in battle). (f) Favourites are never a limit: every other known symbol works. Ranked, exams and the round log do not change.
- STAGE BUILD, tests: a suite with real clicks, keys and pad events, save and load, the fifth, four chosen in a fresh profile; register it in the gate. Run the book's existing suites and the localisation suites. Film favourites.mp4 (1600x900, 15 to 20 s, with sound): in the academy he opens the book, puts two ribbons in, a fifth asks; cut to a battle where F opens the same book with the same ribbons and he casts from it. The battle part only if the hand's book is connected; else leave it out and say so. Commit in small steps.
- 7. STAGE CHECK: an independent checker on its own copy tries to refute the report: old and damaged saves; a favourite whose spell is gone; the fifth with pad only; rename, lab, scrolls, seals, filter and page turning still work and look right; every string in the 16 languages, the longest on the page; cost per frame of the open book; the hitch at first opening; both books show the same four in the same order; nothing in ranked changes. Real key, mouse and pad events; look at the pictures. Then STAGE REPAIR: verify each finding, must_fix first, run the touched suites, film again only if what is seen changed, commit.

### Traps

- At this head the real spellbook does not load (the parse error in book_look.gd reaches book_view.gd, which hub_ui.gd opens). Mend that before any merge.
- Two workers wrote in this one worktree. Commit e1a67ce1 mixes the new look (art/book, art/shaders/book, scripts/ordan/book, tools/bake_book_look.py, tests/book_look.gd) with sketch repairs (tests/fav_*.gd, tests/favourites_sketch.gd).
- The book stream's branch game/spellbook-2027-01-01 (head a3ebd0b4, also a cut-off work-in-progress commit) rewrites held_volume.gd, combat_glance.gd and glance_pages.gd. tests/fav_book_hand.gd extends held_volume.gd and overrides its inner parts: expect it to break at the merge.
- The sketch hides the real hand and draws another one (tests/fav_book_hand.gd, _hold). It is a picture trick. The real build needs its own reading pose and grip, which the book stream owns.
- PLATE in book_look.gd must stay equal to REGION in tools/bake_book_look.py. The limit of 64 corners stands in book_look.gd (CORNERS) and in art/shaders/book/stroke.gdshaderinc.
- TAIL, the direction of the endings, stands in two places: tests/fav_book_hand.gd and scripts/ordan/book/book_model.gd. Both books must point the same way.
- The sketch and the new probe fill the book with made-up strokes (canonical start, same tail). A real player's page shows his own stroke, which may start or flick otherwise. Not solved.
- ribbon_view.gd finds the 'Field notes' label by its text and replaces it. Check it in other languages and with a school filter on.
- The owner judges pictures himself, likes depth and texture, dislikes clutter and plain things. Show him no picture that you have not looked at in full size.
- Pictures, queue scripts and run helpers live only in the old machine's scratchpad. Nothing under out/book is in git. The new developer must render again.

### Temporary files

- tests/favourites_sketch.gd, tests/fav_book_page.gd, tests/fav_book_hand.gd with .uid files: the sketch. Remove once the real choosing is built and tests/book_look.gd no longer needs them (it uses the sketch's spell lists and its TAIL).
- tests/book_look.gd with .uid: picture probe with trial German and Russian words. Useful until the look is judged; the real words belong in i18n.
- The separate preview class scripts/ordan/book/ribbon_view.gd is meant to be installed or folded into book_view.gd in the build stage.
- Scratchpad only, not in git: /tmp/claude-0/s/000975821764/scratchpad/bk/, /tmp/claude-0/s/000975821764/scratchpad/bklook/, /tmp/claude-0/s/000975821764/scratchpad/out/book/fav_*.png

**Key files.** `scripts/ordan/book/book_look.gd`, `scripts/ordan/book/book_view.gd`, `scripts/ordan/book/ribbon_view.gd`, `scripts/ordan/book/book_model.gd`, `scripts/ordan/book/grimoire.gd`, `scripts/ordan/book/glance_pages.gd`, `scripts/ordan/book/held_volume.gd`, `scripts/ordan/book/combat_glance.gd`, `scripts/ordan/hub/hub_ui.gd`, `art/book/`, `art/shaders/book/`, `tools/bake_book_look.py`, `tests/book_look.gd`, `tests/favourites_sketch.gd`, `tests/fav_book_page.gd`, `tests/fav_book_hand.gd`, `tests/test_book_flow.gd`, `tests/test_grimoire.gd`, `tests/GATE.txt`

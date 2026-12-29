# AQ live sound

Base `47cefe818c2b81a7fc1799c137e0c78fb7c42a8d`. Godot 4.7.2.stable.official.ed1daf0bf on Linux Cloud. From the imported project root, use a fresh directory per invocation.

```sh
root=$(mktemp -d)
export HOME="$root" XDG_DATA_HOME="$root" XDG_CONFIG_HOME="$root" XDG_CACHE_HOME="$root" APPDATA="$root" LOCALAPPDATA="$root"
time godot --headless --single-threaded-scene --fixed-fps 120 --path . --log-file "$root/engine.log" -- --probe aq_live_sound >"$root/log" 2>&1
rc=$?
grep -E '^AQ_TOTAL|ERROR|WARNING|errors=\["' "$root/log"
echo "exit $rc"
```

Set `export ONLY=pinweight` before running for just its six cases. Each AQ line retains JSON evidence and a list of failures. A failed case, script error or empty selection gives a nonzero exit.

## Evidence

The probe inherits the AP live sound checks unchanged. Each seeded room uses controller strokes, recognition, manual payment and the ordered cast event. Moving alchemy toads use campaign draw_then_aim and a matching trial ID. Duel lanes are 5 m, or 10.5 m for Size-first Ward Bolts to grow. A Bolt needs a moving piece belonging to that cast. A Ray needs the same paid event and playing SFX loop for 48 ticks (400 ms), drain, contact during hold, a falling envelope and a stopped voice.

The one-second window checks bank stream identity on playing SFX players, lead and form order, delayed payload, accepted limb hits, voxel loss, capped spending and receiver-specific impact audio. A raised Ward must take one strike, crack audibly on a live player and prevent body damage, control and impact audio. AP also requires a blocked receiver for Ray. Headless checks establish playback state only. There was no listening test.

| Order | Additional evidence |
| --- | --- |
| balloon | Owned expansion, increased mass and torso rise |
| pinweight | Lodged slug, minimum scale, mass loss and release of the held press |
| wrench | One bounded pull on real armor in the Bolt duel. Bare Ray requires two paid impacts per exposed target |
| wand_scale | Facing gaze, heavier longer wand or reduced creature jaw, sustained focus on Ray |
| scale_vertigo | After audio sampling, the rival draws a paid Rune. Compare actual placement to the intended lock and configured shortening. A toad has no placement hand |
| sundial | A yard lamp allows a real ground projection. Check shadow geometry and the corresponding size and mass change |

## Pinweight failures retained

- **Bolt vs Ward** fails `live crack`. One 0.8 kg slug at 18.5 m/s gave 14.8 N·s, below the 18 N·s start of the cost ramp. The pane paid 25 and stayed at 75/100, stage 0. DuelWard._restage uses strict less-than at 75%. Silence is expected at this boundary. This case cannot establish crack playback or prove a missing sample.
- **Ray vs Ward** fails `Ward cost`. Three slugs launched. Two distinct physical contacts billed 25 each (100 → 75 → 50), stage 1 played the crack, and the third went to GONE with zero contacts at release. The pane intercepts the slugs before the normal pair block path. No blocked entry was observed. Pinweight._feeding continues while struck is empty. This conflicts with AP's single-strike and blocked-target expectations. Whether repeated charges are intended for this form needs a gameplay decision. There was no duplicate bill for the same slug.

## Runs

Initial headless import took 20.760 s. The AP roster baseline took 106.268 s and the first instrumented run took 107.392 s. Both exited 1 with the same two failed cases (34/36). The latter also flagged three launches versus two contacts. The final probe tracks individual flights, requiring any unspent Ward rivet to be retired without contact and every pane contact to match a strike. The original AP assertions remain active. Reimport took 16.485 s.

Final run took **108.372 s**, exit 1, **34/36**. Duel 12/12, moving trial 12/12, Ward 10/12. Pinweight passed 4/6 and the other five orders each passed 6/6. No script errors or warnings.

- All 36 paid releases had the ordered three cues (108 playbacks). All 18 Ray loops faded at tick 49 and stopped at 59. All 18 Bolts had a single flight and no loop.
- 24 exposed cases had cell loss, with 26 accepted hits and 26 matching impact playbacks. Control windows were observed in 19 cases. The two rival Rune ranges fell from 6.26 to 4.01 m and 6.25 to 4.00 m.
- 12/12 Ward cases preserved the body without phantom impact audio. 13 strikes and 11 first-crack playbacks were observed across those cases.

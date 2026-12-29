# Ordan AP full validation

Base `fe73910364d5eeb4f9692b27783c384c2349ba98` on isolated Codex Cloud Linux with Godot 4.7.2 and fresh save data.

Import exited 0 and parse passed. The full `run_tests.sh` run uses 45 sequential physics chunks, one worker, fixed 120 FPS and the default limits and log checks.

Last verified snapshot before the Cloud lease expired, during chunk 30. There were 28 of 45 summaries, leaving 17 unconfirmed. Chunk 26 stopped reporting during `test_pair_beasts` after `test_small` and had no summary. The wrapper continued into chunk 27.

| Coverage | Recorded | Remaining |
| --- | ---: | ---: |
| Complete listed suites | 482 / 765 | 283 |
| Unique method results | 2,623 / 5,036 | 2,413 |

2,608 passed and 15 failed. The physics gate already has failures. Final wrapper status and logic results are unverified. Check retained logs before resuming.

- `test_ordan_runes.test_push_grows_with_size` recorded 62, 61 and 59 lost leg voxels for small, medium and great blades.
- Two `test_spell_look_wired` methods failed with a freed beam passed to `SoundDirector._beam_tip` (110 script errors).
- One failure each in `test_school_picker`, `test_storm_boss`, `test_school_floor` and `test_scroll_duel`.
- Six `test_wind_machine` methods failed the original paid lab carrier check. Two `test_ring_finish` methods failed on boot and arm targeting.

AP attribution remains open pending targeted comparisons with AO `9a084a7b`. No test or gameplay changes.

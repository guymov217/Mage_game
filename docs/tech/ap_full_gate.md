# Ordan AP full validation

Base `fe73910364d5eeb4f9692b27783c384c2349ba98` on isolated Codex Cloud Linux with Godot 4.7.2 and fresh save data.

Import exited 0 and parse passed. The full `run_tests.sh` run uses 45 sequential physics chunks, one worker, fixed 120 FPS and the default limits and log checks.

At the start of chunk 13, 12 of 45 chunks and 205 of 765 suites were complete. Of 5,036 unique methods, 1,232 passed and three failed. Remaining work includes 33 chunks, 560 suites, 3,801 methods, final gate checks and logic.

- `test_ordan_runes.test_push_grows_with_size` recorded 62, 61 and 59 lost leg voxels for small, medium and great blades.
- Two `test_spell_look_wired` methods failed with a freed beam passed to `SoundDirector._beam_tip` (110 script errors).

Attribution pending targeted replay.

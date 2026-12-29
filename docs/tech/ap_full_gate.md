# Ordan AP full validation

Base `fe73910364d5eeb4f9692b27783c384c2349ba98` on isolated Codex Cloud Linux with Godot 4.7.2 and fresh save data.

Import exited 0 and parse passed. The full `run_tests.sh` run uses 45 sequential physics chunks, one worker, fixed 120 FPS and the default limits and log checks.

After chunk 1 of 45, 17 of 765 listed suites were complete and 115 of 5,036 unique methods passed. Remaining work includes 44 chunks, 748 suites, 4,921 methods, final gate checks and the logic run. No failures or script errors appeared in the first chunk.

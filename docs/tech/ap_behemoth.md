# Behemoth stomp immunity

On 09df1aa8, _topple marked a victim before RuneTrap.claim_control could reject the attempt. Record the victim only after a successful claim. All guard, immunity and damage checks remain in place.

The regression draws and pays for Raise, consumes one bone and observes the same walker through three accepted stomps. It starts protection with RuneTrap.claim_control and repositions the rival between contacts. The first immunity expired at 4.308 s on the game clock. Stomps landed at 3.317, 4.542 and 7.033 s in both runs. The third landed after renewed immunity expired.

Godot 4.7.2 (ed1daf0bf), 120 Hz, one worker. Run with `GODOT=/usr/local/bin/godot sh tools/gate.sh test_pairs_behemoth,test_pairs_bone_porter`.

| Run | Behemoth passed | Bone Porter passed | Toppling stomp | Regression | Wall time |
| --- | --- | --- | --- | --- | --- |
| Before | 9/10 | 9/9 | none | 3.078 s | 126.368 s |
| After | 10/10 | 9/9 | second only | 3.268 s | 132.587 s |

The three failed assertions before the fix belonged to the one new test. Both suites were already registered. GATE.min rises from 5025 to 5026.

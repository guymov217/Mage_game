# Shards that stay in a wizard

Fire + Necromancy (Pyre) keeps the original walking fuse, swept flight,
gravity, heat, impact budget and two-fragment limit per target. A chip
carries its remaining bone into the limb it struck. Once knocked loose,
the cold bone can be used like other loose bone. Water can quench the fuse
and Life can remove the walker before it bursts.

Sound + Ice (Splinter) puts the teeth of the broken frost shell in the
parts hit on the second beat. A maximum of three distinct sites per
opponent per cast can receive ice. Fire can still remove the shell
before it breaks. The ice uses the ordinary material timer.

## Reuse for future pairs

For a physical chip whose pair already pays for a HitEvent, call
`court.solid.after_strike(h, part, options)` immediately after queuing
the successful blow. Supply a physical material, cast ID, caster, school,
form, size, mass, thickness and voxel drawing. The leading point faces
local negative Z. The original blow owns all damage, heat and impulse.
Use the ordinary SolidPieces flight path for projectiles that already
use it.

The receipt lives on the specific queued hit. Only a confirmed hit on
the original wizard part may lodge the piece. Merged-away, blocked,
friendly and empty contacts leave no pin. The same local point and
direction are transformed back at settlement. The post-impact voxel
check rejects hollow collider corners. Native lodging applies the limits
on protruding length and piece counts, follows the interpolated limb,
and handles severing, knock-out, melting, loose flight and removal.
The spent piece cannot deal a second blow. Cosmetic sparks and the
separate creature damage path are outside this change.

## Verification

- `test_pairs_pyre` follows the paid walker through detonation, checks
  the local transform on a moving limb and compares both the contact
  budget and the solid blow ledger through a knock and fall. A separate
  fixture starts fragments in flight after a paid Raise to isolate a
  real wall and a raised Ward.
- `test_splinter` observes actual ice hits after a paid Burst, moves
  the target and checks the receiving parts, cap, Ward and melt cases.
- Also run `test_solid_matter`, `test_bone_slots`, `test_firewood`
  and `test_pairs_emberhold`.
- To repeat the two close shots, set `PAIR_SCENE=remains`,
  `PAIR_DETAIL=shards` and `PAIR=fire+necromancy,sound+ice` for
  `--probe film_pairs`. Both takes require a clean paid drawing and
  an actual SolidPieces attachment to the opposing wizard. The optional
  close camera follows the same piece after contact.

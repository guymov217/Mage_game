# Necromancy in motion

The short tell is the pose. The jaw follows the wind-up, the feet follow distance travelled and the striking hand follows the same state as the hit. The skeleton is a visual layer over the existing physical actor. The poses never move a collider, buy an extra strike or extend a hold. A held single shows a skull and a repeated star adds a crown. The hand at single impact curls inward, while the double brings the ribs together after its wind-up.

## When to spend a cast

| Order | Useful situation | What the opponent can do |
| --- | --- | --- |
| Fire then Necromancy | Raise a walking fuse from remains to dislodge a stationary target with fragments. | Move out before the blast. |
| Necromancy then Fire | Raise the long-armed grappler where someone wants to run past. Its burning hold costs movement. | Keep out of its reach. A Bolt only catches clothing. |
| Water then Necromancy | The water figure can close over a face without a physical corpse. | Evade the reach or interrupt the water body. |
| Necromancy then Water | A solid walker uses the water to pull its victim down. | Move clear of its wet lane. |
| Air then Necromancy | Send a runner downwind toward loose bones. The catcher plants both feet and closes its arms around the moving target. | Step across the gust. A stationary target cannot trigger the travelling catch. |
| Necromancy then Air | Raise a boxer beside the fight. The exposed ribs inflate before the punch, then the recoil separates both bodies. | Sidestep the wind-up. With no usable remains the point only bursts. |
| Ice then Necromancy | Tip frozen remains onto an opponent in their path. | Leave the fall line. A loose bone alone cannot become a body. |
| Necromancy then Ice | A barbed fighter can turn the ground slick and leave a hazard when broken. | Give the spikes room before breaking the walker. |
| Telekinesis then Necromancy | Pin a target with the flying skeleton before it stands. | Evade the incoming body. |
| Necromancy then Telekinesis | Throw a caught target against nearby masonry. | Keep a clear landing path. Only a real wall collision earns the wall impact. |
| Necromancy then Blades | Raise a hunter to take an already weakened limb. A successful retreat can turn it against its former owner. | Interrupt the carry or deny a clear retreat. |
| Blades then Necromancy | Target the working limb to weaken it while the enemy draws. | Protect the arm. Weakening a joint does not guarantee a dropped wand. |

## Reproduce

Run the project with `-- --probe film_pairs` and set `PAIR_SCENE=remains` and `PAIR` to a comma-separated list of supported keys in `tests/film_pairs.gd`. This is a staged material setup. The game still requires a clean drawn spell with a paid release and checks the effect on the real opponent. For Bone Carrier the shin starts cracked and attached. The cast must remove it and the walker must actually retreat. Use an empty lane as the control when reviewing resource-dependent summons.

`test_necromancy_pose` checks the eye sockets, jaw, front poses, wrist reach and held shapes. `test_pairs_u_returns` separates the real attacker from a nearby creature, including an unowned blow, the local splash radius and both cone directions. `test_pairs_v_returns` covers the other six responses. This work does not register new pairs.

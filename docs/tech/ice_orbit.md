# Ice Orbit in free practice and the School Lab

## Drawing the spell

In Practice Spells leave the lesson with L. In the offline School Lab select
Ice alone. Hold the draw button (left mouse by default). Draw a clockwise
triangle from its tip, down to the right corner, across to the left corner
and back up. Keep holding. Move down to just below the base and draw one
complete, wide, shallow oval under the triangle. Aim for an oval about
one and a half times as wide as the triangle and one third as tall as it
is wide. Keep the triangle outside the oval. Release to cast immediately.
There is no aiming click. Drawing a loop around the triangle can produce
Nova instead.

For a fourth or fifth shard, pause once or twice for roughly 0.2 seconds
partway along the triangle. A long pause can start a second glyph. A larger
triangle increases the ring radius from 0.9 m through 1.2 m to 1.6 m.
To try the attack, approach the practice wizard after the shards spread out.

## Combat rules

- One ring per player. A new cast replaces the old one. Base lifetime is
  eight seconds, including deployment. Mana regeneration runs at 75% while
  the ring is active. A raised Ward or a stored spell still stops regeneration.
- Shards share the equivalent momentum of 1.5 Ice Bolts at the reference
  speed and the cast's size and power. Three shards split this evenly, as do
  four or five. More shards give more chances and less power per contact.
- One shard spends itself against each hostile Bolt or physical Burst piece
  that comes within 0.4 m of the ring. A weak projectile stops. A stronger
  projectile keeps the remaining momentum. Each shot can take one shard.
  Fire consumes a shard and goes through at full strength.
- Beams keep going and burn through one shard per 0.2 seconds of sustained
  contact. High arcs, Nova, ground magic and other area effects bypass
  the ring. Own shots pass through. Walls block interception and attacks.
- A hostile wizard within 0.6 m beyond the ring triggers a real stab at
  most twice per second. The shard can lodge, shatter or hit a Ward.
  Ward durability loss follows the same fractional budget. The shard
  cannot sever a limb, home in on a moving target or repeatedly slow it.
- Empty rings, death, switching to the lesson and the final test release
  the movement-following effect and its mana cost.

## Current scope and checks

Only the local player's clean normal Ice glyph is supported. Reversed
glyphs, mixed Orbits, Echo, other schools, creature trials, ranked duels
and network play are outside this experiment. Mark and Tether are not
incoming enemy projectiles in these two rooms. There is no special Mark
detonation from a shard. The practice target stays a passive dummy.

The executor uses the existing swept projectile solver and the native
OrbitFx shards. The renderer handles the spin, spacing and dart effects,
while collision, mana, strike cadence and expiry run on the physics clock.

Run `--headless --single-threaded-scene --fixed-fps 120 -- --test test_school_orbit`
from the project. The suite includes real drawings in both rooms, swept
impact tests, a facing Ward and a sustained enemy Beam.

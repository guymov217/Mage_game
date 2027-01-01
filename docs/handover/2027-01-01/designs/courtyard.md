# The courtyard's special thing: the lead's chosen design (not begun)

Made by designers, judged by critics, chosen by the lead. Guy approved the idea (fountain for the courtyard, giant open book for the library) after seeing its sketch. Build it on `scripts/ordan/maps/map_things.gd` after docs/tech/map_things.md. Newer orders win: no dashed line on the floor (`marks = false`).

## map

courtyard

## thing

The academy's own fountain, exactly where it stands: a stone basin 2.8 m across, a bowl on a pedestal at about 1.4 m, a stone knob on top. In social rooms it gets one plain strong jet that plays all round long, so that everybody notices when it stops.

## kind

impressive, with a funny silence in the middle

## why

KEPT, with the carrying changed. Everybody understands a stopped fountain without a word. The silence is the joke and the column is the gasp.
WHAT I ATTACKED: the first plan needed him to stay draped over the bowl, which a limp man at 5 m/s mostly will not do, and then the best picture is lost. Now the water lifts whoever is in the basin or on the bowl, so nearly every hit gives the full picture, and how he rides is different every time. That keeps it good the tenth time.
It was also described for four seats. This map is played by two.

## beats

0.0 s: Dan hits the bowl. It cracks loose, tips and sits down on its own pipe. He hangs over it or drops into the basin behind the rim. The jet stops.
0.2 to 1.0 s: silence. The last streams thin to drops. The basin gurgles, the pedestal trembles, thin sprays start from the joints: one, two, five. Everybody understands before he does.
1.0 s: the pipe lets go. A torn white column lifts the bowl and Dan about 3 m, in whatever pose he was lying.
Second beat, the same moment: the basin jumps its rim and a knee-high ring of water runs out over the flagstones and takes the feet of whoever threw him.
2.0 s: the column sinks and sets him down sitting in the empty basin. The bowl lands beside him upside down.
Last small thing: the stone knob drops onto the bowl. One tick.

## rules

WHO IS HURT: Dan takes the ordinary crash damage where he hit the stone. The ride does no harm. The ring hurts nobody.
THE THROWER: the ring reaches 4.5 m, once, with one push outward of about 3.5 to 4.5 m/s, and soaks. She has 0.8 s of silence to see it coming.
TRACE: a broken pedestal with one thin crooked jet for the rest of the round, and wet flagstones.
COUNTER, DAN: during the silence, jump or a direction key rolls him over the rim, and the bowl flies alone. On the column the same key drops him off the side.
COUNTER, OTHERS: jump the ring (in the air it passes under you, as with the quake pulse), stand behind a column or low wall, raise the Ward, or walk out. An ice spell on the pedestal during the silence cancels it.
SPELLS: a full strong blow on the bowl, or a second one. Ordinary opening shots only chip it and make the jet stutter. Without this rule it would be spent in the first seconds of every round.
CLUMSY STEP: a dash into the bowl.
WITHOUT CONTROL: about 2 s from the touch, inside the shared limit. A man already guarded only staggers.
EVERY SEAT: exact centre, the same for both. Never part of the ranked yard.
NETWORK: state, due time, bearing, seat. Column and ring follow the round clock.
BOTS: leave the 4.5 m ring while the jet is silent.

## panels

- BEFORE: the night courtyard, the fountain with its tall steady jet in the middle. Maya in front with her hand out, Dan in the air, flying flat towards the bowl.
- THE HIT: the bowl sits crooked on its pipe with Dan hanging over it like a wet coat. The jet is gone and the water is perfectly still. Thin sprays start from the joints of the stones. Maya leans forward to look.
- THE SECOND BEAT, from far enough back to see the size: a white column of water as thick as a man stands over the court, with the bowl and Dan on top. Below, a ring of water takes Maya off her feet.
- WHAT IS LEFT: a broken pedestal with one thin crooked jet, the bowl upside down with the small stone knob on it. Dan sits upright in the empty basin, Maya on the wet flagstones, both soaked.

## build

EXISTS: the fountain is already breakable stone with its own water area. The quake pulse already has the push and the jump test. The telekinesis grip already moves all parts of a limp man at one common speed.
NEW:
- Four states: playing, plugged, blown, spent.
- The lift: whoever is within the basin when the pipe goes is drawn up and set down again by the grip's method. It must set him down, because a fall from 3 m hurts, and the ordinary upward limit of a push (4.5 m/s) gives only about 1 m.
- The bowl as one moving body on the centre line.
- The look of the column: narrow foot, torn white crown, falling sheets. It must not look like the Water school or like a spell.
- The strong-blow rule.
SIZE: about double the bell.
RISK: the look of the water. If the column is a blue pillar, there is no gasp. Only two-seat rooms play here, so build it last.

## second

The mossy stone ball on the fountain: it rolls off, goes through the cloister wall and comes back towards the thrower. Impressive and understood at once, but it breaks the most stone at one time and needs a frame-time test first.

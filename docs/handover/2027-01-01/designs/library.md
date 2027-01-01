# The library's special thing: the lead's chosen design (not begun)

Made by designers, judged by critics, chosen by the lead. Guy approved the idea (fountain for the courtyard, giant open book for the library) after seeing its sketch. Build it on `scripts/ordan/maps/map_things.gd` after docs/tech/map_things.md. Newer orders win: no dashed line on the floor (`marks = false`).

## map

library

## thing

The great choir book, now lying OPEN AND FLAT: a leather folio with brass corners, 2.6 m wide when open and 1.7 m deep, its pages at 0.75 m, resting with its spine on one oak beam over the stone cistern in the middle of the nave. Lines freshly written in black ink, still wet, with no real letters. A red silk ribbon hangs from the spine. No glow.

## kind

funny, then beautiful

## why

REBUILT. The idea is the best of all, he becomes the picture on the page, but the standing book could not deliver it.
WHAT WAS WRONG:
- He had to fly head first between two upright leaves, and thrown men arrive in every pose.
- A fan of leaves all round is hard to recognise as a book.
- It had to leave the centre in two-seat rooms because it blocked the opening shot.
- It hid him completely for a second.
AN OPEN BOOK LYING FLAT SOLVES ALL FOUR. A thrown man comes down on it in any pose and from any side. Everybody knows it at a glance. Shots pass over it. And it gives the half second that makes the joke: the other half stands up over him like a wall, and stays there.

## beats

0.0 s: Dan lands on a page. That half drops under him with a crack of oak.
0.2 to 0.5 s: the book tips on its beam like a seesaw, and the other half swings up out of the way of nothing at all.
0.5 to 0.9 s: it stands there, upright, taller than a man, over him. Everybody sees it. He sees it.
1.1 s: it falls shut. A deep boom, and a flat ring of dust.
1.1 to 1.8 s: a closed book, very dignified. It is too small for him, so something always sticks out: two boots, or an arm. One boot moves.
Second beat, 1.8 s: he pushes the cover open as he rises. The binding gives, and the leaves go up past the chandelier and snow down through the moonlight.
On the open pages lies his exact outline in ink, twice, one the mirror of the other.
Last small thing: the red ribbon slides down and lies neatly across the page. Somebody has marked the place.

## rules

WHO IS HURT: Dan takes the ordinary crash damage where he met the book. The cover does no harm: thick paper.
THE THROWER AND EVERYBODY NEAR: the air pressed out of the book pushes whoever stands within 3 m. A stagger of about 2.5 m/s and the hat off, once, never a fall. Whoever climbed onto the other half is tipped off.
TRACE: the double outline stays on the page for the round, and the leaves stay on the floor.
COUNTER, DAN: the standing half is his time. Jump or a direction key rolls him off, and the book claps shut on nothing. That is a small victory everybody can see. Under the cover he may push it open earlier.
COUNTER, OTHERS: walk out of 3 m, stand behind a desk, raise the Ward. A strong blow on the standing half knocks it back open. Fire burns the book, blades cut it apart, before or during.
SPELLS: a strong blow on one half sets off the same clap with nobody inside.
CLUMSY STEP: a dash into its edge, or a jump onto it.
IF HE HITS THE EDGE AND NOT THE TOP: that half flips up, stands and claps shut beside him.
WITHOUT CONTROL: about 1.8 s, then his own rise, inside the 3.4 s limit.
EVERY SEAT: exact centre for every number of seats. The hinge lies across the nave, so the seats at both ends have the same book, and in four-seat rooms all four do. With three seats the hall's own places already differ, and the book does not change that.
THE FIGHT STAYS VISIBLE: the leaves fly above head height, come down thin, and are on the floor within about 2 s.
NETWORK: state, due time, which half, seat, his place and pose on the page, hat on or off.
BOTS: leave the 3 m circle while the half stands.
This hall is also ranked, so the social gate is tested here first.

## panels

- BEFORE: the moonlit nave. A great leather book lies open over the stone cistern, wide as a bed, a red ribbon hanging from it. Dan flies towards it, arms out, Maya behind him with her hand out.
- THE HIT: Dan lies on one page, which has dropped under him. The other half of the book stands upright over him, taller than a man. He looks up at it. Everything is still.
- THE SECOND BEAT: the book has been shut and has just been pushed open. Dan sits up in it, and leaves rise past the chandelier and snow down through the moonlight. Maya, dusty and without her hat, sits on the floor.
- WHAT IS LEFT: the two open pages. On each, in black ink, the same outline of Dan, nose, beard and boots, one the mirror of the other. The red ribbon lies neatly across them. Dan stands beside it and looks.

## build

EXISTS: paper and wood that burn faster in this hall, furniture that throws loose pages, and free floor: the cistern's rim is about 1.3 m in radius and 0.6 m high, and the desks begin about 2 m from the centre in the tightest room.
NEW:
- The book as two thick boards of pages, a spine, brass corners, a beam. No separate leaves to fly between.
- One tilt and one hinge angle, both functions of the round clock.
- Keeping him still under the cover: his parts are damped where they lie, and the cover rests on a fixed angle instead of pressing on him.
- The outline: stamped from where his own parts lie on the page, then mirrored. It is therefore always true to the pose.
- Leaves as one drawn batch.
- The water below must stay a water source.
SIZE: well above the bell, but clearly less than the standing book.
RISKS: whether throws really come down on it (by my arithmetic most from 1 to 4 m away do, to be measured), and whether the boots stick out in every pose. Test with bare boards and look frame by frame.

## second

The middle chandelier on its rope and winch: he hits the winch, the chandelier comes down and he goes up, and they pass each other face to face. Impressive. It keeps him off the ground for almost four seconds, which is over the limit, so it would have to be made shorter first.

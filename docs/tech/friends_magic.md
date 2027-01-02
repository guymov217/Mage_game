# The academy's book in friends' battles

Guy, 31 December: what worked only in the School Lab opens in battles with friends. Ranked, exams, cup, co-op, campaign, deathmatch and the public party queue stay as they were.

## The switch

`DuelMatch.opts.full_magic`. A caller asks (`full_magic: true`), and `Friends.accepts(options, match)` in `scripts/duel/friends_magic.gd` is the only place that decides. Accepted: `party` with 2, 3 or 4 seats, or two pairs (`teams`, 4). Refused, whatever is asked: every key of `CLOSED`. Askers today: `duel_entry.gd` (party and pairs with bots), `duel_pair.gd` (host and join with a party map) and `league_server.gd` (private rooms of 3 and 4). `tests/test_friends_magic_gate.gd` keeps the list of who may ask.

It is not `school_lab`. Nothing of the lab's two-seat exercises starts here.

## The table

`party.magic` in `data/tuning.json`, `open`: one row for each `school:form:glyphs`, for example `space:bolt:2`. `wire: true` means also over the network. A row that is missing is closed: such a drawing crumbles and an Echo of it is free. Every seat reads the seven schools first and then what is open.

## Who does what

| File | Role |
| --- | --- |
| `friends_magic.gd` | One node of the round's court, on the authority's side. Holds the paid bolts (`school_bolt.gd`), one pair of doors for each seat, marching furniture, corks, rings, marks, cords and the time in the wind. `foes(slot)` and `SpellHits.teammate` say who may be touched. Never `Fighter.team`: that is the seat, in pairs too |
| `friends_mirage.gd` | Images of a wizard (Illusion), and what a bot takes him for |
| `furniture_march.gd` | A piece of the court's own furniture that woke. `guest = true` is the picture of the same thing |
| `friends_wire.gd` | What the other machines see. The host's gives rows, a guest's draws them. The list of rows is at the top of the file |
| `bot/academy_tricks.gd` | What bots do with it, from a seeded stream of their own |

## Over the network

`DuelArenas.VERSION` is 12 on this branch; where the branches join it has to be above every one of them. Hall, lobby, draft, build and result say `full_magic` only when it is true, so other rooms send what they sent before, apart from the version. The rows travel in `DuelWorld`'s ordinary reliable batch. A guest's `DuelWorld` without the option refuses every one of them.

A guest decides nothing: bodies come with the pose, blows on props with `hit`. Once a second the host sends `book`, everything that lasts (doors, glass boots, furniture that walks or walked, images, marks, cords). Who missed any of it, or has just come back, builds what he lacks and drops the rest.

One bad row refuses a whole batch, so the host checks its own rows with the same function, drops a bad one and logs it.

## The rules of a hold

One hold at a time (`RuneTrap.claim_control`) and then `defense.cc_immunity_s`. The Ward is the sure answer to a corked wand, so it is not sealed in the last seconds here (`DuelMatch.wards_seal()`); the mana still flows faster. Illusion holds nobody: ink in the air shows who is real, a shot through an image ends it, a Light bolt ends them all. The wind takes no hold, so it has a limit of its own (`party.magic.raise.most_s`), shared by all winds.

Glass boots act on his own steps (`glass_boots.gd`, `lab.glass_slip`): the first step from a standstill nearly throws him, the first stop or turn at a walk sits him down, once for each pair. The fall is a hold like the others; the near fall is not, he can still act.

The frozen lake's sheets are a floor for what rises and for a cord's end, as long as they are frozen: what stands on one goes when it melts.

A table is open between its legs: an Animation bolt has to meet the top, or the floor within `party.march.near_m` of it.

## To open another spell

Its row in the table, a foe chosen through `friends.foes()`, state kept for each caster or each victim, what the guest must see as a row or a `cue`, and a test that draws it from the last seat.

Not open yet: the other marks, the Air and Nature tethers, ordered pairs with an academy glyph, and seats of a networked room filled by bots.

## Checks

`tests/test_friends_*.gd`, and `tools/magic_pair_probe.py` (two real instances, 120 ms, `--rejoin`).

The pair probe also compares the guest's eye and the point under his crosshair at his click with the host's copy at the shot (standing still: 2 cm and 3 cm apart). A script that plays a guest has to turn his own camera with mouse motion through `DuelCommands.input()`; a bare `aim()` turns only the host's copy, and the script then aims from a place where the host never saw him.

What slows his hand on the host (mud on the wand arm, poppy) is told to him alone with the pose (`share`): his own camera and ink are slowed by it, and the host takes his absolute aim as it is (`CasterInput.steer`). The probe checks it with one quick turn.

Films: `-- --probe film_friends pillar boots doors stall march` (and `guest`, through a guest's own eyes).

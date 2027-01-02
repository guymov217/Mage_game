# Bots that throw, the last landing for guests, furniture out on the ice

Plan: `fun_plan_he.md`, appendix H2 and N1. Social rooms only.

## Bots throw on purpose (`scripts/duel/bot/bot_throw.gd`, numbers in `party.bots_throw`)

- `DuelBot` asks `bot_throw.join(self)` once. It is null unless the match is a party room decided here, without teams, cup, co-op,
  School Lab, scroll trial, rival lesson or Rector, and the bot has the glyph and the Bolt. Without it every line of `DuelBot` is
  the old one.
- `step` runs before the bot's own steering, `plan` where it is about to choose a spell. LOOK (stands, looks at the thing), DRAW (an
  ordinary C and Bolt through `BotHand`), FLY, TURN (after its reaction time it turns while he hangs; `PartyThrow.aimed` sends him
  where it looks), WATCH.
- The thing: rays round the man, plus one to each piece of furniture and to the map's own thing (`court.things`, where that is
  built: colliders with the meta `map_thing`). Worth by kind, run-up, turn and how often the room has seen it.
- Who flew last is written on the match (`spared`), whoever threw him. Bots neither aim at him nor does their Bolt lift him
  (`PartyThrow.source`); nor does any Bolt of a bot that threw less than ten seconds ago. People may throw whom they like.
- All draws come from a stream of its own, so the brain's choices keep theirs. Ordinary attacks no longer draw C in these rooms.
- Against it bots have dash, Ward and cover as before, and `step_aside`: out of the line of a violet glyph or orb.

## The deciding round (`scripts/duel/landing_beat.gd`)

`LandingBeat` is now on the referee of a networked social room too (a host, or a dedicated server). The phase stays "over" until the
last landing is done, at most `duel.landing_max_s`; poses go out as long as it does, so nothing on the wire changed. No slow motion, no
wait for a hat there. Leaving in that time ends the match at once (`DuelPair._only_landing`; the room server settles a decided
match itself). After "match_over" a host of two (`DuelPair._still_to_see`) goes on sending poses until everybody has stood, or lain
still, for a quarter of a second, at most `duel.landing_up_s`; the last goes reliably. Or the man who stands at the host's lies at
the guest's for good. It ends when either looks back at the match. On a room server the end clears the guests' courts, so there
it changes nothing. The public casual party queue keeps its old clock and its old lake: `LeagueServer` and `LeagueClient` say
`public` in the match's options when the room is not a private one. `guest_holds` keeps a guest's view on the fallen man in a room for more than two (`PartyRoster`).

## On the lake

`tools/gen_furniture_lake.py` makes `party_sled` and `party_bench`. Places in `party_furnish.gd` (`ICE_*`): four metres round the middle
stay free, and round (0, 0, 3.2) in a duel for two. They are in the list of props, so `DuelArenas.VERSION` goes up at the join.

## Measured (1 January 2027)

21 rounds, three on each of the seven maps, bots alone, seeds 100 to 102:

| | before (`BOTS=0`) | after |
|---|---|---|
| throws | 0 | 27 |
| things broken by bodies | 1 | 18, 5 of them furniture |
| bodies against a wall | 0 | 6 |
| deaths | 17 | 16 |
| round length | 43.5 s | 43.1 s |
| without control, each seat and round | 1.5 s | 3.0 s |
| same victim twice in a row | | never |
| least time between two throws of one bot | | 34.6 s |
| longest from the grip till he stands | | 2.98 s |

Nobody who was thrown was without control for 3.4 s. Who was merely knocked down sometimes was, before and after: 3.5 s is what an
ordinary fall takes (2 s down, 1.5 s up), and in a few rounds somebody hung half risen against a wreck or a wall (8.9 s before; 13 and
26 s after, neither seen again with the same seed in another order). That is the old fault of the rise, mended in
`game/freefall-leg-2026-12-31`: run the census again after the join, its `STUCK` lines say how he lies and what touches him.

## The one suite that is red here

`test_duel_bot.test_archmage_beats_initiate_by_the_body`: 4 body victories of twelve, it wants 7. The commit this branch was made from
(1d12011a) has the same 4, and plays eleven of the twelve rounds step for step alike (in seed 4 its Ice and Blades does not compile;
here it does): it is not the throwing. A search with seed 11 alone ends at
5b990200 (rubble is fixed only on ground, more of it moves), which reshuffled the rounds. The integration branch, with that commit and the
harder crash and with `game/base-red-2026-12-31` joined, has 9 of 12 (1 January 2027, 20:19). So: run it after the join, leave its number.

## Measure and film

`-- --probe bots_census` (MAPS, ROUNDS, SEED, SEATS, BOTS=0 for how it was); `-- --probe film_bots film` (ORDAN_FILM_BOTS).
The film of 1 January (1600x900, `--fixed-fps 24`): `["greenhouse",4,4,642,1,5.2,2.4]` through a screen, `["bell_market",3,5,645,1,7.5,2.4]`
against a bell, `["lake",4,4,503,3,7.0,2.6]` through the sled; cut short at both ends, and 0.7 s of the hanging in the second.
Drawn again on 2 January, since broken ice looks different (`SolidDraw.cooled`, `lying`: lit by the room, lying down; drawing only,
the fights stay the same). In the lake take a bystander now walks through the lens at the grip: seven frames are cut there.
Whose throw = -2 looks for a throw with nobody within 1.5 m of its line. Seeds 504 to 511 on the lake gave none that reached a crash:
each time the thrower let it be or lost his man.

## Open, for the join

- The violet light at the grip: one value in `game/heave-2027-01-01`; take that one.
- Seed 8208 (greenhouse, 4 seats, rank 4): seat 0, who only walks about, was without control for 8.78 s and never thrown. The mend is in
  `game/get-up-2027-01-02`; run it with the census after the join.

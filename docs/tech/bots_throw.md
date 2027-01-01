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
match itself). The public casual party queue keeps its old clock and its old lake: `LeagueServer` and `LeagueClient` say
`public` in the match's options when the room is not a private one. `guest_holds` keeps a guest's view on the fallen man in a room for more than two (`PartyRoster`).

## On the lake

`tools/gen_furniture_lake.py` makes `party_sled` and `party_bench`. Places in `party_furnish.gd` (`ICE_*`): four metres round the middle
stay free, and round (0, 0, 3.2) in a duel for two. They are in the list of props, so `DuelArenas.VERSION` goes up at the join.

## Measure and film

`-- --probe bots_census` (MAPS, ROUNDS, SEED, SEATS, BOTS=0 for how it was); `-- --probe film_bots film` (ORDAN_FILM_BOTS).

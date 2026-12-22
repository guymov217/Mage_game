# The Open Tome in the Great Library

Private co-op uses the chapter four book as the final opponent on Library. The Frozen Lake keeps the Devouring Cloud. The other four maps keep Mother of Moths. The Forgotten Lecturer remains wave five. A win awards the local bestiary core for the actual boss. The campaign encounter is unchanged.

## How to play

1. Hit the book with Fire. The ribbon glows and the short gold bar under the hint counts down. Hit it with Earth within 3.8 seconds. You can do both in solo, or let a friend finish the move. In this co-op variant either hit can land on any part of the book.
2. Break the binding during wind-up to cancel that page. Once the quill flies, a break still gives extra wear. The page lands where announced. The next attack has to resolve before another break. Firing more sparks cannot extend the window. Every damaging spell still counts toward victory.
3. Step clear of the illuminated strip. At half health, the **next** warning becomes two crossed strips with room between the arms. The intersection applies one hit. A high enough leap, a timely dodge, cover or a Ward facing the book can protect you.
4. Earth throws you upward, Fire heats the body and Water soaks and sweeps you. The order repeats. The glyph and silhouette help distinguish the pages without relying on colour alone.

## Balance and replication

The team variant uses one floor impact per page. It omits the campaign's persistent terrain changes and precision ribbon puzzle. Each 6.8 by 2.4 metre page uses the same locked basis for the visible frame and the contact test. A torso above 2.1 metres clears the strike. The second phase shortens attack intervals by 30 percent. The impact checks line of sight to the locked point and then to each wizard independently.

The baseline of 15 reference blows scales with the expedition's existing difficulty and party multipliers. A break adds 1.8 reference blows in solo and 0.4 for each additional player. An interrupted page restarts at 67 percent of its normal interval. The compact book uses 66 percent of its original dimensions, including occupied shapes and hinge anchors.

The referee alone resolves hits. The ready check includes the Library boss roster. A full creature snapshot includes the school index, horizontal unit axis, expiry on the creature clock and whether a page must resolve. Guests can recover from a missing arrival snapshot. New fields are validated before mutation and rejected on other species.

## Checks

```text
godot --headless --path . --fixed-fps 120 -- --test test_coop,test_coop_tome
python tools/league_probe.py --friends 2 --coop 2 --arena library --port 27714
```

The suites accelerate gate waits and script defeats to reach the last wave. The network probe starts the real first page early and checks the same committed warning on all peers. Manual checks should compare the warning against a fresh wall, the solo drawing window and one player finishing another's Fire opening on a live connection.

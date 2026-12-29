# Hopvine · Size + Life

Base `fe73910364d5eeb4f9692b27783c384c2349ba98`. Only the Size-first row is registered.
The measured seed scales mass and radius together over 8 m. A sprout trips one shin for 0.34 s.
From scale 1.41, one control claim binds both shins for at most 1.48 s. A planted step spends
a 0.71 m hop, with impulse correction along the launch direction and a world obstruction check.
A subsequent shove of at least 0.37 m/s can spend the remaining hold on one fall, capped at 0.41 s.
Fire and a cutting contact release it. Heavy blunt hits cannot masquerade as cuts.

The wizard uses the existing per-body step, boot and dash hooks. A mobile creature takes reduced
stride on the struck section. Bosses keep their own movement and director reactions. Friendly
stitches use normal allegiance and close one eligible bleed per target, capped by payload share.
Imbue can stitch its wearer and answer a nearby attacker once. Planted forms grow in time,
while Bolt and Ray use travel distance. No new recordings or UI text.

## Reproduction

Godot 4.7.2 stable ed1daf0bf, managed Linux, 120 Hz. Separate temporary HOME and XDG directories
per process. Concurrent wall times include startup. Import was run early and repeated for UIDs.

```bash
isolated_godot() (
  h=$(mktemp -d)
  export HOME="$h" XDG_DATA_HOME="$h/data" XDG_CONFIG_HOME="$h/config" XDG_CACHE_HOME="$h/cache"
  mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
  time godot --headless --path . "$@"
)
isolated_godot --import
g=(--single-threaded-scene --fixed-fps 120 --)
isolated_godot "${g[@]}" --test test_pairs_hopvine.gd
isolated_godot "${g[@]}" --test test_pairs_hopvine_step.gd
isolated_godot "${g[@]}" --test test_pairs_hopvine_contact.gd
isolated_godot "${g[@]}" --probe pair_first_draw hopvine 3
isolated_godot "${g[@]}" --test test_pairs_waxing.gd,test_pairs_ball_chain.gd
```

| Check | Result | Seconds |
| --- | --- | ---: |
| Repeat import | clean | 42.308 |
| Eight forms, rival, Ward, bot and wall comparison | 5/5 | 155.965 |
| Steps, fire, cut, shove, held Ray, immunity and ally | 5/5 | 103.969 |
| Refusal, changed summoner, mantle, geometry and pot_heart | 5/5 | 89.546 |
| First draw | 24/24 | 88.086 |
| Waxing and Ball Chain during development | 18/18 | 255.225 |

Gate floor 5036 + 15 = 5051. The step fixture measured 0.734 m forward and 0.076 m rise
over half a second. Projected 12 m wall mask overlap was 0.372 with Waxing and 0.086 with Grove.

The sweep draws through the controller and uses the School Lab for duel Raise and Imbue.
The toad room checks six forms plus Bolt and the coat separately. The first-draw probe measures
paid launch only, with one synthetic stroke per ending and seed (12, 24, 36). Other suites can
practice drawings. The fire and blade counter fixtures launch physical projectiles. The shove
uses Knockback. Bot checks cover choices, without a bot tournament.

Earlier runs exposed a type error, inadequate Burst coverage, planted feet braking the hop and a
missing lab polarity entry. A refused queue result explicitly reported blocked with zero damage.
The test checks this on the original limb. Two simultaneous processes stalled before any samples
and were restarted with staggered starts. No full gate, rendered review or listening pass.

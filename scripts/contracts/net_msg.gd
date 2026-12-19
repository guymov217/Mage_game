class_name NetMsg
extends RefCounted
## CONTRACT: the messages of a duel (docs/DESIGN.md "מה עובר ברשת"). Host authoritative: the client sends what it DREW,
## never what it cast; the host recognizes again, casts, and tells everyone the result.
## Every message is a Dictionary {"t": TYPE, ...}; every field is sanitized on arrival (types, ranges, sizes).

const TRACE := "trace"     ## client -> host -> other clients, while drawing (~20 Hz): partial points so the foe sees the glowing trace in the world.
                           ##   {t, hand, pts: PackedInt32Array (x,y quantized like Stroke.to_net), color_school: "" until 60% confidence}
const CAST := "cast"       ## client -> host on release: {t, stroke: Stroke.to_net(), aim: [x,y,z] locked point, stance: String, seal: "", client_time}
const CANCEL := "cancel"   ## client -> host: middle button before release. Host greys the trace for everyone.
const SPELL := "spell"     ## host -> all: {t, caster, spec: SpellSpec.to_dict(), aim, origin, seed}; the host's verdict (cost, quality) is final
const HIT := "hit"         ## host -> all: HitEvent.to_dict()
const WARD := "ward"       ## client -> host: {t, hand, up: bool}; host -> all: durability
const DODGE := "dodge"     ## client -> host: {t, dir: [x,z]}
const STATE := "state"     ## host -> all (30 Hz, the kill-cam rate): wizard bodies, mana/focus, big debris only
const LOOK := "look"       ## client -> host on joining a room or a hub instance and on every Apply: {t, w: slot, look: LookData};
                           ##   host -> all at a match start (both duellists') and when someone joins a hub instance. Every
                           ##   look is cleaned on arrival (LookData.clean: ids only, unknown keys dropped, <= 2048 bytes).
const ROUND := "round"     ## host -> all: {t, phase: "bow"|"fight"|"final_test"|"over", round, score, winner, reason}

const MAX_STROKE_POINTS := 64
const MAX_TRACE_POINTS := 64

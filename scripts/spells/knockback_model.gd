class_name KnockbackModel
extends RefCounted
## Knockback's model on numbers (docs/tech/knockback.md section 2), with nothing of the bodies in it (the pure-logic suite
## tests/data/test_knockback_math.gd runs it without a scene). The bodies: scripts/spells/knockback.gd (Knockback).

enum {ROCK, STAGGER, DOWN, FLY}
const TIER_NAMES := ["rock", "stagger", "knockdown", "fly"]


## The push factor of a school: 1 + knockback.school_push_k x |element.push| (air x2.5, water x1.75, earth x1.45, fire x1.15).
static func school_k(school: String) -> float:
	var e: Dictionary = Grammar.school(school).get("element", {}) if school != "" else {}
	return 1.0 + Tuning.f("knockback.school_push_k") * absf(float(e.get("push", 0.0)))


## What an executor gives an event with set_push (the HitEvent's meta "knock_push": no contract field until the lead
## agrees one; docs/tech/knockback.md 9.6): the spell's push (SpellSpec.push: subject + payloads, signed by polarity) as a
## factor, x knockback.perfect_push for a perfect cast outside ranked. < 0 pulls.
static func push_scale(spec_push: float, perfect: bool, ranked_ := false) -> float:
	var k := 1.0 + Tuning.f("knockback.school_push_k") * absf(spec_push)
	if perfect and not ranked_:
		k *= Tuning.f("knockback.perfect_push")
	return -k if spec_push < 0.0 else k


## An event's own push factor (push_scale's), set by its executor: the payload's push, a reversed glyph's pull (< 0), a
## perfect cast. Kept as the event's meta "knock_push", not a HitEvent field (a contract change needs the lead's OK).
static func set_push(ev: HitEvent, k: float) -> void:
	ev.set_meta("knock_push", k)


## The push factor of `ev`: its own (set_push, by the executor) or its school's.
static func event_k(ev: HitEvent) -> float:
	var own := float(ev.get_meta("knock_push", 0.0))
	return own if own != 0.0 else school_k(ev.school)


## A point hit's push (N s, whole body): gain_hit x J x k x (air_k in the air) x ward.
static func hit_P(J: float, k: float, airborne := false, ward := 1.0) -> float:
	return Tuning.f("knockback.gain_hit") * J * k * (Tuning.f("knockback.air_k") if airborne else 1.0) * ward


## A blast's push at `d` m from its centre: gain_blast x power x k x (1 - d/r)^blast_falloff_exp (0 at and past r).
static func blast_P(power: float, k: float, d: float, r: float, airborne := false, ward := 1.0) -> float:
	if r <= 0.0 or d >= r:
		return 0.0
	return Tuning.f("knockback.gain_blast") * power * k * pow(1.0 - d / r, Tuning.f("knockback.blast_falloff_exp")) * (Tuning.f("knockback.air_k") if airborne else 1.0) * ward


## The push's speed of his centre of mass, soft-capped (knockback.dv_soft: above [0] only [1] of the rest, never past [2]).
static func soft_dv(dv: float) -> float:
	var s: Array = Tuning.arr("knockback.dv_soft")
	var a := absf(dv)
	if a > float(s[0]):
		a = minf(float(s[2]), float(s[0]) + (a - float(s[0])) * float(s[1]))
	return -a if dv < 0.0 else a


## ROCK, STAGGER, DOWN or FLY for a push of |dv| m/s (knockback.tier_dv; a point hit knocks down from
## knockback.hit_down_dv when `point`: a blast sweeps the whole of him, a bolt lands on one place).
## `tiers` [a, b, c] (c may be null or INF: no fly) and `hit_down` (< 0: tiers[1] x react.json hit_down_k) give a creature's own ladder
## (docs/bestiary/REACTIONS.md 2.2; CreatureKnock); left out, the wizard's.
static func tier_of(dv: float, point := false, tiers: Array = [], hit_down := -1.0) -> int:
	var t: Array = tiers if not tiers.is_empty() else Tuning.arr("knockback.tier_dv")
	var a := absf(dv)
	if a < float(t[0]):
		return ROCK
	var down_at := float(t[1])
	if point:
		down_at = (Tuning.f("knockback.hit_down_dv") if tiers.is_empty() else (hit_down if hit_down > 0.0 else float(t[1]) * CreatureReactData.f("hit_down_k")))
	if a < down_at:
		return STAGGER
	if t.size() < 3 or t[2] == null or a < float(t[2]):
		return DOWN
	return FLY


## The tier of a push of `dv_raw` m/s (P / M, before the soft cap) with school factor `k` (fairness, docs/tech/knockback.md
## 2.4): only the spell's own momentum knocks him down. The tier of what fire's factor (knockback.tier_ref_k) would have done
## standing; the school's extra push and the jump's air_k carry him further (dv) and may lift that tier one step, never a
## stagger to a knockdown (a rock to a stagger, a knockdown to a throw).
static func tier_for(dv_raw: float, k: float, airborne := false, point := false, tiers: Array = [], hit_down := -1.0) -> int:
	var base := tier_of(soft_dv(absf(dv_raw) * minf(1.0, Tuning.f("knockback.tier_ref_k") / maxf(absf(k), 0.001)) / (Tuning.f("knockback.air_k") if airborne else 1.0)), point, tiers, hit_down)
	var full := tier_of(soft_dv(dv_raw), point, tiers, hit_down)
	if full <= base or base == STAGGER:
		return base
	return base + 1


## A stagger's push is held to knockback.stagger_dv_max (x air_k in the air): a step or two, never a slide across the yard.
static func tier_cap(dv: float, tier: int, airborne := false, stagger_max := -1.0) -> float:
	if tier != STAGGER:
		return dv
	return minf(dv, (Tuning.f("knockback.stagger_dv_max") if stagger_max < 0.0 else stagger_max) * (Tuning.f("knockback.air_k") if airborne else 1.0))

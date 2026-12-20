class_name DuelDodge
extends Node
## The dash (docs/DESIGN.md "הגנה והתחמקות": זינוק; docs/tech/duel_core.md, package B): Shift throws him defense.dodge_m 3 m
## along his move (backwards standing still); for defense.dodge_iframes_s 0.3 spells pass through him; defense.dodge_charges 2
## charges, each back after defense.dodge_recharge_s 3; a dash mid-stroke cancels the stroke at no mana cost (Caster
## FREE_CANCEL "dodge"); it does not cancel a charged spell (its time runs on); not in the air; ice's rune root takes it.
## INTERFACE STUB (committed with the plan): package B owns this file and fills it in. Others call only the statics and
## state().

signal dodged(w: Wizard, dir: Vector3)

static var by_fighter: Dictionary = {}   ## Fighter instance id -> DuelDodge

var wizard: Wizard
var input: CasterInput
var charges := 2
var refill: Array = []             ## per spent charge: the seconds it has been refilling
var pass_until := -1.0             ## the clock until which spells pass through him
var clock := 0.0


static func attach(w: Wizard, ci: CasterInput) -> DuelDodge:
	var d := DuelDodge.new()
	d.name = "DuelDodge_" + w.name
	d.wizard = w
	d.input = ci
	d.charges = Tuning.i("defense.dodge_charges")
	if w.f != null:
		by_fighter[w.f.get_instance_id()] = d
	w.get_parent().add_child(d)
	return d


static func of_fighter(f: Fighter) -> DuelDodge:
	if f == null:
		return null
	var d: Variant = by_fighter.get(f.get_instance_id())
	return d if d is DuelDodge and is_instance_valid(d) else null


## Whether spells pass through `f` now (his dash's frames). The spell paths ask this (docs/tech/duel_core.md R3).
static func passing(f: Fighter) -> bool:
	var d := of_fighter(f)
	return d != null and d.clock < d.pass_until


## What the HUD's dash diamonds show: {charges, max, refill: [0..1 per spent charge]}.
func state() -> Dictionary:
	var r := []
	for x in refill:
		r.append(clampf(float(x) / maxf(Tuning.f("defense.dodge_recharge_s"), 1e-6), 0.0, 1.0))
	return {"charges": charges, "max": Tuning.i("defense.dodge_charges"), "refill": r}


func _exit_tree() -> void:
	if wizard != null and is_instance_valid(wizard) and wizard.f != null and by_fighter.get(wizard.f.get_instance_id()) == self:
		by_fighter.erase(wizard.f.get_instance_id())

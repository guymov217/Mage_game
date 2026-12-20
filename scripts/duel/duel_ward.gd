class_name DuelWard
extends Node
## The Ward in a duel (docs/DESIGN.md "הגנה והתחמקות"; docs/tech/duel_core.md, package B): the empty hand's button holds a
## pane of light in front of the camera that takes every spell from the front. Durability defense.ward_durability 100; an
## uncharged Bolt costs defense.ward_bolt_damage 25-40, a great charged spell breaks it at once; broken: no Ward for
## defense.ward_broken_s 2.5; lowered it refills defense.ward_regen_per_s 20; while held: no mana refill (ManaPool.ward_up),
## walk x defense.ward_walk 0.7, the push through it x defense.ward_push 0.5 (Knockback.ward_check), no stroke and no fire
## (only counter-glyphs: the deflect). Sealed in the final test (DuelMatch at duel.final_test_at_s).
## THE ONE OWNER of the Ward's durability: every spell path that meets the pane (a bolt's piece, a beam's window, a Burst or
## Nova from the front) charges it through take() (installed as Knockback.ward_take, request R8); SpellPhysics keeps no
## ward_hp of its own once R8 lands. install_hooks() sets Knockback.ward_check / rune_ward_check / ward_take, and DuelMatch
## calls it every round (a new court, new fighters).
## INTERFACE STUB (committed with the plan): package B owns this file and fills it in. Packages A, C and D call only the
## statics and state() below.

signal raised(w: Wizard)
signal lowered(w: Wizard)
signal struck(w: Wizard, at: Vector3, cost: float, hp_left: float)
signal broken(w: Wizard)

static var by_fighter: Dictionary = {}   ## Fighter instance id -> DuelWard

var wizard: Wizard
var input: CasterInput
var pool: ManaPool
var up := false                    ## held now (and not broken, not sealed)
var hp := 100.0
var broken_until := -1.0           ## the clock until which it cannot be raised
var sealed := false                ## the final test: no Ward for the rest of the round
var clock := 0.0


## The Ward for `w` (its input's empty-hand button, its pool), under `w`'s parent. Package B fills it in.
static func attach(w: Wizard, ci: CasterInput, p: ManaPool) -> DuelWard:
	var d := DuelWard.new()
	d.name = "DuelWard_" + w.name
	d.wizard = w
	d.input = ci
	d.pool = p
	d.hp = Tuning.f("defense.ward_durability")
	if w.f != null:
		by_fighter[w.f.get_instance_id()] = d
	w.get_parent().add_child(d)
	return d


## `w`'s Ward (null when the duel gave him none: the trials, tests).
static func of(w: Wizard) -> DuelWard:
	if w == null or w.f == null:
		return null
	var d: Variant = by_fighter.get(w.f.get_instance_id())
	return d if d is DuelWard and is_instance_valid(d) else null


## Whether `w` holds his Ward up now (package A: no stroke begins and nothing fires while it does).
static func held(w: Wizard) -> bool:
	var d := of(w)
	return d != null and d.up


## `f`'s Ward (by his body), or null.
static func of_fighter(f: Fighter) -> DuelWard:
	if f == null:
		return null
	var d: Variant = by_fighter.get(f.get_instance_id())
	return d if d is DuelWard and is_instance_valid(d) else null


## A spell met `f`'s pane at `at`: take `cost` from its durability (it breaks at 0) and return what is left (-1: no Ward).
## Installed as Knockback.ward_take (request R8: SpellPhysics.ward_contact, beam_contact's window and DuelSpells._area call
## it instead of keeping ward_hp). Package B fills it in (struck, broken, the recoil, WardFx.hit).
static func take(f: Fighter, _cost: float, _at: Vector3, _school: String) -> float:
	var d := of_fighter(f)
	return d.hp if d != null else -1.0


## Package B: set Knockback.ward_check, rune_ward_check and ward_take to this file's statics. Called by DuelMatch after each
## round's court is built (the statics outlive a court).
static func install_hooks() -> void:
	pass


## What the HUD's Ward arc shows: {up, hp, max, broken_left_s, sealed}.
func state() -> Dictionary:
	return {"up": up, "hp": hp, "max": Tuning.f("defense.ward_durability"), "broken_left_s": maxf(0.0, broken_until - clock), "sealed": sealed}


## The final test seals it (DuelMatch): lowered at once and never raised again this round.
func seal(on: bool) -> void:
	sealed = on
	if on:
		up = false


func _exit_tree() -> void:
	if wizard != null and is_instance_valid(wizard) and wizard.f != null and by_fighter.get(wizard.f.get_instance_id()) == self:
		by_fighter.erase(wizard.f.get_instance_id())

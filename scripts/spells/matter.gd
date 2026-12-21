class_name Matter
extends Node
## The state of matter in the courtyard (docs/DESIGN.md "החלטות על פיזיקה והרס": elements are states of matter, not
## animations; everything has a temperature, a wetness and a charge). One per courtyard (Courtyard.build), host-authoritative.
##
## Phase-3 skeleton (task P3-1):
##   - Burning and stone run here, every physics step, for every wizard in a fixed order (by slot): Fire.tick(f, dt, true)
##     and Stone.tick(f, dt). In Wrecksmith only its Match called them (match.gd:1682, 1861) and Ordan has no Match, so until
##     now nothing burned in the courtyard: a fire spot set on a robe stayed a mark and never ate in.
##   - Element state on body parts (a sidecar keyed by the part's instance id: wet, heat, cold, charge; VoxelPart is not
##     changed) and on props (keyed by Breakable.pid: heat, wet, burning, burn_frac, char), relaxed toward nothing every
##     matter.tick_every steps (30 Hz), props by pid. Floor cells and clouds are declared for task P3-4 (empty here).
##   - What states do together lives only here (data/interactions.json "matter_rules", task P3-4); the one rule of this
##     skeleton: a part wet past matter.douse_wet no longer burns (Throwables.douse, throwables.gd:2042).

static var current: Matter = null

var court: Node = null           # whose `wizards` (Wizard, by slot) are ticked
var fighters: Array = []         # and any other Fighter added by hand (tests), in the order added
var parts := {}                  # part instance id -> {"part", "wet", "heat", "cold", "charge"}
var props := {}                  # Breakable.pid -> {"heat", "wet", "burning", "burn_frac", "char"}
var cells := {}                  # Vector3i -> {heat, wet, fuel, ice, mud, dust} (task P3-4)
var clouds: Array = []           # {centre, radius, density, kind, t} (task P3-4)
var ticks := 0
var last_us := 0                 # what the last step cost (µs), for the budget probes
var surface := preload("res://scripts/spells/prop_fire.gd").new()
var fire_ticks := 0              # Fire.tick calls made (tests: burning is on)


static func attach(holder: Node) -> Matter:
	var m := Matter.new()
	m.name = "Matter"
	m.court = holder
	holder.add_child(m)
	return m


func _ready() -> void:
	current = self
	process_physics_priority = 11   # (after Combat's blows and HitQueue's of the step)


func _exit_tree() -> void:
	if current == self:
		current = null


func add_fighter(f: Fighter) -> void:
	if f != null and not fighters.has(f):
		fighters.append(f)


## Every wizard's body in the fixed order: the court's wizards by slot, then the ones added by hand.
func all_fighters() -> Array:
	var out := []
	if court != null and is_instance_valid(court):
		var ws = court.get("wizards")
		if ws is Array:
			var sorted: Array = (ws as Array).filter(func(w): return is_instance_valid(w) and w.get("f") != null)
			sorted.sort_custom(func(a, b): return int(a.get("slot")) < int(b.get("slot")))
			for w in sorted:
				out.append(w.get("f"))
	for f in fighters:
		if is_instance_valid(f) and not out.has(f):
			out.append(f)
	return out


func _physics_process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	var eaten := {"removed": []}
	for f in all_fighters():
		var fi: Fighter = f
		if not is_instance_valid(fi):
			continue
		if _any_spots(fi):
			# (What the burn and the frostbite eat away falls as crumbs, never vanishes: HitChips.crumbs.)
			(eaten.removed as Array).append_array(Fire.tick(fi, dt, true).get("removed", []))
			fire_ticks += 1
		if fi.stone_n > 0:
			Stone.tick(fi, dt)
	HitChips.crumbs(eaten, dt)
	ticks += 1
	var every := maxi(1, Tuning.i("matter.tick_every"))
	if ticks % every == 0:
		_relax(dt * float(every))
		surface.tick(self, dt * float(every))
	last_us = Time.get_ticks_usec() - t0


static func _any_spots(f: Fighter) -> bool:
	for p in f.parts:
		if is_instance_valid(p) and not p.spots.is_empty():
			return true
	return false


# ------------------------------------------------------------------------------------------------ parts

## The part's element state (made on first touch).
func state_of(part: VoxelPart) -> Dictionary:
	var k := part.get_instance_id()
	if not parts.has(k):
		parts[k] = {"part": part, "wet": 0.0, "heat": 0.0, "cold": 0.0, "charge": 0.0}
	return parts[k]


## What is on a part now (zeros if nothing): {wet, heat, cold, charge}.
func read(part: VoxelPart) -> Dictionary:
	var s: Dictionary = parts.get(part.get_instance_id(), {})
	return {"wet": float(s.get("wet", 0.0)), "heat": float(s.get("heat", 0.0)), "cold": float(s.get("cold", 0.0)), "charge": float(s.get("charge", 0.0))}


## Adds `amount` of `key` (heat, cold, charge, wet) to a part.
func add_part(part: VoxelPart, key: String, amount: float) -> void:
	if part == null or not is_instance_valid(part):
		return
	var s := state_of(part)
	match key:
		"wet":
			s.wet = clampf(float(s.wet) + amount, 0.0, 1.0)
		"heat":
			s.heat = clampf(float(s.heat) + amount, -1.0, 1.5)
		"cold":
			s.cold = clampf(float(s.cold) + amount, 0.0, 1.5)
		"charge":
			s.charge = clampf(float(s.charge) + amount, -1.0, 1.0)


## Water on a part: it gets wet, and wet enough it no longer burns.
func wet_part(part: VoxelPart, amount: float) -> void:
	add_part(part, "wet", amount)
	if float(state_of(part).wet) >= Tuning.f("matter.douse_wet"):
		douse_part(part)


## The fire (and acid) on a part put out at once (Throwables.douse, throwables.gd:2042: the flames already in the air go
## with it, what burned cools to char). True when anything was burning.
static func douse_part(p: VoxelPart) -> bool:
	ClothLayer.douse(p)   # (the fire on his cloth there goes out too)
	if p.spots.is_empty():
		return false
	var keep: Array = p.spots.filter(func(s): return s.kind != "fire" and s.kind != "acid")
	if keep.size() == p.spots.size():
		return false
	p.spots = keep
	p.set_flames(false)
	p.set_poison(false)
	for fx_node in [p.flames, p.poison_fx]:
		if fx_node and is_instance_valid(fx_node):
			fx_node.visible = false
	Fire.cool(p)
	return true


# ------------------------------------------------------------------------------------------------ props

## A prop's element state (made on first touch), keyed by its pid (the same on every peer).
func contact_prop(b: Breakable, at: Vector3, school: String, mix: Variant = null, cast_heat := NAN) -> void:
	if not is_instance_valid(b) or b.kind not in ["wood", "paper", "cloth", "straw"]:
		return
	var el := Grammar.element(school)
	var h := cast_heat if is_finite(cast_heat) else float(el.get("heat", 0.0))
	var w := float(el.get("wet", 0.0))
	if is_instance_valid(mix):
		h = mix.heat
		w = mix.wet
	surface.contact(self, b, at, h, w)


func obscures(a: Vector3, b: Vector3) -> bool:
	return clouds_obscure(clouds, a, b)


## The replica keeps its visible clouds separate from the frozen simulation.
static func clouds_obscure(visible_clouds: Array, a: Vector3, b: Vector3) -> bool:
	for v: Dictionary in visible_clouds:
		var point := Geometry3D.get_closest_point_to_segment(v.centre, a, b)
		if point.distance_to(v.centre) < float(v.radius) * float(v.density):
			return true
	return false


func prop_state(b: Breakable) -> Dictionary:
	if not props.has(b.pid):
		props[b.pid] = {"heat": 0.0, "wet": 0.0, "burning": false, "burn_frac": 0.0, "char": 0.0}
	return props[b.pid]


# ------------------------------------------------------------------------------------------------ the slow step

## Heat and cold go back toward nothing, wet dries (parts in the order they were first touched, props by pid); a part
## freed or with nothing left on it is forgotten.
func _relax(dt: float) -> void:
	var k := Tuning.f("matter.heat_relax_per_s") * dt
	var dry := Tuning.f("matter.dry_per_s") * dt
	var gone := []
	for key in parts:
		var s: Dictionary = parts[key]
		if not is_instance_valid(s.part):
			gone.append(key)
			continue
		s.heat = move_toward(float(s.heat), 0.0, k)
		s.cold = move_toward(float(s.cold), 0.0, k)
		s.wet = move_toward(float(s.wet), 0.0, dry)
		if float(s.heat) == 0.0 and float(s.cold) == 0.0 and float(s.wet) == 0.0 and float(s.charge) == 0.0:
			gone.append(key)
	for key in gone:
		parts.erase(key)
	var pids: Array = props.keys()
	pids.sort()
	for pid in pids:
		var ps: Dictionary = props[pid]
		ps.heat = move_toward(float(ps.heat), 0.0, k)
		ps.wet = move_toward(float(ps.wet), 0.0, dry)


## The host's state for the net and the determinism hash (numbers only).
func to_dict() -> Dictionary:
	var ps := []
	for key in parts:
		var s: Dictionary = parts[key]
		if is_instance_valid(s.part):
			ps.append([String((s.part as VoxelPart).part_name), snappedf(float(s.wet), 0.001), snappedf(float(s.heat), 0.001), snappedf(float(s.cold), 0.001), snappedf(float(s.charge), 0.001)])
	var pr := {}
	for pid in props:
		pr[str(pid)] = (props[pid] as Dictionary).duplicate()
	return {"parts": ps, "props": pr, "cells": cells.size(), "clouds": clouds.size()}

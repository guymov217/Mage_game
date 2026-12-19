class_name LightPool
extends Node3D
## The light-flash manager (bible 1.1 "Light", 6.10): every effect light goes through here, and there are never more than
## the budget (6 in a 1v1; 4 at low graphics). Each light lives on its own curve (attack frames, then a hold or an
## exponential decay with tau, a life), is short, falloff-limited (omni attenuation 2, range capped) and coloured by its
## school but VALUE-CAPPED (energy capped; the colour lifted 30% toward white so the stone is never made more saturated
## than the magic: C3, effects polish item 1).
## Priority (vfx.light.priority): the local player's incoming threat > Ward > release > impact > orb > travel > tail.
## A new light steals the lowest-priority, oldest light when the pool is full, never one of higher priority.
## Pure logic plus a fixed set of OmniLight3D nodes (made once; no light per spawn). tick(dt) once per rendered frame.

var budget := 6
var slots: Array = []              # active lights: Dictionary each (see request)
var nodes: Array = []              # OmniLight3D, budget of them
var refused := 0                   # requests that found no slot (tests, the clutter report)
var stolen := 0
var _next_id := 1
var _fps := 60.0
var _white := 0.3
var _cap := 1.8
var _range_cap := 3.0
var _atten := 2.0
var _prio := {}


func _init(low_graphics := false) -> void:
	name = "LightPool"
	budget = VfxData.i("vfx.light.budget_low") if low_graphics else VfxData.i("vfx.light.budget")
	_fps = VfxData.f("vfx.fps_ref")
	_white = VfxData.f("vfx.light.white_lerp")
	_cap = VfxData.f("vfx.light.energy_cap")
	_range_cap = VfxData.f("vfx.light.range_cap_m")
	_atten = VfxData.f("vfx.light.attenuation")
	_prio = VfxData.dict("vfx.light.priority")
	for k in budget:
		var l := OmniLight3D.new()
		l.name = "FxLight%d" % k
		l.visible = false
		l.shadow_enabled = false
		l.omni_attenuation = _atten
		l.light_specular = 0.4
		nodes.append(l)
		add_child(l)


## A light of `kind` (release, impact, orb, travel, tail, ward, threat) at `pos`, in `color`, with the school's `energy`
## and `range_m`. opts: flicker_hz, flicker_amp, mult (overrides the curve's). Returns a handle (> 0), or -1 refused.
func request(kind: String, color: Color, energy: float, range_m: float, pos: Vector3, opts := {}) -> int:
	if energy <= 0.0 or range_m <= 0.0:
		return -1
	var curve: Dictionary = VfxData.dict("vfx.light.curve." + kind)
	if curve.is_empty():
		curve = VfxData.dict("vfx.light.curve.tail")
	var prio := int(_prio.get(kind, 0))
	if slots.size() >= budget:
		var victim := -1
		for k in slots.size():
			var s: Dictionary = slots[k]
			if int(s.prio) > prio:
				continue
			if victim < 0 or int(s.prio) < int(slots[victim].prio) or (int(s.prio) == int(slots[victim].prio) and int(s.id) < int(slots[victim].id)):
				victim = k
		if victim < 0:
			refused += 1
			return -1
		slots.remove_at(victim)
		stolen += 1
	var id := _next_id
	_next_id += 1
	slots.append({"id": id, "kind": kind, "prio": prio, "color": color, "energy": energy, "range": range_m, "pos": pos,
		"t": 0.0, "attack": float(curve.get("attack", 0)) / _fps, "tau": float(curve.get("tau_s", 0.0)),
		"life": float(curve.get("life_s", 0.0)), "mult": float(opts.get("mult", curve.get("mult", 1.0))),
		"flicker_hz": float(opts.get("flicker_hz", 0.0)), "flicker_amp": float(opts.get("flicker_amp", 0.0)),
		"released": -1.0, "dim": 1.0, "out": 0.0})
	return id


func alive(handle: int) -> bool:
	return _find(handle) >= 0


func move(handle: int, pos: Vector3) -> void:
	var k := _find(handle)
	if k >= 0:
		slots[k].pos = pos


func set_energy(handle: int, energy: float) -> void:
	var k := _find(handle)
	if k >= 0:
		slots[k].energy = energy


func set_dim(handle: int, d: float) -> void:
	var k := _find(handle)
	if k >= 0:
		slots[k].dim = d


## A held light (orb, travel) lets go: it fades out over a few frames (C4), never pops.
func release(handle: int) -> void:
	var k := _find(handle)
	if k >= 0 and float(slots[k].released) < 0.0:
		slots[k].released = float(slots[k].t)


func _find(handle: int) -> int:
	for k in slots.size():
		if int(slots[k].id) == handle:
			return k
	return -1


## The energy a light shows at its age (the curve x flicker x dim, capped).
func energy_of(s: Dictionary) -> float:
	var t := float(s.t)
	var a := float(s.attack)
	var c := 1.0
	if a > 0.0 and t < a:
		c = t / a
	elif float(s.tau) > 0.0:
		c = exp(-(t - a) / float(s.tau))
	if float(s.released) >= 0.0:
		var pop := VfxData.f("vfx.pop_frames") / _fps
		c *= clampf(1.0 - (t - float(s.released)) / pop, 0.0, 1.0)
	var fl := 1.0
	if float(s.flicker_amp) > 0.0:
		var q := floorf(t * VfxData.f("vfx.texture_step_hz")) / VfxData.f("vfx.texture_step_hz")
		fl = 1.0 + float(s.flicker_amp) * sin(TAU * float(s.flicker_hz) * q + float(s.id))
	return minf(_cap, float(s.energy) * float(s.mult) * c * fl * float(s.dim))


func expired(s: Dictionary) -> bool:
	var t := float(s.t)
	if float(s.life) > 0.0 and t >= float(s.life):
		return true
	if float(s.released) >= 0.0 and t - float(s.released) >= VfxData.f("vfx.pop_frames") / _fps:
		return true
	return false


## Once per rendered frame: ages the lights, drops the spent, drives the nodes. `hold`: a hitstop freezes the curves.
func tick(dt: float, hold := false) -> void:
	var k := 0
	while k < slots.size():
		var s: Dictionary = slots[k]
		if not hold:
			s.t = float(s.t) + dt
		if expired(s):
			slots.remove_at(k)
			continue
		s.out = energy_of(s)
		k += 1
	for n in nodes.size():
		var l: OmniLight3D = nodes[n]
		if n < slots.size():
			var s: Dictionary = slots[n]
			l.visible = true
			if l.is_inside_tree():
				l.global_position = s.pos
			else:
				l.position = s.pos
			l.light_color = (s.color as Color).lerp(Color.WHITE, _white)
			l.light_energy = float(s.out)
			l.omni_range = minf(float(s.range), _range_cap)
		else:
			l.visible = false


func active() -> int:
	return slots.size()


func clear() -> void:
	slots.clear()
	for l: OmniLight3D in nodes:
		l.visible = false

extends "res://scripts/duel/pairs/measured_cast.gd"
## The globe stays around the moving upper body. It cannot carry anyone,
## steal control, obscure the reticle or consume a passing missile.
const Lens := preload("res://scripts/duel/pairs/tear_lens.gd")
const SHELL := &"measure_globe"
var shells := {}
var _globe_room: CreatureDirector
var _closing_trial := {}
var _closing_cast := {}


func start() -> void:
	court.hits.landed.connect(_puncture)
	super()


func received(f: Fighter, p: VoxelPart, at: Vector3, _d: Vector3, k: float) -> void:
	var big := k > Tuning.f("combo.engulf.min_scale")
	soak(f, p, at, big)
	if not big or f.has_meta(SHELL):
		note("splash")
		return
	var id := f.get_instance_id()
	var feet := spec.form == "rune"
	var shell := {"f":f, "id":id, "p":p if feet or f is Creature else f.torso, "born":age,
		"end":age + Tuning.f("combo.engulf.hold_s"), "foot":feet, "k":k, "view":null, "filter":null}
	if f is Creature and trial_id > 0 and not is_instance_valid(_globe_room):
		_globe_room = home.room.d
		_globe_room.impact_landed.connect(_room_puncture)
	shells[id] = shell
	f.set_meta(SHELL, get_instance_id())
	if not feet and not f is Creature and home.room.mine(f) and DisplayServer.get_name() != "headless":
		var lens := Lens.new()
		lens.setup(f.slot, quiet)
		add_child(lens)
		shell.view = lens
		# Own just this one filter on the local combat bus. Neither the
		# music bus, system volume, nor any other effect is modified.
		var bus := AudioServer.get_bus_index(&"SFX")
		if bus >= 0:
			var filter := AudioEffectLowPassFilter.new()
			filter.cutoff_hz = 3250.0 if quiet else 1740.0
			AudioServer.add_bus_effect(bus, filter)
			shell.filter = filter
	note("engulfed", f)
	cue("rain_fall", at)


func _where(q: Dictionary) -> Vector3:
	var p: VoxelPart = q.p
	var at := p.global_position
	if not q.foot and not q.f is Creature and is_instance_valid(q.f.head) and not q.f.head.missing and not q.f.head.severed:
		at = at.lerp(q.f.head.global_position, 0.58)
	return at


func _burst_shell(q: Dictionary, icy := false) -> void:
	if not shells.erase(q.id):
		return
	var owned: bool = is_instance_valid(q.f) and q.f.get_meta(SHELL, 0) == get_instance_id()
	if owned:
		q.f.remove_meta(SHELL)
	if is_instance_valid(q.view):
		q.view.hide()
		q.view.queue_free()
	if is_instance_valid(q.filter):
		var bus := AudioServer.get_bus_index(&"SFX")
		if bus >= 0:
			for i in AudioServer.get_bus_effect_count(bus):
				if AudioServer.get_bus_effect(bus, i) == q.filter:
					AudioServer.remove_bus_effect(bus, i)
					break
	if retired or not owned or not is_instance_valid(q.p) or not is_instance_valid(q.f) or not BodyStep.hostile(self, q.f) or q.p.fighter != q.f:
		return
	var at := _where(q)
	flare(at, 1.28)
	if icy:
		if eligible(q.f) and mobile(q.f) and is_instance_valid(q.f.torso):
			var span := control(q.f, 0.42)
			if span > 0.0:
				freeze(q.f, [q.f.torso], span, at, 0.53)
	else:
		pool(ground(at), float(cfg.span_m))
	note("popped", q.id)


func _room_puncture(h: HitEvent, f: Creature, p: VoxelPart, result: Dictionary, trial: int) -> void:
	if trial == trial_id or not is_instance_valid(f):
		return
	var id := f.get_instance_id()
	if shells.has(id):
		_puncture(h, f, p, result)
		if trial > 0 and frozen(f) != null:
			_closing_trial[id] = trial
	elif frozen(f) != null and trial != _closing_trial.get(id, -1):
		_on_ice(h, f, p, result)


func _can_puncture(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> bool:
	if retired or not BodyStep.hostile(self, f) or not home.can_hit(f) or not is_instance_valid(p) or p.fighter != f:
		return false
	if h.get_meta(&"measured_cast", 0) == get_instance_id() or h.kind == "burn" or h.momentum() <= 0.0:
		return false
	return not result.is_empty() and not result.get("blocked", false) and not result.get("stopped", false) \
		and not result.get("clot", false) and not result.get("cocoon", false) and not result.get("stone", false)


func _puncture(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if not _can_puncture(h, f, p, result):
		return
	var q: Dictionary = shells.get(f.get_instance_id(), {})
	if not q.is_empty():
		# A single icy follow-up can close the shell but not also crack it.
		if h.school == "ice":
			h.set_meta(&"closed_globe", get_instance_id())
			if h.has_meta(&"cast"):
				_closing_cast[f.get_instance_id()] = h.get_meta(&"cast")
		_burst_shell(q, h.school == "ice")


func _on_ice(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if h.get_meta(&"closed_globe", 0) == get_instance_id() or not _can_puncture(h, f, p, result):
		return
	# A Burst shares its cast dictionary across its separate pieces.
	if h.has_meta(&"cast") and is_same(h.get_meta(&"cast"), _closing_cast.get(f.get_instance_id())):
		return
	var shell := frozen(f)
	if shell != null:
		_crack.call_deferred(shell, h.velocity.normalized())


func _crack(m: Rime, way: Vector3) -> void:
	if not retired and BodyStep.hostile(self, m.f) and home.can_hit(m.f):
		super(m, way)


func setup_site(q: Dictionary) -> void:
	if spec.form in ["bolt", "burst"]:
		q.end = age + 0.11
		if q.measure < Tuning.f("combo.engulf.min_scale") or shells.is_empty():
			pool(q.at, q.r)
	elif spec.form in ["rune", "nova", "imbue"]:
		q.end = age + 0.93


func upkeep(_dt: float) -> void:
	for q: Dictionary in shells.values():
		if age >= float(q.end) or not is_instance_valid(q.f) or not BodyStep.hostile(self, q.f) or q.f.get_meta(SHELL, 0) != get_instance_id() or not is_instance_valid(q.p) or q.p.fighter != q.f or q.p.missing or q.p.severed:
			_burst_shell(q)
		elif is_instance_valid(q.view):
			var tau := clampf((age - q.born) / Tuning.f("combo.engulf.hold_s"), 0.0, 1.0)
			q.view.level((0.27 if quiet else 0.61) * minf(1.0, sin(tau * PI) * 3.0), age - q.born)


func cold(at: Vector3, r: float) -> void:
	cold_carrier(at, r, null)


func cold_carrier(at: Vector3, r: float, direct: Fighter) -> void:
	disperse(at, r)
	for q: Dictionary in shells.values():
		if q.f == direct or not is_instance_valid(q.p) or not home.can_hit(q.f) or not BodyStep.hostile(self, q.f):
			continue
		var centre := _where(q)
		if centre.distance_to(at) < r + 0.48 and sees(at, centre):
			_burst_shell(q, true)


func flame(at: Vector3, r: float) -> void:
	melt(at, r)


func reverse_at(at: Vector3, r: float) -> void:
	for q: Dictionary in shells.values():
		if is_instance_valid(q.p) and _where(q).distance_to(at) < r + 0.48:
			_burst_shell(q)


func extra() -> bool:
	return not shells.is_empty()


func stop_all() -> void:
	if is_instance_valid(_globe_room) and _globe_room.impact_landed.is_connected(_room_puncture):
		_globe_room.impact_landed.disconnect(_room_puncture)
	for q: Dictionary in shells.values():
		_burst_shell(q)


func details(out: Array) -> void:
	for q: Dictionary in shells.values():
		if is_instance_valid(q.p) and is_instance_valid(q.f):
			Dial.globe(out, _where(q), 0.44 if q.foot else 0.59, 0.0 if quiet else age - q.born)

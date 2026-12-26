extends "res://scripts/duel/pairs/pair_forms.gd"
const Art := preload("res://scripts/duel/pairs/sting_art.gd")
var poles := []
var arcs := []
var _pending := false
var _counter := {}
var _next := 0.0
var _beats := {}


func release_look() -> Dictionary:
	return {"chunks":[Art.GOLD, Art.INK], "sparks":[Art.WHITE, Art.GOLD], "light":Art.INK, "n":14}


func bolt() -> void:
	_pending = true
	cue("hand_out", ev.tip)


func burst() -> void:
	_pending = true
	cue("hand_out", ev.tip)


func nova() -> void:
	_pending = true
	cue("charge_hum_rise", feet_point())


func wall() -> void:
	poles = row(int(cfg.wall_n), float(cfg.wall_half_m))
	if not poles.is_empty():
		lasting = true
		_next = float(cfg.arm_s)
		cue("charge_hum_rise", poles[poles.size() / 2])


func raise() -> void:
	var base := spot_ahead()
	if base.is_finite():
		poles.append(base)
		lasting = true
		_next = float(cfg.arm_s)
		cue("fuse_light", base)


func rune() -> void:
	var base := spot_ahead()
	if base.is_finite():
		set_trap(base, float(cfg.rune_m))
		cue("rune_carve", base)


func imbue() -> void:
	set_coat(_shed)
	cue("fuse_light", ev.tip)


func _shed(h: HitEvent, part: VoxelPart) -> void:
	if retired or not is_instance_valid(part):
		return
	coat = 0.0
	_counter = {"at":part.global_position, "slot":h.caster_id}
	note("shed")


func hazard(at: Vector3) -> Vector3:
	for foot: Vector3 in poles:
		if at.distance_to(foot) <= (float(cfg.rod_m) if spec.form == "raise" else 1.6):
			return foot
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not arcs.is_empty():
		return [{"at":arcs.back().b, "c":Art.GOLD, "e":2.15, "r":2.45}]
	if not poles.is_empty():
		return [{"at":poles[poles.size() / 2] + UP, "c":Art.INK, "e":1.75, "r":2.8}]
	return []


var coils := []
var droops := []
var _tried := {}


func start() -> void:
	var pens: Array = duel.inputs if duel != null else [court.caster]
	for ci: CasterInput in pens:
		if is_instance_valid(ci):
			ci.stroke_started.connect(_draw.bind(ci))
	super()


func busy() -> bool:
	return _pending or not _counter.is_empty() or not arcs.is_empty() or not poles.is_empty() or not coils.is_empty() or not droops.is_empty()


func _draw(hand: int, _lock: Vector3, ci: CasterInput) -> void:
	if retired or not home.live() or not is_instance_valid(ci.wizard):
		return
	var f := ci.wizard.f
	var side := CastBody.side_of(hand)
	var w := f.weapons.get(side) as Weapon
	if not is_instance_valid(w):
		return
	for q: Dictionary in coils.duplicate():
		if q.w != w or not q.armed or age >= q.ends:
			continue
		var beam_on := _lit(q)
		var caught := _zap(q, f, side)
		if caught or (beam_on and q.tripped):
			ci.cancel("sting")
			note("cut", f)
		if not beam_on:
			coils.erase(q)
		return


func _lit(q: Dictionary) -> bool:
	return spec.form == "beam" and held >= 0.0 and age - q.seen <= float(cfg.beam_step_s) * 1.6


func _zap(q: Dictionary, f: Fighter, side: String) -> bool:
	if not home.can_hit(f) or DuelDodge.passing(f):
		return false
	var p: VoxelPart = q.p
	if side != "" and not f is Creature:
		p = f.arm[side].fore
	if not is_instance_valid(p) or p.missing or p.severed:
		return false
	var start: Vector3 = q.w.tip_world() if is_instance_valid(q.w) else p.global_position + UP * 0.08
	var end := p.global_position
	arcs.append({"a":start, "b":end, "born":age})
	cue("fuse_spit", end)
	var id := f.get_instance_id()
	if _tried.has(id):
		return false
	_tried[id] = true
	var share_k := Tuning.f("combo.payload_share")
	var h := blow(f, p, end, Vector3.DOWN, budget * float(cfg.shock_k) * share_k, "lightning", "burn", 0.06)
	if h != null:
		h.set_meta(&"school_trial", true)
		h.set_meta(&"bone_safe", true)
		h.charge_e = share_k
	note("snap", f)
	var span := float(Tuning.value("lab.pulse").limp_s) * share_k * float(home.room.dazes(f))
	if span <= 0.0 or Knockback.guarded(f) or not RuneTrap.claim_control(f, span):
		return false
	q.tripped = true
	if side == "" or f is Creature:
		f.stagger = maxf(f.stagger, span)
	else:
		p.flinch_t = maxf(p.flinch_t, span)
		droops.append({"p":p, "ends":age + span})
	note("limp", side)
	return true


func _charge(w: Weapon, f: Fighter, p: VoxelPart, side: String, at: Vector3, from: Vector3) -> void:
	var grip := Tuning.f("combo.sting.grip_s")
	if spec.form == "imbue":
		grip = 0.0
	coils.append({"w":w, "p":p, "owner":f, "side":side, "start":at, "from":from,
		"item":is_instance_valid(w), "armed":false, "born":age, "ready":age + grip,
		"tip":w.tip_world() if is_instance_valid(w) else at, "seen":age, "tripped":false,
		"ends":age + grip + Tuning.f("combo.sting.hold_s")})
	note("grip", at)
	cue("hand_out", at)


func _grasp(f: Fighter, from: Vector3, hit: VoxelPart, side := "") -> bool:
	if not home.can_hit(f) or f == source or DuelDodge.passing(f) or not is_instance_valid(hit):
		return false
	var boot := spec.form == "rune"
	var p := leg(f) if boot else hit
	var w: Weapon
	if not f is Creature and not boot:
		if side == "":
			side = "R" if is_instance_valid(f.weapons.get("R")) else "L"
		w = f.weapons.get(side)
		if is_instance_valid(w):
			p = f.arm[side].fore
		else:
			side = ""
	if not is_instance_valid(p) or p.severed or p.missing:
		return false
	var at := w.grip_world() if is_instance_valid(w) else p.global_position
	if not sees(from, at):
		return false
	var dir := from.direction_to(at)
	if dir.is_zero_approx():
		dir = flat_aim()
	if warded(f, dir, at, "telekinesis"):
		return false
	var key := w.get_instance_id() if is_instance_valid(w) else f.get_instance_id()
	if _beats.has(key):
		if spec.form == "beam":
			for q: Dictionary in coils:
				if q.w == w and q.owner == f:
					q.seen = age
					q.ends = maxf(q.ends, age + Tuning.f("combo.sting.hold_s"))
		return false
	_beats[key] = true
	var j := maxf(Tuning.f("combo.min_body_impact"), budget * float(cfg.grip_k))
	var h := blow(f, p, p.global_position, dir, j, "telekinesis", "blunt", float(cfg.heat))
	if h == null:
		return false
	# Grip only the wand. Default telekinesis would immobilise the whole
	# body, granting immunity before the trapped wrist could ever snap.
	h.set_meta(&"mark_motion", "lightning")
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.pit_m))
	var away := dir.slide(UP).normalized()
	pay_off(f, (flat_aim() if away.is_zero_approx() else away) + UP * 0.12, float(cfg.recoil_mps),
		{"kind":"smoulder", "top":0.39, "climb_s":0.18, "burn_s":0.36, "linger_s":0.59}, "lightning")
	_charge(w, f, p, side, at, from)
	return true


func _ray(a: Vector3, dir: Vector3) -> void:
	var reach := by_size("reach_m")
	var hit := SpellPhysics.beam_contact(a, a + dir * reach, source)
	if not hit.is_empty() and a.distance_to(hit.at) <= reach and hit.get("fighter") != null:
		_grasp(hit.fighter, a, hit.part)


func _wave() -> void:
	var radial := spec.form == "nova"
	var at := source.torso.global_position if radial else ev.tip
	var r := float(cfg.nova_m) if radial else float(cfg.burst_m)
	var left := 3
	for item: Array in near(at, r):
		var f: Fighter = item[0]
		if not radial and flat_aim().angle_to(at.direction_to(f.torso.global_position).slide(UP)) > deg_to_rad(float(cfg.fan_deg)):
			continue
		var sides := []
		if not f is Creature:
			for side: String in ["R","L"]:
				if is_instance_valid(f.weapons.get(side)):
					sides.append(side)
		for side: String in (sides if not sides.is_empty() else [""]):
			if _grasp(f, at, item[2], side):
				left -= 1
			if not radial and left <= 0:
				return
	if not radial:
		return
	# The weapon can be on the floor at the time of the nova.
	for obj in court.find_children("*", "RigidBody3D", true, false):
		var w := obj as Weapon
		if w == null or is_instance_valid(w.holder) or at.distance_to(w.global_position) > r or not sees(at, w.global_position):
			continue
		if w.vox.any(func(v): return String(v[3]) in ["iron", "steel", "gold", "bronze", "metal"]):
			_charge(w, null, null, "", w.grip_world(), at)


func _gate() -> void:
	var rod := spec.form == "raise"
	var reach := float(cfg.rod_m) if rod else float(cfg.gate_m)
	for foot: Vector3 in poles:
		var at := foot + UP * (float(cfg.rod_height_m) if rod else 1.06)
		for item: Array in near(foot + UP * 0.82, reach):
			var f: Fighter = item[0]
			if not f is Creature:
				var w := (f.weapons.get("R") if f.weapons.get("R") != null else f.weapons.get("L")) as Weapon
				if w != null:
					var dir := w.grip_world().direction_to(w.tip_world())
					var toward := w.grip_world().direction_to(foot + UP)
					if rod and dir.angle_to(toward) > deg_to_rad(float(cfg.rod_aim_deg)) and flat_gap(f, foot) > 2.08:
						continue
					if not rod and flat_gap(f, foot) > reach and w.tip_world().distance_to(at) > reach:
						continue
			_grasp(f, at, item[2])


func _stone(a: Vector3, b: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var r := float(cfg.tip_m)
	for d: Vector3 in [Vector3.DOWN, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, UP]:
		var q := PhysicsRayQueryParameters3D.create(a, b + d * r, MASK)
		var hit := space.intersect_ray(q)
		a = b
		if hit.is_empty():
			continue
		var prop := SolidPieces.breakable_of(hit.collider)
		if prop == null or prop.kind in ["earth", "stone", "rock", "brick"]:
			return hit.position
	return Vector3.INF


func _ground(q: Dictionary, at: Vector3) -> void:
	arcs.append({"a":q.tip, "b":at, "born":age})
	splash(at, UP, 12, 1.85, 0.037, [Art.GOLD, Art.WHITE], 1.18)
	coils.erase(q)
	note("grounded", at)
	cue("impact_earth", at)


func _tick(q: Dictionary, dt: float) -> void:
	var w := q.w as Weapon
	var p := q.p as VoxelPart
	if age >= q.ends or (q.item and not is_instance_valid(w)) or (not q.item and not is_instance_valid(p)):
		coils.erase(q)
		return
	if not q.armed:
		if age < q.ready:
			if is_instance_valid(w) and is_instance_valid(p) and not p.freeze:
				var delta: Vector3 = q.start - w.grip_world()
				p.apply_central_impulse((delta * 4.0).limit_length(0.62) * dt * p.mass * 9.0)
			return
		q.armed = true
		if not q.item:
			q.start = p.global_position
		cue("charge_hum_rise", q.tip)
		note("armed", q.tip)
		if spec.form == "imbue":
			_zap(q, q.owner, q.side)
			coils.erase(q)
			return
	if not q.item:
		if not home.can_hit(q.owner) or p.severed or p.missing:
			coils.erase(q)
		elif (p.global_position - (q.start as Vector3)).slide(UP).length() >= float(cfg.step_m):
			_zap(q, q.owner, "")
			coils.erase(q)
		return
	var tip := w.tip_world()
	var foot := _stone(q.tip, tip)
	q.tip = tip
	if foot.is_finite():
		_ground(q, foot)
		return
	var f := w.holder as Fighter
	if f == null:
		q.owner = null
		return
	var side := "R" if f.weapons.get("R") == w else "L"
	if q.owner != f or side != q.side:
		_zap(q, f, side)
		coils.erase(q)


func work(dt: float) -> void:
	arcs = arcs.filter(func(q): return age - q.born < float(cfg.flash_s))
	if retired or not home.live():
		poles.clear()
		coils.clear()
		droops.clear()
		_counter.clear()
		_pending = false
		held = -1.0
		return
	if _pending:
		_pending = false
		if spec.form == "bolt":
			_ray(ev.tip, ev.aim_dir)
		else:
			_wave()
	if held >= 0.0:
		var beam_ray := stream(dt)
		if not beam_ray.is_empty() and age >= _next:
			_next = age + float(cfg.beam_step_s)
			_ray(beam_ray.from, beam_ray.dir)
	if not _counter.is_empty():
		for item: Array in near(_counter.at, float(cfg.grab_m)):
			var f: Fighter = item[0]
			if f is Creature or f.slot == _counter.slot:
				_grasp(f, _counter.at, item[2])
				break
		_counter.clear()
	if age >= spec.duration_s:
		poles.clear()
	if not poles.is_empty() and age >= _next:
		_next = age + float(cfg.gate_step_s)
		_gate()
	var victim := sprung()
	if victim != null:
		var base: Vector3 = trap.at
		trap.clear()
		_grasp(victim, base + UP * 0.08, victim.torso)
	for q: Dictionary in coils.duplicate():
		_tick(q, dt)
	droops = droops.filter(func(q): return is_instance_valid(q.p) and age < q.ends and not q.p.missing and not q.p.severed)
	for q: Dictionary in droops:
		var p: VoxelPart = q.p
		if not p.freeze:
			p.apply_central_impulse(Vector3.DOWN * dt * p.mass * float(cfg.wrist_mps2))


func arcane(at: Vector3, r: float) -> void:
	for q: Dictionary in coils.duplicate():
		if not q.armed and at.distance_to(q.start) <= r + 0.26:
			coils.erase(q)
			note("broken")
	poles = poles.filter(func(p): return at.distance_to(Geometry3D.get_closest_point_to_segment(at, p, p + UP * float(cfg.rod_height_m))) > r + 0.25)
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r):
		trap.clear()


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "earth":
		return
	for q: Dictionary in coils.duplicate():
		if q.armed and q.item and at.distance_to(q.tip) <= r + float(cfg.tip_m):
			_ground(q, at)

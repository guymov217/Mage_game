extends "res://scripts/duel/pairs/pair_forms.gd"
## Earth + Psychic. No invisible aim correction: the part that met the
## stone decides whether a target sees stars. Incoming wind can miss it.
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Brow := preload("res://scripts/duel/pairs/stone_brow.gd")
const Art := preload("res://scripts/duel/pairs/starfall_art.gd")
var rack := []
var rain := []
var dizzy := []
var pillar := {}
var ray := {}
var _answer := {}
var _next := 0.0
var _beam_n := 0
var _pending := false
var _aimed := {}


func busy() -> bool:
	return _pending or not _answer.is_empty() or not rack.is_empty() or not rain.is_empty() or not pillar.is_empty() or Mind.busy(self)


func release_look() -> Dictionary:
	return {"chunks":[Art.CLAY, Art.BROWN], "sparks":[Art.PINK, Art.PEARL], "light":Art.PINK, "n":16}


func _send(from: Vector3, d: Vector3, k: float, speed: float, dropping := false) -> void:
	var p := throw_body("earth", budget * k, _land.bind(k), Art.shot, from, d, speed)
	if p == null:
		return
	# Sweep by ordinary solid matter. The damage is applied once at
	# the actual point, leaving enough of the budget for a safe head hit.
	p.hits = p.bounces + 1
	p.can_sever = false
	p.g = 9.81 if dropping else 0.0
	p.g_after = 0.0


func bolt() -> void:
	var speed := spec.speed_mps if spec.speed_mps > 1.0 else float(cfg.speed_mps)
	_send(ev.tip, ev.aim_dir, 1.0, speed)
	cue("rock_roll", ev.tip)


func burst() -> void:
	var r := ev.aim_dir.cross(UP).normalized()
	if r.is_zero_approx():
		r = Vector3.RIGHT
	var k := 1.0 / 5.0
	for i in range(-1,2):
		_send(ev.tip, ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg) * i)), k, float(cfg.speed_mps))
	for pitch in [0.55, 1.0]:
		_send(ev.tip, ev.aim_dir.rotated(r, deg_to_rad(float(cfg.fan_elev_deg) * float(pitch))), k, float(cfg.speed_mps))
	cue("rock_roll", ev.tip)


func nova() -> void:
	_pending = true
	cue("chunk_rise", ev.tip)


func wall() -> void:
	lasting = true
	var width := float(cfg.wall_half_m) * 2.0 / (int(cfg.wall_n) - 1)
	for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		var h := 0.79 + 0.106 * (rack.size() % 2)
		var shape := BoxShape3D.new()
		shape.size = Vector3(width * 0.97, h, 0.29)
		var holder := CollisionShape3D.new()
		holder.shape = shape
		var b := StaticBody3D.new()
		b.collision_layer = VoxelPart.LAYER_WORLD
		b.collision_mask = 0
		b.add_child(holder)
		add_child(b)
		b.global_transform = Transform3D(Basis.looking_at(flat_aim(), UP), foot + UP * h * 0.5)
		rack.append({"body":b, "foot":foot, "at":foot + UP * 1.36, "h":h, "w":width})
	if not rack.is_empty():
		cue("chunk_rise", rack[rack.size() >> 1].foot)
	_next = float(cfg.arm_s)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		lasting = true
		pillar = {"foot":at, "at":at + UP * 0.83}
		cue("chunk_rise", at)
		_next = float(cfg.arm_s)


func imbue() -> void:
	set_coat(_shed)
	cue("chunk_rise", source.torso.global_position)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	coat = 0.0
	if not retired and is_instance_valid(p) and h.school != "air":
		_answer = {"slot":h.caster_id, "at":p.global_position}
	note("shed")


func _land(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if hit.get("fighter") != null:
		_head_impact(hit.fighter, hit.part, hit.at, hit.dir, k)
	else:
		_chips(hit.at, hit.normal)
		note("miss", hit.at)


func _chips(at: Vector3, dir: Vector3) -> void:
	splash(at, dir, 13, 2.52, 0.077, [Art.CLAY, Art.BROWN, Art.GOLD], 0.27)
	cue("rock_knock", at)


func _head_impact(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	if warded(f, dir, at, "earth"):
		return
	var first := not struck.has(f.get_instance_id())
	var skull := Brow.head(f, p, at)
	var guarded := skull and not f is Creature and (Brow.helmet(f) or Brow.soft(f))
	var scale := float(cfg.head_absorb_k) if guarded else 1.0
	var h := blow(f, p, at, dir, budget * k * float(cfg.hit_k) * scale, "earth")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"mind_cast", cast_id)
	if skull or spec.form in ["rune","beam"] or p == f.torso or k < 0.8:
		h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * sqrt(k * scale) * (0.71 if skull else 1.0))
	_chips(h.point, -dir)
	if skull:
		note("head", p)
		if guarded:
			note("cushion", p)
		if not f is Creature:
			Brow.toss(self, f, dir)
		if Mind.invert(self, f, Mind.span(self) * scale):
			dizzy.append(f)
			note("stars", f)
			cue("snow_glint", h.point)
			splash(h.point, UP, 17, 2.96, 0.061, [Art.PEARL, Art.PINK], 1.12)
	else:
		note("body_hit", p)
	var way := dir.slide(UP)
	if way.length_squared() < 0.01:
		way = flat_aim()
	way = way.normalized() + UP * (0.87 if spec.form == "raise" else 0.15)
	if first:
		var gain := float(cfg.knock_mps) * clampf(sqrt(spec.power * k * scale), 0.52, 1.12)
		pay_off(f, way, gain / Tuning.f("knockback.gain_hit"), Art.print_of(skull), "earth")


func _prepare(f: Fighter, origin: Vector3, k: float) -> bool:
	if _aimed.has(f) or not home.can_hit(f) or (not f is Creature and friend(f)):
		return false
	var top := Brow.top(f)
	var windup := float(cfg.hail_s)
	var centre := top + UP * float(cfg.drop_m)
	if not sees(origin, centre) or not sees(centre, top):
		return false
	# Telegraph the point. A runner can turn away before the rock is
	# released. Once the stone is loose it has no homing at all.
	var drift := f.torso.linear_velocity.slide(UP).limit_length(3.2) * (windup + float(cfg.drop_m) / float(cfg.drop_mps))
	if sees(centre, centre + drift):
		centre += drift
	_aimed[f] = true
	rain.append({"from":origin, "at":centre, "k":k, "start":age, "ends":age + windup})
	note("above", centre)
	cue("rock_roll", centre)
	return true


func _break_block(q: Dictionary) -> void:
	if is_instance_valid(q.body):
		q.body.collision_layer = 0
		q.body.queue_free()
	rack.erase(q)


func _field() -> void:
	if age >= spec.duration_s:
		for q: Dictionary in rack.duplicate():
			_break_block(q)
		pillar.clear()
		return
	if age < _next:
		return
	_next = age + float(cfg.gate_s)
	for q: Dictionary in rack.duplicate():
		for item: Array in near(q.at, float(cfg.gate_m)):
			if _prepare(item[0], q.at, 0.83):
				_break_block(q)
				break
	if pillar.is_empty():
		return
	if pillar.has("opened"):
		if age > pillar.opened + float(cfg.raise_s):
			pillar.clear()
		return
	for item: Array in near(pillar.at, float(cfg.rod_m)):
		var f: Fighter = item[0]
		if _prepare(f, pillar.at, 0.98):
			pillar.opened = age
			pillar.to = ground(f.torso.global_position)
			if not pillar.to.is_finite():
				pillar.to = pillar.foot
			return


func _falling() -> void:
	for q: Dictionary in rain.duplicate():
		if age < q.ends:
			continue
		rain.erase(q)
		_send(q.at, Vector3.DOWN, q.k, float(cfg.drop_mps), true)


func work(dt: float) -> void:
	if retired or not home.live():
		for q: Dictionary in rack.duplicate():
			_break_block(q)
		for f: Fighter in dizzy:
			Mind.clear_cast(self, f)
		dizzy.clear()
		rain.clear()
		pillar.clear()
		_pending = false
		coat = 0.0
		held = -1.0
		_answer.clear()
		return
	dizzy = dizzy.filter(func(f): return is_instance_valid(f) and Mind.owns(self, f))
	if _pending:
		_pending = false
		var from := source.torso.global_position
		for item: Array in near(from, float(cfg.nova_m)):
			_prepare(item[0], from, 0.77)
	ray = stream(dt)
	if not ray.is_empty() and age >= _next and _beam_n < int(cfg.beam_n):
		_next = age + float(cfg.beam_step_s)
		if ray.hit.get("fighter") != null:
			_beam_n += 1
			_head_impact(ray.hit.fighter, ray.hit.part, ray.hit.at, ray.dir, 1.0 / int(cfg.beam_n))
	if not rack.is_empty() or not pillar.is_empty():
		_field()
	var walker := sprung(true)
	if walker != null:
		var foot: Vector3 = trap.at
		trap.clear()
		_prepare(walker, foot + UP * 0.097, 1.0)
	if not _answer.is_empty():
		var hit := _answer
		_answer = {}
		for item: Array in near(hit.at, float(cfg.grab_m)):
			if item[0].slot == hit.slot:
				_prepare(item[0], hit.at, 0.6)
				break
	_falling()


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "light":
		for f: Fighter in dizzy:
			if is_instance_valid(f) and Mind.owns(self, f) and at.distance_to(Brow.top(f)) <= r + 0.36:
				Mind.clear_cast(self, f)
				note("clear", f)


func lit_segment(a: Vector3, b: Vector3, width: float, skin: Fighter) -> void:
	for f: Fighter in dizzy:
		if not is_instance_valid(f) or not Mind.owns(self, f):
			continue
		var at := Brow.top(f)
		if skin == f or Geometry3D.get_closest_point_to_segment(at, a, b).distance_to(at) < width + 0.22:
			Mind.clear_cast(self, f)
			note("clear", f)


func gust(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.get_meta(&"stone_bent", false) or p.pos.distance_to(at) > r + p.radius or not sees(at, p.pos):
			continue
		var axis := UP if absf(p.vel.normalized().y) < 0.88 else flat_aim().cross(UP)
		p.vel = p.vel.rotated(axis, float(cfg.deflect_rad))
		p.set_meta(&"stone_bent", true)
		note("deflected", p.pos)
	for q: Dictionary in rain.duplicate():
		if at.distance_to(q.at) <= r and sees(at, q.at):
			rain.erase(q)
			_chips(q.at, UP)
			note("deflected", q.at)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at, trap.at, float(trap.r)):
		return trap.at
	for q: Dictionary in rain:
		if near_flat(at, q.at, 0.77):
			return q.at.slide(UP)
	for q: Dictionary in rack:
		if near_flat(at, q.foot, float(cfg.gate_m)):
			return q.foot
	if not pillar.is_empty() and near_flat(at, pillar.foot, float(cfg.rod_m)):
		return pillar.foot
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not rain.is_empty():
		return [{"at":rain[0].at, "c":Art.PINK, "e":1.64, "r":2.35}]
	for f: Fighter in dizzy:
		if is_instance_valid(f) and Mind.owns(self, f):
			return [{"at":Brow.top(f), "c":Art.PINK, "e":0.95, "r":1.23}]
	return []

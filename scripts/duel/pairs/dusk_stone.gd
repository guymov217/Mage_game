extends "res://scripts/duel/pairs/pair_forms.gd"
## No rock travels on a shadow Bolt. On impact the stone and the
## shroud together get one contact and one hit budget. A fallen
## stone is spent matter, not another attack.
const Art := preload("res://scripts/duel/pairs/dusk_stone_art.gd")
const Gate := preload("res://scripts/duel/pairs/dust_gate.gd")
const Wisp := preload("res://scripts/duel/pairs/shadow_wisp.gd")
var look := {"bright":false,"haze":false}
var fallen := []
var laid := []
var blooms := []
var drops := []
var posts := []
var tower := {}
var ray := {}
var _pending := false
var _answer := {}
var _ready_at := 0.0
var _teeth := 0


func release_look() -> Dictionary:
	return {"chunks":Art.VEIL,"sparks":[],"light":Color.BLACK,"n":8}


func busy() -> bool:
	return _pending or not _answer.is_empty() or not posts.is_empty() or not tower.is_empty() or not drops.is_empty() or not fallen.is_empty() or not blooms.is_empty()


func bolt() -> void:
	var p := throw_body("shadow", budget * Tuning.f("combo.payload_share"), _meet, Art.wisp.bind(look), ev.tip, ev.aim_dir, by_size("wisp_mps"))
	if p != null:
		Wisp.launch(self, p)


func _meet(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if f != null:
		_stone(f, hit.part, hit.at, hit.dir, 1.0)
	else:
		_form(hit.at, hit.normal, 1.0)
		note("world", hit.at)


func _form(at: Vector3, out: Vector3, k: float) -> void:
	blooms.append({"at":at,"born":age,"dir":out,"k":k})
	cue("impact_stone", at)
	splash(at, (out + UP * 0.32).normalized(), 11, 2.46, 0.073, Art.ROCK)
	var m := float(cfg.stone_m) * clampf(sqrt(k), 0.55, 1.0)
	var share_k := k * Tuning.f("combo.payload_share")
	var kg := budget * share_k / float(cfg.strike_mps)
	var p := court.solid.spawn({"cast":cast_id,"school":"earth","mat":"stone_chunk","cls":"stone","kind":"blunt",
		"mass_kg":kg,"size_m":m,"can_sever":false,"clash":false,"pos":at + out * m * 0.71,
		"vel":out * 0.67 + UP * 0.23,"cubes":Art.chunk(m)})
	if p == null:
		return
	p.hits = p.bounces + 1
	p.state = SolidPieces.LOOSE
	p.set_meta(&"unique_pair", self)
	fallen.append({"piece":p,"at":p.pos,"until":age + float(cfg.pebble_s)})
	note("formed", p.id)


func _spent() -> void:
	for q: Dictionary in fallen.duplicate():
		var p: SolidPieces.Piece = q.piece
		q.at = p.pos
		if p.state == SolidPieces.GONE or age >= q.until:
			fallen.erase(q)
			laid.erase(q)
		elif p.state == SolidPieces.REST and not laid.has(q):
			laid.append(q)
			note("loose", q.at)
		elif p.state != SolidPieces.REST:
			laid.erase(q)


## Existing scavengers such as Quarry may pick up one settled stone.
func take_cleaver_back(q: Dictionary) -> bool:
	if not laid.has(q) or q.piece.state != SolidPieces.REST:
		return false
	q.piece.state = SolidPieces.GONE
	laid.erase(q)
	fallen.erase(q)
	note("reclaimed", q.at)
	return true


func _stone(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or (not f is Creature and friend(f)) or DuelDodge.passing(f):
		return
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form != "beam":
		return
	if dir.is_zero_approx():
		dir = flat_aim()
	dir = dir.normalized()
	if warded(f, dir, at, "shadow"):
		return
	var j := budget * k * Tuning.f("combo.payload_share")
	var h := blow(f, p, at, dir, j, "earth")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	if spec.form != "bolt" or p == f.head or p == f.torso:
		h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * sqrt(k))
	_form(h.point, -dir, k)
	note("stone", p)
	if first:
		var speed := maxf(Tuning.f("shadow.impact_floor"), float(cfg.shove_mps) * sqrt(k * spec.power))
		var shove := dir.slide(UP)
		if shove.is_zero_approx():
			shove = flat_aim()
		pay_off(f, (shove.normalized() + UP * (0.63 if spec.form == "raise" else 0.17)).normalized(),
			speed / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.print_of(), "earth")


func burst() -> void:
	_pending = true
	cue("mud_out", ev.tip)


func nova() -> void:
	_pending = true
	cue("ground_crack", feet_point())


func _sweep() -> void:
	_pending = false
	var start_at := source.torso.global_position
	var fan := spec.form == "burst"
	for row_: Array in near(start_at, float(cfg.burst_m) if fan else float(cfg.nova_m)):
		var f: Fighter = row_[0]
		var p: VoxelPart = row_[2]
		var off := (p.global_position - start_at).slide(UP)
		if not f is Creature and friend(f):
			continue
		if fan:
			if off.angle_to(flat_aim()) <= deg_to_rad(float(cfg.fan_deg)):
				_cloud(p.global_position, 0.71)
		else:
			_stone(f, p, p.global_position, start_at.direction_to(p.global_position), 0.86)


func _cloud(mid: Vector3, k: float) -> void:
	var top := mid + UP * float(cfg.drop_m)
	var ceiling := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mid, top, MASK))
	if not ceiling.is_empty():
		top = (ceiling.position as Vector3) - UP * 0.117
	if top.y < mid.y:
		return
	drops.append({"at":mid,"from":top,"born":age,"k":k})
	cue("stone_whistle", top)
	note("warning", mid)


## A puff of descending grit hangs over a fixed point. There is no
## tracking after the tell, even if the person who tripped the Rune moves.
func _rain(q: Dictionary) -> void:
	if age - q.born < float(cfg.warning_s):
		return
	drops.erase(q)
	var any := false
	for row_: Array in near(q.at, float(cfg.bloom_m)):
		var f: Fighter = row_[0]
		if (not f is Creature and friend(f)) or struck.has(f.get_instance_id()) or DuelDodge.passing(f):
			continue
		var p: VoxelPart = row_[2]
		if not sees(q.from, p.global_position):
			continue
		var down: Vector3 = q.from.direction_to(p.global_position)
		_stone(f, p, p.global_position, down, q.k)
		any = true
	if not any:
		var at := ground(q.at)
		if at.is_finite() and sees(q.from, at + UP * 0.043):
			_form(at + UP * 0.03, UP, q.k)
			note("miss", at)


func wall() -> void:
	posts = row(int(cfg.wall_n), float(cfg.wall_half_m))
	if not posts.is_empty():
		lasting = true
		Gate.new().bind(self)
		cue("mud_out", posts[posts.size() >> 1])


func crossed(p: SolidPieces.Piece, at: Vector3) -> bool:
	if posts.is_empty() or retired:
		return false
	posts.clear()
	# Light opens the smoke, so the illuminating shot continues.
	if p.school == "light":
		note("cleared", at)
		return false
	var n := -p.vel.normalized()
	court.solid.cut_at_curtain(p, at, n)
	_form(at, n, 0.78)
	note("stopped", p.id)
	return true


func _wall() -> void:
	if age >= spec.duration_s:
		posts.clear()
		return
	if age < _ready_at or age < float(cfg.arm_s):
		return
	_ready_at = age + float(cfg.gate_s)
	for foot: Vector3 in posts:
		for row_: Array in near(foot + UP, float(cfg.gate_m)):
			var f: Fighter = row_[0]
			if struck.has(f.get_instance_id()):
				continue
			var p: VoxelPart = row_[2]
			_stone(f, p, p.global_position, flat_aim(), 0.71)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func _trip() -> void:
	if age < float(trap.arm):
		return
	for f: Fighter in others():
		if (not f is Creature and friend(f)) or f.in_air() or flat_gap(f, trap.at) > float(trap.r) or DuelDodge.passing(f):
			continue
		var p := brushes(f, trap.at + UP, float(trap.r) + 1.6) if f is Creature else f.torso
		if is_instance_valid(p) and sees(trap.at + UP * 0.12, p.global_position):
			trap.clear()
			note("sprung", f)
			_cloud(p.global_position, 1.0)
			return


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		lasting = true
		tower = {"foot":foot,"body":null,"popped":false}
		cue("ground_crack", foot)


func _lower() -> void:
	if is_instance_valid(tower.get("body")):
		tower.body.collision_layer = 0
		tower.body.queue_free()
	tower.clear()


func _tower() -> void:
	var at: Vector3 = tower.foot
	if age >= float(cfg.pillar_s):
		_lower()
		_form(at + UP * 0.47, UP, 0.84)
		return
	if tower.popped or age < float(cfg.arm_s):
		return
	tower.popped = true
	var center := at + UP * 1.01
	for row_: Array in near(center, float(cfg.rod_m)):
		var p: VoxelPart = row_[2]
		var d := (p.global_position - center).slide(UP).normalized()
		_stone(row_[0], p, p.global_position, (d + UP * 0.44).normalized(), 0.83)
	# Make an actual obstacle only if the instant it forms is empty.
	# A person inside the volume is pushed out, never trapped in stone.
	var box := BoxShape3D.new()
	var height := float(cfg.pillar_h)
	box.size = Vector3(float(cfg.pillar_w), height, float(cfg.pillar_w))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY, at + UP * (height * 0.5 + 0.04))
	query.collision_mask = MASK | VoxelPart.LAYER_BODY
	query.margin = 0.017
	if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		_lower()
		_form(at + UP * 0.78, UP, 0.74)
		note("occupied", at)
		return
	var cover := StaticBody3D.new()
	cover.collision_layer = VoxelPart.LAYER_WORLD
	cover.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = box
	cover.add_child(shape)
	add_child(cover)
	cover.global_transform = query.transform
	tower.body = cover
	note("cover", at)
	cue("chunk_rise", at)


func imbue() -> void:
	set_coat(_shed)
	cue("orb_seat", ev.tip)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	note("shed", p)
	if h.school != "light":
		_answer = coat_hit(h, p.global_position)


func _parry() -> void:
	if coat > 0.0:
		var g: Variant = source.grabbed_by
		var holder: Fighter = g if g is Fighter else (g.f if g is Wizard else null)
		if is_instance_valid(holder) and holder.holding != null:
			_answer = {"slot":holder.slot, "beast":holder.get_instance_id() if holder is Creature else 0, "at":source.torso.global_position}
			coat = 0.0
			note("burst_coat", holder)
	if _answer.is_empty():
		return
	var q := _answer
	_answer = {}
	for f: Fighter in others():
		if coat_from(f, q):
			var p := brushes(f, q.at, float(cfg.parry_m))
			if p != null and sees(q.at, p.global_position):
				_stone(f, p, p.global_position, q.at.direction_to(p.global_position), 0.89)
			break


func retire() -> void:
	super()
	_lower()
	posts.clear()
	drops.clear()
	_pending = false
	_answer.clear()
	coat = 0.0
	held = -1.0
	ray.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func work(dt: float) -> void:
	_spent()
	blooms = blooms.filter(func(q): return age - float(q.born) <= float(cfg.flash_s))
	if retired:
		return
	if not home.live() or not is_instance_valid(source) or not source.alive:
		retire()
		return
	Wisp.travel(self, look)
	if _pending:
		_sweep()
	if not posts.is_empty():
		_wall()
	if not tower.is_empty():
		_tower()
	if not trap.is_empty():
		_trip()
	for q: Dictionary in drops.duplicate():
		_rain(q)
	ray = stream(dt)
	if not ray.is_empty() and age >= _ready_at and _teeth < int(cfg.beam_n) and not ray.hit.is_empty():
		_ready_at = age + float(cfg.beam_step_s)
		_teeth += 1
		var k := 1.0 / int(cfg.beam_n)
		if ray.hit.get("fighter") != null:
			_stone(ray.hit.fighter, ray.hit.part, ray.hit.at, ray.dir, k)
		else:
			_form(ray.to, -ray.dir, k)
	_parry()


func gust(at: Vector3, r: float) -> void:
	# The only stones with a surface to catch wind are already spent.
	for q: Dictionary in fallen:
		var p: SolidPieces.Piece = q.piece
		if p.state not in [SolidPieces.REST, SolidPieces.LOOSE] or at.distance_to(p.pos) > r + p.radius or not sees(at, p.pos):
			continue
		var d := (p.pos - at).slide(UP).normalized()
		if d.is_zero_approx():
			d = flat_aim().cross(UP)
		p.vel = (d + UP * 0.54).normalized() * float(cfg.scatter_mps)
		p.state = SolidPieces.LOOSE
		p.rest_t = 0.0
		laid.erase(q)
		note("scattered", p.id)


func _light(a: Vector3, b: Vector3, r: float) -> void:
	for q: Dictionary in drops.duplicate():
		var point := Geometry3D.get_closest_point_to_segment(q.from, a, b)
		if point.distance_to(q.from) <= r:
			drops.erase(q)
			note("dispelled", point)
	for foot: Vector3 in posts:
		var closest := Geometry3D.get_closest_points_between_segments(a,b,foot,foot + UP * float(cfg.gate_h))
		if closest[0].distance_to(closest[1]) <= r + 0.386:
			posts.clear()
			note("cleared", closest[1])
			break
	if not trap.is_empty() and trap.at.distance_to(Geometry3D.get_closest_point_to_segment(trap.at, a, b)) <= r:
		trap.clear()
		note("cleared")
	if not tower.is_empty() and not tower.popped and tower.foot.distance_to(Geometry3D.get_closest_point_to_segment(tower.foot, a, b)) <= r:
		_lower()
		note("cleared")
	if not ray.is_empty():
		var cross := Geometry3D.get_closest_points_between_segments(a, b, ray.from, ray.to)
		if cross[0].distance_to(cross[1]) < r:
			held = -1.0
			ray.clear()
			note("cleared", cross[1])
	if coat > 0.0 and is_instance_valid(source) and source.torso.global_position.distance_to(Geometry3D.get_closest_point_to_segment(source.torso.global_position,a,b)) <= r + 0.35:
		coat = 0.0
		note("cleared")


func lit_segment(a: Vector3, b: Vector3, width: float, _skin: Fighter) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			var point := Geometry3D.get_closest_point_to_segment(p.pos, a, b)
			Wisp.bend(self, look, point, width, a)
	_light(a,b,width)


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if school != "light" or retired:
		return
	Wisp.bend(self, look, at, r, from)
	_light(at, at + UP * 0.001, r)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for foot: Vector3 in posts:
		if near_flat(foot, at, float(cfg.gate_m)):
			return foot
	if not tower.is_empty() and near_flat(tower.foot, at, float(cfg.rod_m) if not tower.popped else float(cfg.pillar_w) * 0.5):
		return tower.foot
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)

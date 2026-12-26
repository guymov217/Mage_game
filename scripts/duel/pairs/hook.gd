extends "res://scripts/duel/pairs/pair_forms.gd"
## Blades then Telekinesis. The blade makes its own cut first. One
## invisible hand takes the barb by its eye and pulls just that wound.
## A prior wound must be there BEFORE the cut, even on a held Ray.
const Art := preload("res://scripts/duel/pairs/hook_art.gd")
const HookLine := preload("res://scripts/duel/pairs/hook_line.gd")
const GOLD := [Art.GOLD, Art.EDGE, Art.SHADE]
var line: HookLine
var rack := []
var _jet := {}
var _next := 0.0
var _stuck := Vector3.INF
var _bearer: Node3D
var _short := false
var _no_hand := false
var _blunt := false


func release_look() -> Dictionary:
	return {"chunks":[Art.SHADE, Art.GOLD, Art.DARK], "sparks":[Art.EDGE, Art.RIM],
		"shape":"shard", "light":Art.GOLD, "n":14}


func busy() -> bool:
	return line != null or not rack.is_empty() or _stuck.is_finite() or (_short and age < 0.32)


func bolt() -> void:
	_launch(ev.tip, ev.aim_dir)


func _launch(at: Vector3, way: Vector3) -> void:
	var p := throw_body("blades", budget * float(cfg.throw_k), _land, Art.flying, at, way)
	if p == null:
		return
	# The swept carrier may nick, but only the subsequent pull may
	# detach anything. This is also true on a reflected blade.
	p.can_sever = false
	cue("release_blades", at)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
	elif hit.get("body", false):
		_set_hook(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		var b := SolidPieces.breakable_of(hit.collider)
		if b != null and not b.broken and b.kind == "wood":
			_bearer = hit.collider as Node3D
			if is_instance_valid(_bearer):
				_stuck = _bearer.to_local(hit.at)
				note("in_wood")
		else:
			splash(hit.at, hit.normal, 15, 3.8, 0.08, GOLD, 0.76)
			cue("rock_knock", hit.at)
			note("shattered")


func burst() -> void:
	_short = true
	var best := INF
	var target: Fighter
	for item: Array in near(ev.tip, float(cfg.burst_m)):
		var at := skin_at(item[0], ev.tip)
		var angle := ev.tip.direction_to(at).slide(UP).angle_to(flat_aim())
		if angle < deg_to_rad(float(cfg.fan_deg)) and float(item[1]) < best:
			target = item[0]
			best = item[1]
	if target == null:
		return
	var aim := skin_at(target, ev.tip)
	var way := ev.tip.direction_to(aim)
	if warded(target, way, aim, "blades"):
		return
	# Two glancing points and a deeper central barb. The outside
	# blades have no hand or joint permission, even on a large fan.
	var center := _nearest_limb(target, aim, ev.tip)
	if center == null:
		return
	var edge := way.cross(UP).normalized()
	for k in [-1, 1]:
		var side := _nearest_limb(target, aim + edge * 0.36 * float(k), ev.tip, true)
		if side != null:
			_cut(target, side, side.global_position, way, 0.12, false)
	_set_hook(target, center, center.global_position, way, 0.50)


func beam() -> void:
	super()
	cue("release_blades", ev.tip)


func wall() -> void:
	lasting = true
	rack = row(5, float(cfg.wall_half_m))


func nova() -> void:
	_short = true
	var from := source.torso.global_position
	var bodies := near(from, float(cfg.nova_m))
	bodies.sort_custom(func(a, b): return a[1] < b[1])
	for item: Array in bodies:
		var part := _nearest_limb(item[0], from, from, true)
		if part != null:
			var at := part.global_position
			_set_hook(item[0], part, at, from.direction_to(at))
			break


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)


func raise() -> void:
	lasting = true
	var at := spot_ahead()
	if at.is_finite():
		rack.append(at)


func imbue() -> void:
	set_coat(func(h: HitEvent, _p: VoxelPart) -> void:
		if not is_instance_valid(source) or not source.alive:
			return
		var at := source.torso.global_position
		for item: Array in near(at, float(cfg.coat_m)):
			if item[0].slot == h.caster_id or item[0] is Creature:
				_sleeve(item[0])
				return
		# A ranged hit can spend the coat but cannot grab through space.
		coat = 0.0
		splash(at, UP, 13, 3.1, 0.07, GOLD, 0.67)
		note("burst_coat"))


func _sleeve(f: Fighter) -> void:
	coat = 0.0
	note("burst_coat")
	var from := source.torso.global_position
	var limb := _nearest_limb(f, from, from, true)
	if not f is Creature and f.holding is Dictionary and f.arm.has(f.holding.side):
		limb = f.arm[f.holding.side].fore
	if is_instance_valid(limb) and sees(from, limb.global_position):
		_set_hook(f, limb, limb.global_position, from.direction_to(limb.global_position))


func _nearest_limb(f: Fighter, target: Vector3, from: Vector3, limbs_only := false) -> VoxelPart:
	var best: VoxelPart
	var distance := INF
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		if limbs_only and not f is Creature and (p == f.torso or p == f.head):
			continue
		var local := p.to_local(target)
		var at := p.to_global(local.clamp(-p.half_ext, p.half_ext))
		var d := at.distance_squared_to(target)
		if d < distance and sees(from, at):
			distance = d
			best = p
	return best


func _cut(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, k: float, big: bool) -> bool:
	var h := blow(f, part, at, way, budget * k, "blades", "cut")
	if h == null:
		return false
	var across := way.cross(UP).normalized()
	if across.is_zero_approx():
		across = Vector3.RIGHT
	SpellHits.set_edge(h, across.rotated(way, deg_to_rad(30.0)))
	h.set_meta("wsz", float(cfg.edge_k))
	h.set_meta("depth_k", by_size("depth_k"))
	if not big:
		h.set_meta("bone_safe", true)
	note("cuts", int(told.get("cuts", 0)) + 1)
	return true


func _set_hook(f: Fighter, part: VoxelPart, at: Vector3, direction: Vector3, k := -1.0) -> void:
	if _blunt or told.has("lodged") or not home.can_hit(f) or f == source or friend(f) or not is_instance_valid(part):
		return
	if part.severed or part.missing or DuelDodge.passing(f):
		return
	var way := flat_aim() if direction.is_zero_approx() else direction.normalized()
	if warded(f, way, at, "blades"):
		return
	if f is Creature:
		at = part.to_global(part.to_local(at).clamp(-part.half_ext, part.half_ext))
	else:
		at = _comes_in(part, at, way)
	var big := spec.size_class == RecognitionResult.Size.LARGE and spec.form in ["bolt", "beam"]
	var tear := big and HookLine.prepared(f, part, at)
	var fraction := float(cfg.beam_k) if spec.form == "beam" else float(cfg.cut_k)
	if not _cut(f, part, at, way, fraction if k < 0.0 else k, big):
		return
	line = HookLine.new(self, f, part, at, way, tear)
	add_child(line)
	if not _no_hand:
		line.claim()
	note("lodged", part)
	if tear:
		note("qualified", part)
	cue("rock_knock", at)
	# Even a resisted pull has the initial bite of the blade.
	if not line.held:
		line.shove(way)
	if spec.form == "beam":
		_next = age + float(cfg.beat_s)


func _stream(dt: float) -> void:
	_jet = stream(dt)
	if _jet.is_empty() or _blunt:
		return
	var part := _jet.hit.get("collider") as VoxelPart
	if part == null:
		return
	if not told.has("lodged"):
		_set_hook(part.fighter, part, _jet.to, _jet.dir)
	elif line != null and age >= _next and line.valid() and part.fighter == line.f:
		_next = age + float(cfg.beat_s)
		if not warded(line.f, _jet.dir, _jet.to, "blades") and sees(_jet.from, line.point()):
			_cut(line.f, line.part, line.point(), _jet.dir, float(cfg.beam_k), false)


func _watch() -> void:
	if retired or age > spec.duration_s:
		rack.clear()
	if age < float(cfg.arm_s):
		return
	if not trap.is_empty():
		var f := sprung()
		if f != null:
			var shin := leg(f)
			var from: Vector3 = trap.at + UP * 0.12
			if is_instance_valid(shin) and sees(from, shin.global_position):
				trap = {}
				_set_hook(f, shin, shin.global_position, from.direction_to(shin.global_position))
	for foot: Vector3 in rack:
		var from := foot + UP * 1.02
		var reach := float(cfg.reach_m) if spec.form == "raise" else float(cfg.wall_m)
		var bodies := near(from, reach)
		bodies.sort_custom(func(a, b): return a[1] < b[1])
		for entry: Array in bodies:
			var limb := _nearest_limb(entry[0], from, from, true)
			if limb == null:
				continue
			var at := limb.global_position
			var way := from.direction_to(at)
			rack.clear()
			if spec.form == "raise" and from.distance_to(at) > 0.55:
				_launch(from, way)
			else:
				_set_hook(entry[0], limb, at, flat_aim() if spec.form == "wall" else way)
			return


func work(dt: float) -> void:
	if held >= 0.0:
		_stream(dt)
	if not rack.is_empty() or not trap.is_empty():
		_watch()
	if coat > 0.0 and is_instance_valid(source) and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_sleeve(source.grabbed_by)
	if line != null and not line.step(dt):
		line.release()
		line.queue_free()
		line = null
	if _stuck.is_finite() and (not is_instance_valid(_bearer) or age > 2.0):
		_stuck = Vector3.INF


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "earth":
		return
	var hit := false
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) < r:
			p.state = SolidPieces.GONE
			hit = true
	for foot: Vector3 in rack.duplicate():
		if near_flat(at, foot, r):
			rack.erase(foot)
			hit = true
	if not trap.is_empty() and near_flat(at, trap.at, r):
		trap = {}
		hit = true
	if not _jet.is_empty() and Geometry3D.get_closest_point_to_segment(at, _jet.from, _jet.to).distance_to(at) < r:
		_blunt = true
		held = -1.0
		_jet = {}
		hit = true
	if hit:
		splash(at, UP, 13, 2.4, 0.076, GOLD, 0.67)
		cue("rock_knock", at)
		note("blunted")


func arcane(at: Vector3, r: float) -> void:
	var hit := false
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) < r:
			hit = true
	if line != null and line.valid() and is_instance_valid(ev.caster):
		if Geometry3D.get_closest_point_to_segment(at, ev.caster.tip(), line.point()).distance_to(at) <= r + 0.28:
			line.release()
			hit = true
	if hit:
		_no_hand = true
		splash(at, UP, 12, 2.5, 0.071, [Art.DARK, Art.RIM], 0.73)
		note("dispelled")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at, trap.at, trap.r):
		return trap.at
	for foot: Vector3 in rack:
		if near_flat(at, foot, float(cfg.reach_m) if spec.form == "raise" else float(cfg.wall_m)):
			return foot
	return Vector3.INF


func paint(out: Array) -> void:
	var aim := flat_aim()
	if line != null:
		line.paint(out)
	if _stuck.is_finite() and is_instance_valid(_bearer):
		Art.blade(out, _bearer.to_global(_stuck) - aim * 0.20, aim, 0.66, 0.52)
	if not _jet.is_empty():
		var n := clampi(ceili(_jet.from.distance_to(_jet.to) * 10.0), 1, 175)
		for i in n:
			var p: Vector3 = _jet.from.lerp(_jet.to, i / float(n))
			var off := UP * (0.045 + 0.034 * sin(i * 0.45 - age * 20.0))
			out.append(VoxelShape.cube(p + off, 0.111, Art.GOLD if i % 4 else Art.EDGE, 0.8))
			out.append(VoxelShape.cube(p - off, 0.082, Art.SHADE, 0.31))
		if line == null:
			Art.blade(out, _jet.to, _jet.dir, 0.68, 0.52)
	if _short and age < 0.32:
		var wide := spec.form == "nova"
		var count := 9 if wide else 3
		for i in count:
			var way := aim.rotated(UP, TAU * i / count if wide else (i - 1) * deg_to_rad(float(cfg.fan_deg)))
			var from := source.torso.global_position if wide else ev.tip
			var reach := float(cfg.nova_m) if wide else float(cfg.burst_m)
			Art.blade(out, from + way * reach * smoothstep(0.0, 0.31, age), way, 0.59, age * 5.6)
	var up := smoothstep(0.0, float(cfg.arm_s), age)
	for foot: Vector3 in rack:
		if spec.form == "raise":
			Art.chain(out, foot, foot + UP * 1.2, up, age)
			Art.blade(out, foot + UP * (1.2 * up), aim.rotated(UP, age * 2.2), 1.05, 1.26)
		else:
			Art.curtain(out, foot, aim, up, age)
	if not trap.is_empty():
		for i in 4:
			var side := aim.rotated(UP, TAU * i / 4.0)
			Art.blade(out, trap.at + side * 0.38 + UP * 0.085, -side, 0.48, 1.48 * up)
	if coat > 0.0 and is_instance_valid(source):
		for side: String in ["R", "L"]:
			Art.blade(out, source.hand_world(side), aim, 0.43, PI * 0.5)

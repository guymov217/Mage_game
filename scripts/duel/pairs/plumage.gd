extends "res://scripts/duel/pairs/transmute_cast.gd"
## A sail follows the actual hem and catches later impulses from either
## side. Read the resulting velocity, never apply Knockback recursively.
const Brace := preload("res://scripts/duel/pairs/whiplash_pivot.gd")
const KEY := &"ord_feather_hem"
var mantles := {}
var _pushes: Knockback


func start() -> void:
	_pushes = court.knock
	if is_instance_valid(_pushes):
		_pushes.pushed.connect(_catch_wind)
	court.hits.landed.connect(_snip)
	super()


func nova() -> void:
	_wear(source, true)
	super()


func imbue() -> void:
	_wear(source, false)
	super()


func dress(q: Dictionary) -> void:
	if spec.form != "imbue":
		_wear(q.f, false)


func _wear(f: Fighter, glide: bool) -> void:
	if not is_instance_valid(f) or not f.alive or f.has_meta(KEY) or not is_instance_valid(f.torso):
		return
	var id := f.get_instance_id()
	f.set_meta(KEY, self)
	mantles[id] = {"f":f, "end":age + float(cfg.wear_s), "burn":-1.0, "glide":glide, "fill":0.0, "k":0.0}
	note("sailed", id)


func _hem(f: Fighter) -> Vector3:
	return f.torso.global_position - UP * minf(0.38, f.torso.half_ext.y * 1.27)


func _drop(id: int, why: String) -> void:
	var f: Fighter = mantles[id].f
	mantles.erase(id)
	if is_instance_valid(f) and f.has_meta(KEY) and f.get_meta(KEY) == self:
		f.remove_meta(KEY)
		if not retired and is_instance_valid(f.torso):
			splash(_hem(f), UP, 9, 1.11, 0.048, Etch.DOWN, 0.47)
	note(why, id)


func _catch_wind(f: Fighter, info: Dictionary) -> void:
	if retired or not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
		return
	var id := f.get_instance_id()
	if (f != source and not _still_opposed(f)) or not mantles.has(id) or not mobile(f) or DuelDodge.passing(f) or info.get("tk", false) or info.get("held", false) or info.get("warded", false):
		return
	var v: Vector3 = info.get("v", Vector3.ZERO)
	var flat := v.slide(UP)
	if flat.length() < 0.035 or Knockback.ward_k(f, flat.normalized()) < 1.0 or Brace.braced(f, flat.normalized(), 0.49):
		return
	var q: Dictionary = mantles[id]
	var cap := minf(Tuning.f("combo.max_push"), float(home.room.limits().dv_mps))
	var addition := minf(cap - float(q.k) - v.length(), flat.length() * (Tuning.f("combo.plumage.sail_mult") - 1.0))
	if addition < 0.01:
		return
	var bonus := Knockback._cap(f, flat.normalized() * addition).slide(UP).limit_length(addition)
	if bonus.dot(flat) <= 0.0:
		return
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.freeze and not p.missing and not p.severed:
			p.apply_central_impulse(bonus * p.mass)
	q.k = float(q.k) + bonus.length()
	q.fill = float(cfg.roll_s)
	note("billowed", id)
	note("gust_mps", bonus.length())


func _snip(h: HitEvent, f: Fighter, p: VoxelPart, _outcome: Dictionary) -> void:
	if retired or not is_instance_valid(f) or not mantles.has(f.get_instance_id()) or not is_instance_valid(p) or not is_instance_valid(f.torso):
		return
	if h.get_meta(&"transmute_owner", 0) == get_instance_id() or _hem(f).distance_to(h.point) > 0.74:
		return
	if h.kind in ["edge", "cut"] or h.school == "blades":
		_drop(f.get_instance_id(), "torn")
	elif h.kind == "burn" or h.school == "fire":
		_singe(mantles[f.get_instance_id()])


func _singe(q: Dictionary) -> void:
	if float(q.burn) < 0.0:
		q.burn = age + Tuning.f("combo.plumage.burn_s")
		note("singed", q.f.get_instance_id())


func blade(a: Vector3, b: Vector3, r: float) -> void:
	for id: int in mantles.keys():
		var f: Fighter = mantles[id].f
		if not is_instance_valid(f) or not is_instance_valid(f.torso):
			continue
		var hem := _hem(f)
		var nearest := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(hem, a, b)
		if nearest.distance_to(hem) <= r + 0.4 and sees(nearest, hem):
			_drop(id, "torn")


func flame(at: Vector3, r: float) -> void:
	for q: Dictionary in mantles.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso) and _hem(q.f).distance_to(at) <= r + 0.46 and sees(at, _hem(q.f)):
			_singe(q)


func shatter(_at: Vector3, _r: float) -> void:
	pass


func counter(at: Vector3, r: float) -> void:
	for id: int in mantles.keys():
		var f: Fighter = mantles[id].f
		if is_instance_valid(f) and is_instance_valid(f.torso) and _hem(f).distance_to(at) < r + 0.53 and sees(at, _hem(f)):
			_drop(id, "undone")


func travel(dt: float) -> void:
	for id: int in mantles.keys():
		var q: Dictionary = mantles[id]
		if not is_instance_valid(q.f) or not q.f.alive or (q.f != source and not _still_opposed(q.f)) or not is_instance_valid(q.f.torso) or age >= float(q.end) or not q.f.has_meta(KEY) or q.f.get_meta(KEY) != self:
			_drop(id, "settled")
			continue
		if float(q.burn) >= 0.0 and age >= float(q.burn):
			_drop(id, "burnt")
			continue
		q.k = maxf(0.0, float(q.k) - dt * 4.3)
		q.fill = maxf(0.0, float(q.fill) - dt)
		var f: Fighter = q.f
		for spot: Dictionary in f.torso.spots:
			if spot.kind == "fire" and spot.t > 0.0:
				_singe(q)
				break
		if not q.glide or not f.in_air() or not mobile(f):
			continue
		var lift := minf(-f.torso.linear_velocity.y - float(cfg.fall_mps), dt * float(cfg.glide_mps2))
		if lift <= 0.0:
			continue
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.freeze and not p.severed and not p.missing:
				p.apply_central_impulse(UP * lift * p.mass)
		note("glide", id)


func extra() -> bool:
	return not mantles.is_empty()


func clear_all() -> void:
	if is_instance_valid(_pushes) and _pushes.pushed.is_connected(_catch_wind):
		_pushes.pushed.disconnect(_catch_wind)
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_snip):
		court.hits.landed.disconnect(_snip)
	for id: int in mantles.keys():
		_drop(id, "settled")


func details(out: Array) -> void:
	for q: Dictionary in mantles.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var a := _hem(q.f)
		var fill := clampf(float(q.fill) / float(cfg.roll_s), 0.0, 1.0)
		for i in 9:
			var d := Vector3.FORWARD.rotated(UP, TAU * i / 9.0)
			var ripple := 0.0 if quiet else sin(age * 8.4 + i) * 0.134
			var size := 0.48 if float(q.burn) < 0.0 else 0.32
			Etch.quill(out, a + d * 0.19, d * (0.3 + fill * 1.5) - UP * (0.73 + ripple), d.cross(UP), size)
			if float(q.burn) >= 0.0:
				out.append(VoxelShape.cube(a + d * 0.31 - UP * 0.2, 0.111, Color("ff6334"), 1.11))

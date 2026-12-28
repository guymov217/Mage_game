extends "res://scripts/duel/pairs/clear_cast.gd"
## Bead first. The floor is neither water nor ice. It can become
## molten, set again and finally fracture, all within one zone.
const Kiln := preload("res://scripts/duel/alchemy_floor.gd")
var _lab: Node
var _kiln_tile := {}
var _skates := {}
var _ankles := {}
var _hot := {}
var _drop_speed := {}
var _settles := {}


func bead_born(p: SolidPieces.Piece) -> void:
	_lab = home.lab()
	if not is_instance_valid(_lab) or not Kiln.accepts(ev) or ev.slot != 0:
		return
	if not is_instance_valid(_lab.kiln):
		_lab.kiln = Kiln.new()
		_lab.add_child(_lab.kiln)
	_lab.last_body = p
	ev.set_meta(&"ord_paving", p.cast)


func pave(p: SolidPieces.Piece, hit: Dictionary) -> bool:
	if not is_instance_valid(_lab) or not is_instance_valid(_lab.kiln) or ev.get_meta(&"ord_paving", -1) != p.cast:
		return false
	# The school kiln remains sole owner of the lab grid, layering,
	# replay, counters and traction. Even a blocked bead is spent.
	_lab.kiln.land(p, hit, "ice", spec.power)
	if _lab.kiln.last.get("result", "") == "glass":
		for school: String in ["alchemy", "ice"]:
			_lab.reacted.emit(school, hit.at, float(share.get(school, 0.0)))
		for tile: Dictionary in _lab.kiln.fields:
			if tile.cast == p.cast and tile.kind == "glass":
				_kiln_tile = tile
				break
		note("paving", hit.at)
	return true


func present(q: Dictionary) -> void:
	if spec.form in ["wall", "raise"]:
		super(q)
		return
	if spec.form == "imbue":
		glint(q.at + UP * 0.75, UP)
		finish(q)
		return
	q["warm"] = 0.0
	q["broken"] = false
	q["inlay"] = true
	if spec.form == "rune":
		_break_tile(q)
	else:
		note("slick", q.at)
		cue("orb_seat", q.at)


func _break_tile(q: Dictionary) -> void:
	if not q.has("inlay") or q.broken:
		return
	q.broken = true
	q.end = minf(float(q.end), age + float(cfg.shards_s))
	q.warm = 0.0
	glint(q.at + UP * 0.13, UP)
	cue("stone_burst", q.at)
	note("fracture", q.at)
	for id: int in _skates.keys():
		if is_same(q, _skates[id].tile):
			_skates.erase(id)


func _under(f: Fighter, q: Dictionary) -> bool:
	if not eligible(f) or f.in_air() or flat_gap(f, q.at) > float(q.r):
		return false
	var under := ground(f.torso.global_position)
	if not under.is_finite() or absf(under.y - q.at.y) > 0.27:
		return false
	return sees(q.at + UP * 0.11, under + UP * 0.11)


func _wound(f: Fighter, a: Vector3, hot: bool) -> void:
	var id := f.get_instance_id()
	var ledger := _hot if hot else _ankles
	if ledger.has(id) or not eligible(f):
		return
	var p := leg(f)
	if not is_instance_valid(p) or not sees(a + UP * 0.067, p.global_position):
		return
	ledger[id] = true
	chip_hit(f, p, p.global_position, (p.global_position - a).normalized(), hot)


func _ride(f: Fighter, q: Dictionary) -> void:
	var id := f.get_instance_id()
	if used.has(id) or _skates.has(id) or f.has_meta(&"even_sole") or f.has_meta(&"stone_soles") or Knockback.rune_ward_k(f) < 1.0:
		return
	var v := f.torso.linear_velocity.slide(UP)
	if v.length() < 0.82:
		return
	var seconds := control(f, minf(float(cfg.slip_s), float(q.end) - age))
	if seconds <= 0.0:
		return
	var target := minf(float(cfg.slide_mps), minf(float(home.room.limits().dv_mps), v.length() + 0.81))
	_skates[id] = {"f":f, "tile":q, "to":v.normalized() * target, "end":age + seconds}
	note("skid", id)


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	if not q.has("inlay"):
		super(q, dt, read)
		return
	if not read:
		return
	var threshold := float(Tuning.value("lab.alchemy_floor").fall_mps)
	for f: Fighter in others():
		if not _under(f, q):
			continue
		var id := f.get_instance_id()
		if float(_drop_speed.get(id, 0.0)) >= threshold:
			_break_tile(q)
		if q.broken:
			_wound(f, q.at, false)
		elif float(q.warm) > age:
			_wound(f, q.at, true)
		else:
			_ride(f, q)


func _lab_after() -> void:
	if _kiln_tile.is_empty():
		return
	if not is_instance_valid(_lab) or not is_instance_valid(_lab.kiln):
		_kiln_tile = {}
		return
	var kiln: Node = _lab.kiln
	if not kiln.fields.has(_kiln_tile):
		if kiln.last.get("cast", -1) == _kiln_tile.cast and kiln.last.get("result", "") == "shattered":
			var q := {"at":_kiln_tile.point, "r":Tuning.f("alchemy.disc_m"), "radius":Tuning.f("alchemy.disc_m"),
				"inlay":true, "warm":0.0, "broken":false, "end":age + float(cfg.shards_s), "t":age}
			fields.append(q)
			_break_tile(q)
		_kiln_tile = {}
		return
	# Only a visible tile may burn. A stone overprint is genuine cover.
	if float(_kiln_tile.warm) > duel.clock:
		for f: Fighter in others():
			if f.in_air():
				continue
			var a := ground(f.torso.global_position)
			if a.is_finite() and is_same(kiln.surface(a), _kiln_tile):
				_wound(f, _kiln_tile.point, true)


func travel(dt: float) -> void:
	super(dt)
	_lab_after()
	for f: Fighter in others():
		var id := f.get_instance_id()
		if f.in_air():
			_settles.erase(id)
			_drop_speed[id] = maxf(float(_drop_speed.get(id, 0.0)), -f.torso.linear_velocity.y)
		elif _drop_speed.has(id):
			# Hold until the next contact scan. A fall that missed
			# the field cannot break another tile on a later step.
			if not _settles.has(id):
				_settles[id] = age + float(cfg.read_s) * 1.75
			elif age >= float(_settles[id]):
				_settles.erase(id)
				_drop_speed.erase(id)
	for id: int in _skates.keys():
		var s: Dictionary = _skates[id]
		if age >= float(s.end) or not is_instance_valid(s.f) or not _under(s.f, s.tile) or not mobile(s.f) or s.f.has_meta(&"even_sole") or s.f.has_meta(&"stone_soles") or not carry(s.f, s.to, float(cfg.slide_mps2), dt):
			_skates.erase(id)


func closed(q: Dictionary) -> void:
	super(q)
	for id: int in _skates.keys():
		if is_same(_skates[id].tile, q):
			_skates.erase(id)


func flame(at: Vector3, r: float) -> void:
	for q: Dictionary in fields:
		if q.has("inlay") and not q.broken and q.at.distance_to(at) < r + float(q.r) and sees(at + UP * 0.09, q.at + UP * 0.09):
			q.warm = minf(float(q.end), age + float(Tuning.value("lab.alchemy_floor").melt_s))
			note("molten", q.at)
			cue("brand_clang", q.at)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if school in ["metal", "earth"] and energy >= float(cfg.shatter_J):
		shatter(at, r)


func shatter(at: Vector3, r: float) -> void:
	super(at, r)
	for q: Dictionary in fields:
		if q.has("inlay") and q.at.distance_to(at) < r + float(q.r) and sees(at + UP * 0.113, q.at + UP * 0.113):
			_break_tile(q)


func extra() -> bool:
	return super() or not _kiln_tile.is_empty()


func clear_all() -> void:
	super()
	_skates.clear()
	_kiln_tile = {}


func details(out: Array) -> void:
	super(out)
	for q: Dictionary in fields:
		if not q.has("inlay"):
			continue
		var r := float(q.r)
		var a: Vector3 = q.at + UP * 0.039
		var warm := float(q.warm) > age
		var edge := Color("ff9046") if warm else Etch.TEAL
		var fill := Color("ce512e") if warm else Etch.SKY
		var n := 22 if r > 2.2 else 11
		for i in n:
			var d := flat_aim().rotated(UP, TAU * i / n)
			var l := d.cross(UP)
			var point := a + d * r * (0.74 + rnd(i, 8) * 0.21)
			if q.broken:
				Etch.shard(out, point * 0.59 + a * 0.41, UP + d * 0.71, l, 0.283)
				Etch.line(out, a + l * 0.093, point, 0.061, Etch.BLUE)
				continue
			var mid := a + d * r * 0.46 + l * 0.18
			Etch.line(out, mid, point, 0.068, edge)
			Etch.line(out, point, point + l * (r * 0.26), 0.053, Etch.WHITE)
			for j in 4:
				var x := a.lerp(point, j * 0.203 + 0.16)
				out.append(VoxelShape.cube(x, minf(0.29, r * 0.154), fill, 0.31, 0.23, 0.89))
			if i % 3 == 0:
				var shift := 0.47 if quiet else 0.44 + 0.28 * sin(age * 2.63 + i * 0.43)
				var u := a.lerp(point, shift)
				Etch.line(out, u - l * 0.19, u + l * 0.19, 0.046, Etch.WHITE, 1.02)

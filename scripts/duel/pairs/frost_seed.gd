extends "res://scripts/duel/pairs/bound_ice.gd"
## A clock on a wound. The direction, entry and exit all move with the
## struck limb. A weapon lodged in the coat is the only other kind of host.
const Bloom := preload("res://scripts/duel/pairs/frost_dial.gd")
const Salt := preload("res://scripts/duel/pairs/salt_ground.gd")
var weapons := {}
var _sweep_at := 0.0
var _watch_from := 0
var _outward := false


func start() -> void:
	_watch_from = int(court.solid._tick)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.BLUE, Art.INK, Bloom.GOLD], "sparks": [Art.WHITE, Bloom.GOLD], "light": Art.FROST, "shape": "scale", "n": 11}


func burst() -> void:
	# One travelling triangular cluster. It must split INSIDE one limb.
	_launch(ev.aim_dir, 1.0)
	cue("shard_out", ev.tip)


func _launch(dir: Vector3, k: float) -> void:
	var calm := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body("ice", budget * k, _impact.bind(k), Bloom.carrier.bind(true, calm, spec.form == "burst"), ev.tip, dir, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.g = 0.0
		p.kind = "stab"
		p.mass_kg = float(cfg.body_kg)
		p.heat = -1.0
		p.can_sever = false


func _allowed(f: Fighter) -> bool:
	return super(f) and (not f is Creature or int((f as Creature).memory.get("summoner", -1)) != source.slot)


func _touch(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, post := {}) -> bool:
	if not _allowed(f) or struck.has(f.get_instance_id()):
		return false
	return super(f, p, at, UP if spec.form == "rune" else d, k, post)


func bind_part(f: Fighter, p: VoxelPart, h: HitEvent, _post: Dictionary) -> void:
	if not _allowed(f) or not _live(p) or marks.has(f.get_instance_id()) or _hot(p):
		return
	var stud := Lodged.new(f, p, h.point, h.normal)
	if not stud.holds():
		return
	var k := 3 if spec.form == "burst" else 1
	marks[f.get_instance_id()] = {"stud": stud, "born": age, "due": age + Tuning.f("combo.time.replay_s"),
		"arms": k, "length": 0.0, "ends": [], "done": false, "beam": 0.0, "share": h.momentum(),
		"next": 0, "taken": {}}
	if is_instance_valid(Matter.current):
		Matter.current.add_part(p, "cold", 0.14 * clampf(spec.power, 0.12, 1.0))
	note("seed", p)
	cue("snow_glint", stud.at())


static func _hot(p: VoxelPart) -> bool:
	return p.spots.any(func(s): return s.kind == "fire") or (is_instance_valid(Matter.current) and float(Matter.current.read(p).heat) > 0.015)


func drive(m: Dictionary, p: VoxelPart, dt: float) -> void:
	if m.stud.holds() and m.stud.part == p:
		m.beam = minf(spec.duration_s, float(m.beam) + dt)


## From the other end of the struck part alone, walk inward until the
## drill meets a live voxel. No neighbouring organ, hand or body qualifies.
func _exit_point(stud: Lodged, heading: Vector3, used: Dictionary) -> Vector3:
	var p := stud.part
	var d := (p.global_basis.inverse() * heading).normalized()
	var first := p.to_local(stud.at())
	var far := p.half_ext.length() + 0.05
	# The wound may be at the rim. Aim through the middle of the part
	# and use the heading to fan out three independent exit tracks.
	var start := first.clamp(-p.half_ext, p.half_ext) * 0.39
	if stud.f is Creature:
		var a := stud.f as Creature
		var cell := a._nearest(p.to_global(start + d * far))
		if cell.x < 0 or used.has(cell) or a.body_for(a._section(cell)) != p:
			return Vector3.INF
		used[cell] = true
		return a.cell_world(cell)
	var points := p.local_positions()
	var step := maxf(0.012, float(p.vf) * float(p.part_scale) * 0.82)
	for i in clampi(ceili(far / step) + 1, 2, 42):
		var sample := start + d * maxf(0.0, far - i * step)
		var best := -1
		var high := 0.01
		for index: int in p.voxels_within(sample, maxf(0.029, 1.29 * step), 18):
			if used.has(index):
				continue
			var point: Vector3 = points[index]
			var gap := (point - first).dot(d)
			if gap > high:
				best = index
				high = gap
		if best >= 0:
			used[best] = true
			return p.to_global(points[best])
	return Vector3.INF


func _comes_in(part: VoxelPart, at: Vector3, way: Vector3) -> Vector3:
	# The queue stores the face separately from the event.
	return at if _outward else super(part, at, way)


func _flower(m: Dictionary) -> void:
	var stud: Lodged = m.stud
	var p := stud.part
	var f := stud.f
	var d := -stud.out()
	var rim := d.cross(UP).normalized() if absf(d.y) < 0.95 else d.cross(Vector3.RIGHT).normalized()
	var each := float(m.share) * Tuning.f("combo.payload_share") / int(m.arms)
	var used: Dictionary = m.taken
	# HitQueue merges simultaneous strikes on a limb. The three barbs
	# emerge in a tiny ripple across frames, each spending its own third.
	for i in range(int(m.next), int(m.next) + 1):
		var heading := d if int(m.arms) == 1 else (d * 0.82 + rim.rotated(d, TAU * i / 3.0)).normalized()
		var at := _exit_point(stud, heading, used)
		if not at.is_finite():
			continue
		# Use the selected surface cell itself. PairCast normally projects
		# an incoming hit to the near face, the opposite of an exit wound.
		_outward = true
		var h := blow(f, p, at, heading, each, "ice", "stab")
		_outward = false
		if h == null:
			continue
		h.point = at
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"school_trial", true)
		h.set_meta(&"seed_exit", true)
		h.set_meta(&"wsz", 0.46)
		h.set_meta(&"depth_k", 0.72)
		eats(h, float(cfg.exit_m) * clampf(sqrt(spec.power / int(m.arms)), 0.56, 1.0))
		m.ends.append({"point": p.to_local(at), "dir": p.global_basis.inverse() * heading})
		splash(at, heading, 6, 2.12, 0.043, Art.COLD, 0.44)
	m.next = int(m.next) + 1
	m.length = float(cfg.grow_m)
	if int(m.next) < int(m.arms):
		m.due = age + 0.034
		return
	m.done = true
	m.fade = age + float(cfg.shine_s)
	if not m.ends.is_empty():
		note("grown", p)
		cue("ice_crack", stud.at())


func _knock(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or p.ward_hit or not hit.get("first", false) or p.school in ["fire", "chaos", "space"]:
		return
	for post: Dictionary in posts:
		if is_instance_valid(post.body) and post.body == hit.get("collider") and not post.has("due"):
			post["due"] = age + Tuning.f("combo.time.replay_s")
			post["face"] = flat_aim() if (hit.dir as Vector3).dot(flat_aim()) < 0.0 else -flat_aim()
			note("primed", post.at)
			cue("snow_glint", hit.at)
			return


func _zone(post: Dictionary) -> void:
	if Salt.here(self, post.at):
		_drop(post)
		return
	super(post)
	if spec.form == "raise":
		var high := root_height()
		for f: Fighter in others():
			if not _allowed(f) or struck.has(f.get_instance_id()):
				continue
			var pos: Vector3 = post.at
			var tip := pos + UP * high
			var target := skin_at(f, tip)
			if tip.distance_to(target) <= 0.62 and sees(tip, target):
				_touch(f, brushes(f, tip, 0.72) if f is Creature else f.torso, target, UP, 0.87, post)
		return
	if not post.shut or not post.has("due") or age < float(post.due):
		return
	var start: Vector3 = post.at + UP * 0.97 + post.face * 0.24
	var reach := float(cfg.mag_m)
	var tip: Vector3 = start + post.face * reach
	if not post.has("opened"):
		post["opened"] = age
		note("spines", tip)
		cue("ice_crack", start)
	for f: Fighter in others():
		if not _allowed(f) or struck.has(f.get_instance_id()):
			continue
		var target := skin_at(f, tip)
		var near_ := Geometry3D.get_closest_point_to_segment(target, start, tip)
		if near_.distance_to(target) > 0.54 or not sees(start, target):
			continue
		var part := brushes(f, near_, 0.72) if f is Creature else f.torso
		_touch(f, part, target, post.face, 0.82, post)


func root_height() -> float:
	return minf(4.26, 0.35 + 1.12 * clampf(age / float(cfg.rise_s), 0.0, 1.0) + 2.79 * age / maxf(spec.duration_s, 0.4))


func _shut(post: Dictionary) -> void:
	if not posts.has(post):
		return
	if spec.form == "raise":
		# A living tip has no invisible full-height collision box.
		post.shut = true
	else:
		super(post)


func _weapon_step() -> void:
	if coat > 0.0 and age >= _sweep_at:
		_sweep_at = age + float(cfg.scan_s)
		for p: SolidPieces.Piece in court.solid.lodged_on(source):
			if not _live(p.part) or p.lodge_tick < _watch_from or p.caster == source or p.kind not in ["stab", "cut"] or weapons.has(p.id) or p.get_meta(&"thawed_barb", 0) == get_instance_id():
				continue
			weapons[p.id] = {"piece": p, "due": age + Tuning.f("combo.time.replay_s")}
			note("barb", p.id)
	for id: int in weapons.keys():
		var q: Dictionary = weapons[id]
		var p: SolidPieces.Piece = q.piece
		if p.state != SolidPieces.LODGED or p.fighter != source or not _live(p.part) or _hot(p.part):
			weapons.erase(id)
			continue
		if age >= float(q.due):
			var frame: Transform3D = court.solid.world_xform(p)
			p.hits = maxi(p.hits, p.bounces + 1)
			court.solid._fall_out(p, true)
			p.vel = (p.vel + frame.basis.z * 1.32).limit_length(3.9)
			weapons.erase(id)
			note("pried", id)
			splash(frame.origin, frame.basis.z, 9, 1.78, 0.052, Art.COLD, 0.55)
			cue("ice_crack", frame.origin)


func tend(_dt: float) -> void:
	_weapon_step()
	for id: int in marks.keys():
		var m: Dictionary = marks[id]
		var link: Lodged = m.stud
		if not link.holds() or not _allowed(link.f) or not _live(link.part):
			marks.erase(id)
			continue
		if _hot(link.part):
			note("melted", link.at())
			marks.erase(id)
			continue
		if not m.done and age >= float(m.due):
			_flower(m)
		if m.done:
			if spec.form == "beam" and held >= 0.0 and not jet.is_empty() and jet.hit.get("part") == link.part:
				m.length = float(cfg.grow_m) + minf(1.14, float(m.beam) * 0.58)
				m.fade = age + float(cfg.shine_s)
			elif age >= float(m.fade):
				marks.erase(id)


func dissolve(at: Vector3, r: float, fire: bool) -> void:
	for id: int in marks.keys():
		var link: Lodged = marks[id].stud
		if link.holds() and link.at().distance_to(at) <= r + 0.13 and sees(at, link.at()):
			marks.erase(id)
			note("melted" if fire else "cancelled", at)
	for id: int in weapons.keys():
		var p: SolidPieces.Piece = weapons[id].piece
		if p.state == SolidPieces.LODGED and court.solid.world_xform(p).origin.distance_to(at) <= r + 0.1:
			p.set_meta(&"thawed_barb", get_instance_id())
			weapons.erase(id)
	if coat > 0.0 and source.torso.global_position.distance_to(at) <= r + 0.71:
		coat = 0.0


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	if school == "chaos":
		dissolve(at, r, false)
		for post: Dictionary in posts:
			if post.has("due") and (post.at + UP * 0.88).distance_to(at) <= r + 0.47:
				post.erase("due")
				post.erase("opened")
				note("cancelled", at)
	else:
		super(school, at, r, energy, from)


func waiting() -> bool:
	return not retired and not weapons.is_empty()


func retire() -> void:
	weapons.clear()
	super()


func paint(out: Array) -> void:
	Bloom.seeds(self, out)


func glows() -> Array:
	for m: Dictionary in marks.values():
		if m.stud.holds():
			return [{"at": m.stud.at(), "c": Bloom.GOLD if not m.done else Art.BLUE, "e": 1.65, "r": 2.17}]
	return super()

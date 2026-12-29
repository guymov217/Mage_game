extends "res://scripts/duel/pairs/pair_forms.gd"
## Life then Blades. The seed lands first. A fixed number of teeth pass
## over the same limb. Retreat tightens them, a step in unwinds them.
## A friend never receives either impact, only a snip and a stitch.
const Leaves := preload("res://scripts/duel/pairs/razorleaf_art.gd")
var coils := {}
var hedge := []
var sapling := Vector3.INF
var lash := {}
var snips := []
var ring_at := Vector3.INF
var _tried := {}
var _ward_skin := false
var _next_check := 0.0


func start() -> void:
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks": [Leaves.STEM, Leaves.MINT], "sparks": [Leaves.SILVER],
		"shape": "leaf", "light": Leaves.MINT, "n": 16}


func busy() -> bool:
	return not coils.is_empty() or not hedge.is_empty() or sapling.is_finite() or not snips.is_empty()


func bolt() -> void:
	_pod(ev.aim_dir)
	cue("vine_out", ev.tip)


func burst() -> void:
	for i in range(-1, 2):
		_pod(ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.burst_deg)) * i))
	cue("vine_out", ev.tip)


func _seed_share() -> float:
	return minf(float(cfg.pod_k), 1.0 / 3.0) if spec.form == "burst" else float(cfg.pod_k)


func _pod(dir: Vector3) -> void:
	var calm := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body("life", budget * _seed_share(), _met, Leaves.flying.bind(float(cfg.pod_m), calm), ev.tip, dir)
	if p == null:
		return
	# Reserve the sweep's automatic blow. A friend takes none and an
	# enemy gets one, even if two seeds reach the same skin.
	p.hits = p.bounces + 1
	p.can_sever = false
	if spec.form == "burst":
		p.set_meta(&"ice_orbit_share", 1.0 / 3.0)


func _met(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if hit.body:
		if spec.form != "burst" or ev.tip.distance_to(hit.at) <= float(cfg.burst_m):
			_touch(hit.fighter, hit.part, hit.at, hit.dir, ev.tip)
	else:
		note("husk", hit.at)
	splash(hit.at, hit.normal, 8, 2.0, 0.052, [Leaves.MINT, Leaves.STEM, Leaves.SILVER], 0.58)


func beam() -> void:
	super()
	cue("stone_whistle", ev.tip)
	_beam_step(0.0)


func wall() -> void:
	hedge = row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k))
	if not hedge.is_empty():
		cue("root_creep", hedge[hedge.size() >> 1])


func nova() -> void:
	ring_at = feet_point()
	cue("release_blades", ring_at)
	for q: Array in near(source.torso.global_position, spec.radius_m):
		var f: Fighter = q[0]
		var p: VoxelPart = q[2] if f is Creature else leg(f)
		if not is_instance_valid(p) or not sees(ring_at + UP * 0.52, p.global_position):
			continue
		_touch(f, p, p.global_position, ring_at.direction_to(p.global_position), ring_at)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("root_creep", at)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.45):
		sapling = at
		cue("root_creep", at)


func imbue() -> void:
	set_coat(_rustle)
	cue("vine_out", source.torso.global_position)


func _rustle(_h: HitEvent, p: VoxelPart) -> void:
	# The outer skin flies off once. No retaliatory hit, and no
	# ordinary stone or distant caster can spend the rescue charge.
	if retired or _ward_skin or not is_instance_valid(p):
		return
	_ward_skin = true
	splash(p.global_position, UP, 8, 1.9, 0.045, [Leaves.SILVER, Leaves.STEM], 0.65)
	note("shed", p)


func _snip(f: Fighter, must_bind: bool) -> bool:
	var broken := 0
	for g: Node in get_tree().get_nodes_in_group(&"pair_grips"):
		if is_instance_valid(g) and not g.is_queued_for_deletion() and not g.get("done") \
				and g.get("f") == f and g.has_method(&"release"):
			g.release("rescued")
			broken += 1
	for c: Node in home._alive():
		if c != self and not c.retired and c.has_method(&"free_life_bond") and c.free_life_bond(f):
			broken += 1
	# Let the social system retire the actual joint and both endpoints.
	var holder := f.grabbed_by as Fighter
	if is_instance_valid(holder) and holder.holding is Dictionary:
		var grip: Dictionary = holder.holding
		if grip.get("target") is Dictionary and grip.target.get("f") == f and grip.get("limb") == null \
				and grip.has("joint") and grip.has("extra"):
			Social.new(court).let_go(holder)
			broken += 1
	if must_bind and broken == 0:
		return false
	var worst: VoxelPart
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or SpellHits.cauterized(p) or p.bleed <= 0.0 or p.artery > 0.0:
			continue
		if f == source and ev.blood_debt > 0.0 and p == casting_arm():
			continue
		if worst == null or p.bleed > worst.bleed:
			worst = p
	if worst != null and not preload("res://scripts/duel/pairs/life_suture.gd").extract(worst):
		worst.bleed = 0.0
		note("closed", worst)
	if broken > 0:
		note("rescued", f)
	var at := worst.global_position if worst != null else f.torso.global_position
	snips.append({"at": at, "born": age})
	cue("vine_snap", at)
	note("snip", f)
	return true


func _check_sap() -> void:
	if coat <= 0.0 or not home.can_hit(source):
		return
	if not is_instance_valid(source.grabbed_by) and age < _next_check:
		return
	_next_check = age + 0.05
	if _snip(source, true):
		coat = 0.0
		note("shed", source)
		note("spent", source)


func _safe(f: Fighter, p: VoxelPart) -> bool:
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or p.fighter != f:
		return false
	return not DuelDodge.passing(f)


func _can_coil(f: Fighter, p: VoxelPart) -> bool:
	if p.stone or p.frozen_until > VoxelPart.clock() or Knockback.guarded(f):
		return false
	if f is Creature:
		return home.room.yields(f) > 0.0 and not (f as Creature).reactor().guarded()
	return f.state == "stand" and not friend(f)


func _touch(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, root: Vector3) -> void:
	if retired or f == source or not _safe(f, p):
		return
	var id := f.get_instance_id()
	if _tried.has(id):
		return
	_tried[id] = true
	if not f is Creature and friend(f):
		_snip(f, false)
		return
	var way := flat_aim() if dir.is_zero_approx() else dir.normalized()
	var offset := (f.torso.global_position - root).slide(UP)
	var axis := offset.normalized() if not offset.is_zero_approx() else flat_aim()
	if spec.form == "rune":
		# Directly over the seed, either shin can lie on the far side of
		# the centre. Use the planted direction there. The impulse and
		# the saw now agree on which step would unwind the loop.
		if offset.length() < f.torso.half_ext.x:
			axis = flat_aim()
		way = (axis + UP * 0.24).normalized()
	if warded(f, way, at, "life"):
		return
	var h := blow(f, p, at, way, budget * _seed_share(), "life")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"depth_k", 0.24)
	h.set_meta(&"leaf_pod", true)
	var push := way.slide(UP).normalized()
	if push.is_zero_approx():
		push = flat_aim()
	pay_off(f, push, float(cfg.recoil_mps), Leaves.flash(), "life")
	note("pod", p)
	if not _can_coil(f, p):
		return
	var span := float(cfg.hold_s) * clampf(spec.power, 0.6, 1.0) * float(home.room.dazes(f))
	if not RuneTrap.claim_control(f, span):
		return
	var side := (p.to_local(h.point)).clamp(-p.half_ext, p.half_ext)
	var toward := -axis if spec.form == "rune" else (source.torso.global_position - f.torso.global_position).slide(UP).normalized()
	coils[id] = {"id": id, "f": f, "p": p, "a": side, "out": p.global_basis.inverse() * -way,
		"root": root, "axis": axis, "toward": toward, "start": f.torso.global_position,
		"born": age, "end": age + span, "next": age + float(cfg.settle_s), "teeth": 0,
		"tight": 0.0, "last": age, "ease": 0.0, "slack_until": 0.0}
	note("coil", f)
	cue("stone_whistle", at)


func _part(q: Dictionary, why: String) -> void:
	coils.erase(q.id)
	if is_instance_valid(q.f) and is_instance_valid(q.p):
		note(why, q.f)
		cue("vine_snap", q.p.global_position)


func free_life_bond(f: Fighter) -> bool:
	if not is_instance_valid(f) or not coils.has(f.get_instance_id()):
		return false
	_part(coils[f.get_instance_id()], "rescued")
	return true


## A taut first tooth seats against the surface under the pod. Its narrow
## silver tip is 0.18 * 0.60 of the frond length (Leaves._frond). Never
## seek another hit point or another limb. Cloth, armour and the ordinary
## cut still decide whether this tooth can open anything.
func _tooth_depth(p: VoxelPart, anchor: Vector3, inward: Vector3, tight: float, first: bool) -> float:
	var low := float(cfg.min_depth)
	var high := float(cfg.max_depth)
	var depth := lerpf(low, high, tight)
	if not first or tight <= 0.0 or p.fighter is Creature:
		return depth
	var reach := minf(p.vf * p.part_scale, float(cfg.edge_m) * 0.18 * 0.60) * 0.5
	var skin := HitChips._layers(p, p.voxels_within(anchor, reach), 1)
	for i: int in skin:
		if p.bone[i] or p.organ[i] != 0 or (p.local_of(i) - anchor).dot(inward) < 0.0:
			continue
		# Ease into the same depth ceiling. A slack coil gains nothing.
		return lerpf(low, high, tight * (2.0 - tight))
	return depth


func _pass(q: Dictionary) -> void:
	var p: VoxelPart = q.p
	var way: Vector3 = -(p.global_basis * q.out).normalized()
	if way.is_zero_approx():
		return
	var at: Vector3 = p.to_global(q.a)
	var hard := float(q.tight)
	var tooth := budget * minf(Tuning.f("combo.payload_share"), 1.0 - float(cfg.pod_k)) / int(cfg.teeth)
	var h := blow(q.f, p, at, way, tooth * lerpf(0.51, 1.0, hard), "blades", "cut")
	if h == null:
		return
	var edge := way.cross(UP).normalized()
	if edge.is_zero_approx():
		edge = way.cross(Vector3.RIGHT).normalized()
	var depth := _tooth_depth(p, q.a, -q.out, hard, int(q.teeth) == 0)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"depth_k", depth)
	h.set_meta(&"leaf_tooth", true)
	SpellHits.set_edge(h, edge.rotated(way, 0.32 if int(q.teeth) % 2 else -0.32) * float(cfg.edge_m))
	q.teeth += 1
	note("depth", depth)
	note("sawn", p)
	cue("impact_blades_body", at)


func _wind(q: Dictionary, dt: float) -> void:
	if not is_instance_valid(q.f) or not is_instance_valid(q.p):
		coils.erase(q.id)
		return
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if age >= float(q.end) or not _safe(f, p) or not _can_coil(f, p):
		_part(q, "loose")
		return
	if spec.form == "beam" and (held < 0.0 or age - float(q.last) > float(cfg.beam_grace_s)):
		_part(q, "unwound")
		return
	for spark_: Dictionary in p.spots:
		if spark_.kind == "fire" and spark_.t > 0.0:
			_part(q, "burned")
			return
	var step: Vector3 = (f.torso.global_position - q.start).slide(UP)
	if step.length() > float(cfg.break_m):
		_part(q, "loose")
		return
	var velocity := f.torso.linear_velocity.slide(UP)
	var inward := velocity.dot(q.toward)
	var away := velocity.dot(q.axis)
	var relaxing := inward > float(cfg.slack_mps) or away < -float(cfg.slack_mps)
	if relaxing:
		q.ease += maxf(inward, -away) * dt
		q.tight = 0.0
		# A few recoil ticks can interrupt a real step. Keep the first
		# tooth off the sleeve briefly once the loop is halfway undone.
		# Only measured inward speed adds distance or frees the victim.
		if int(q.teeth) == 0 and float(q.ease) >= float(cfg.release_m) * 0.5 and not f is Creature:
			q.slack_until = age + float(cfg.settle_s) / 6.0
		if float(q.ease) >= float(cfg.release_m):
			_part(q, "slack")
		return
	if away >= float(cfg.slack_mps):
		q.slack_until = 0.0
	if age < float(q.slack_until):
		return
	# Do not feed recoil into the first pass.
	if age < float(q.born) + float(cfg.settle_s):
		return
	q.tight = clampf(away / float(cfg.hard_mps), 0.0, 1.0)
	if f is Creature:
		# Creature cores walk under their own drive. Apply a little drag
		# only along the outward axis, preserving the creature's sidestep.
		var drag: Vector3 = q.axis * minf(maxf(0.0, away), float(cfg.drag_mps2) * dt * home.room.yields(f))
		for part: VoxelPart in f.parts:
			if is_instance_valid(part) and not part.freeze and not part.severed and not part.missing:
				part.apply_central_impulse(-drag * part.mass)
	else:
		f.slow(2.5 * dt, lerpf(0.92, float(cfg.slow_k), float(q.tight)))
	if age >= float(q.next) and int(q.teeth) < int(cfg.teeth):
		q.next = age + float(cfg.beat_s)
		_pass(q)


func _beam_step(dt: float) -> void:
	lash = stream(dt)
	if lash.is_empty() or lash.hit.get("fighter") == null:
		return
	var f: Fighter = lash.hit.fighter
	if not is_instance_valid(f):
		return
	_touch(f, lash.hit.part, lash.hit.at, lash.dir, lash.from)
	var id := f.get_instance_id()
	if coils.has(id):
		coils[id].last = age


func _stand(at: Vector3, r: float, tree: bool) -> void:
	var centre := at + UP * (float(cfg.wall_high_m) * 0.47)
	for f: Fighter in others():
		if _tried.has(f.get_instance_id()) or flat_gap(f, at) > r:
			continue
		var p := brushes(f, centre, r) if f is Creature else leg(f)
		if not is_instance_valid(p) or absf(p.global_position.y - centre.y) > float(cfg.wall_high_m) * 0.6 or not sees(centre, p.global_position):
			continue
		_touch(f, p, p.global_position, centre.direction_to(p.global_position), at)
		if tree and _tried.has(f.get_instance_id()):
			snips.append({"at": p.global_position, "from": centre, "born": age})


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	snips = snips.filter(func(s): return age - float(s.born) < 0.32)
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
		if p.in_flight() and spec.form == "burst" and p.pos.distance_to(ev.tip) > float(cfg.burst_m):
			p.state = SolidPieces.GONE
	_check_sap()
	_beam_step(dt)
	if age >= spec.duration_s:
		hedge.clear()
		sapling = Vector3.INF
	if sapling.is_finite() and age >= float(cfg.tree_s):
		_stand(sapling, float(cfg.tree_m), true)
	for at: Vector3 in hedge:
		_stand(at, float(cfg.wall_half_m), false)
	if not trap.is_empty() and age >= float(trap.arm):
		for f: Fighter in others():
			if f.in_air() or DuelDodge.passing(f) or flat_gap(f, trap.at) > float(trap.r):
				continue
			var p := leg(f)
			var base: Vector3 = trap.at
			if is_instance_valid(p) and sees(base + UP * 0.12, p.global_position):
				_touch(f, p, p.global_position, base.direction_to(p.global_position), base)
				note("sprung", f)
				trap.clear()
				break
	for q: Dictionary in coils.values():
		_wind(q, dt)


func _burn_or_blunt(at: Vector3, r: float, reason: String) -> void:
	for q: Dictionary in coils.values():
		if not is_instance_valid(q.p):
			continue
		var p: VoxelPart = q.p
		var edge := p.to_global(p.to_local(at).clamp(-p.half_ext, p.half_ext))
		if edge.distance_to(at) <= r + 0.07 and sees(at, edge):
			_part(q, reason)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.state = SolidPieces.GONE
			note(reason, p.pos)
	for post: Vector3 in hedge.duplicate():
		if Geometry3D.get_closest_point_to_segment(at, post, post + UP * float(cfg.wall_high_m)).distance_to(at) <= r:
			hedge.erase(post)
			note(reason, post)
	if sapling.is_finite() and at.distance_to(Geometry3D.get_closest_point_to_segment(at, sapling, sapling + UP * 1.8)) <= r:
		sapling = Vector3.INF
		note(reason, at)
	if not trap.is_empty() and at.distance_to(trap.at) <= r + 0.16:
		trap.clear()
		note(reason, at)
	if reason == "burned" and coat > 0.0 and is_instance_valid(source) and brushes(source, at, r) != null:
		coat = 0.0
		note(reason, at)


func felt(school: String, at: Vector3, r: float, _energy: float, _away: Vector3) -> void:
	if school in ["earth", "ice"]:
		_burn_or_blunt(at, r, "blunted")


func flame(at: Vector3, r: float) -> void:
	_burn_or_blunt(at, r, "burned")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if sapling.is_finite() and near_flat(sapling, at, float(cfg.tree_m)):
		return sapling
	for foot: Vector3 in hedge:
		if near_flat(foot, at, float(cfg.wall_half_m)):
			return foot
	return Vector3.INF


func retire() -> void:
	super()
	coils.clear()
	hedge.clear()
	snips.clear()
	trap.clear()
	lash.clear()
	sapling = Vector3.INF
	held = -1.0
	coat = 0.0
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func paint(out: Array) -> void: Leaves.paint(self, out)
func glows() -> Array: return Leaves.glows(self)

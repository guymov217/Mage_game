extends "res://scripts/duel/pairs/wind_bones.gd"
## Necromancy then Blades. A moving hunter may finish one existing
## wound on a signalled swing. Every other edge stops at bone.
const Hook := preload("res://scripts/duel/pairs/hook_line.gd")
const Crawl := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Art := preload("res://scripts/duel/pairs/bone_carrier_art.gd")
const Edge := preload("res://scripts/duel/pairs/searing_art.gd")
const Body := preload("res://scripts/duel/pairs/measure_body.gd")
var target: Fighter
var marked: VoxelPart
var ground_tooth := Vector3.INF
var carried: VoxelPart
var _grasp_local := Vector3.ZERO
var _catch_pending := false
var crawler: Crawl
var charge := 0.0
var rest := 0.0
var taken := 0.0
var _once := false
var _ready_cut := false
var _record := {}
var _reply := {}
var _return_path := Vector3.FORWARD
var _retreat_m := 0.0
var _spear: SolidPieces.Piece
var aim_at := Vector3.INF


func start() -> void:
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks":Rib.BONE, "sparks":[Art.MOON, Hands.IVORY], "light":Art.MOON, "n":15}


func busy() -> bool:
	return super() or ground_tooth.is_finite() or is_instance_valid(crawler) or not _reply.is_empty()


static func prepared(f: Fighter, p: VoxelPart) -> bool:
	return (is_instance_valid(f) and f.alive and not f.untouchable and is_instance_valid(p) and p.fighter == f
		and (p.fracture >= 1 or p.hanging or p.alive_count < p.fx.size())
		and not p.stone and p.frozen_until <= VoxelPart.clock() and Hook.prepared(f, p, p.global_position))


func _weak(f: Fighter, from: Vector3, moving: bool, legs := false) -> VoxelPart:
	if f is Creature:
		return brushes(f, from, 99.0)
	var best := -INF
	var found: VoxelPart
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p.stone or p.frozen_until > VoxelPart.clock():
			continue
		if legs and not (p.part_name.begins_with("shin") or p.part_name.begins_with("thigh")):
			continue
		if moving:
			if not walker.clear_to(p.global_position):
				continue
			# A limb hidden behind the torso cannot be picked through it.
			var centre := f.torso.global_position
			var near_ := Geometry3D.get_closest_point_to_segment(centre, from, p.global_position)
			if p != f.torso and p != f.head and near_.distance_to(centre) < 0.141:
				continue
		elif not sees(from, p.global_position):
			continue
		var score := (2.0 if prepared(f, p) else 0.0) + 1.0 - clampf(p.integrity, 0.0, 1.0)
		score -= minf(0.09, from.distance_to(p.global_position) * 0.008)
		if score > best:
			best = score
			found = p
	return found


func _edge(f: Fighter, p: VoxelPart, way: Vector3, k: float, impact := Vector3.INF) -> void:
	if not eligible(f) or not is_instance_valid(p) or p.severed or p.missing or struck.has(f.get_instance_id()):
		return
	if p.stone or p.frozen_until > VoxelPart.clock():
		note("stopped", p)
		return
	if way.is_zero_approx():
		way = flat_aim()
	way = way.normalized()
	# Spears and beams also carry measured contacts. Only a raised hunter
	# can finish the prequalified wound, never a projectile or ray.
	var aimed := impact.is_finite()
	var at := impact if aimed else p.global_position
	if warded(f, way, at, "necromancy"):
		return
	var may_finish := aimed and spec.form == "raise" and not _once and _ready_cut and marked == p and prepared(f, p)
	var h := blow(f, p, at, way, budget * k * float(cfg.hit_k), "blades", "cut")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"hunter", cast_id)
	h.set_meta(&"depth_k", minf(by_size("depth"), float(cfg.core_k if p == f.head or p == f.torso else cfg.fresh_k)))
	SpellHits.set_edge(h, Edge.edge(way, -0.32) * float(cfg.edge_m))
	SpellHits.set_cast(h, _record)
	if may_finish:
		h.set_meta(&"carrier_aim", p.get_instance_id())
		_once = true
	var dir := way.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	pay_off(f, dir, float(cfg.push_mps) / maxf(0.1, Tuning.f("knockback.gain_hit")), Rib.print_of(), "blades")
	splash(h.point, -way, 9, 2.2, 0.056, Rib.BONE)
	if aimed:
		note("edge_at", at)
	note("edge", p)
	cue("impact_blades_body", at)


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if get_meta(&"rolled_receipt","")=="chaos+blades":
		return
	if (retired or not is_instance_valid(walker) or not h.has_meta(&"carrier_aim") or h.get_meta(&"hunter", -1) != cast_id
			or p.get_instance_id() != int(h.get_meta(&"carrier_aim")) or marked != p or target != f or float(res.get("dmg", 0.0)) <= 0.0 or res.get("blocked", false)
			or not prepared(f, p) or not eligible(f) or Knockback.guarded(f) or not walker.clear_to(p.global_position)
			or walker.gap(p.global_position) > float(cfg.reach_m) or _record.has("severed_part")):
		return
	# The swing was already qualified before the blow, and is still
	# qualified after contact. Keep every remaining cell as Hook does.
	var keep := PackedInt32Array()
	for i in p.alive.size():
		if p.alive[i]:
			keep.append(i)
	if keep.is_empty():
		return
	var detached := {"severed":[], "removed":[]}
	f.sever(p, detached, keep)
	if not p.severed:
		return
	_record["severed_part"] = p
	p.set_meta(&"carried_bone", cast_id)
	carried = p
	taken = age
	_grasp_local = p.to_local(res.get("contact_point", h.point))
	_catch_pending = true
	_return_path = -walker.face
	note("taken", p)
	cue("bone_click", p.to_global(_grasp_local))


func bolt() -> void:
	_spear = _throw(ev.aim_dir, 1.0)
	cue("stone_whistle", ev.tip)


func _throw(d: Vector3, k: float) -> SolidPieces.Piece:
	var p := throw_body("necromancy", budget * k, _land.bind(k), Art.flight, ev.tip, d, by_size("speed_mps"))
	if p != null:
		p.kind = "cut"
		p.g = 0.0
		p.hits = p.bounces + 1
		p.can_sever = false
		if spec.form == "burst":
			p.set_meta(&"ice_orbit_share", k)
	return p


func _land(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
	elif hit.get("fighter") != null:
		_edge(hit.fighter, hit.part, hit.dir, k, hit.at)
	else:
		splash(hit.at, hit.normal, 14, 2.4, 0.081, Rib.BONE)
		note("blocked", hit.at)


func _seek(dt: float) -> void:
	if _spear == null or not _spear.in_flight() or _spear.ward_hit or _spear.has_meta(&"blunted"):
		return
	var p := _spear
	var dir := p.vel.normalized()
	for f: Fighter in others():
		if not eligible(f):
			continue
		var best := _weak(f, p.pos, false)
		if not is_instance_valid(best) or (not prepared(f, best) and best.integrity >= 0.999):
			continue
		var toward := p.pos.direction_to(best.global_position)
		var arc := dir.angle_to(toward)
		if arc < 0.001 or arc > deg_to_rad(float(cfg.seek_deg)):
			continue
		p.vel = dir.slerp(toward, minf(1.0, dt * float(cfg.turn_rate) / arc)) * p.vel.length()
		if not told.has("seeking"):
			note("seeking", best)
		break


func burst() -> void:
	for i in [-1,0,1]:
		_throw(ev.aim_dir.rotated(UP, float(i) * 0.14), 1.0 / 3.0)
	cue("stone_whistle", ev.tip)


func nova() -> void:
	var a := source.torso.global_position - UP * 0.58
	pulse(a, flat_aim(), float(cfg.ring_m), true)
	cue("stone_whistle", a)
	for item: Array in near(a + UP * 0.32, float(cfg.ring_m)):
		var p := _weak(item[0], a, false, true)
		if is_instance_valid(p):
			_edge(item[0], p, a.direction_to(p.global_position), 0.89)


func raise() -> void:
	var foot := spot_ahead()
	if not foot.is_finite():
		return
	lasting = true
	if not assemble(Hands.nearest(self, foot, float(cfg.bone_m)), foot, flat_aim(), 1.0):
		ground_tooth = foot
		cue("stone_whistle", foot)


func imbue() -> void:
	set_coat(func(h: HitEvent, p: VoxelPart):
		if retired or not is_instance_valid(p):
			return
		coat = 0.0
		_reply = coat_hit(h, p.global_position)
		note("shed", p))


func _walk(way: Vector3, speed: float, dt: float) -> void:
	var next := walker.floor_at(walker.global_position + way * dt * speed)
	if not next.is_finite():
		return
	var before := walker.global_position
	walker.face = way
	walker.move_and_collide(next - before)
	walker.stride += before.distance_to(walker.global_position) * 6.6


func _drop() -> void:
	if is_instance_valid(carried) and carried.get_meta(&"carried_bone", -1) == cast_id:
		carried.remove_meta(&"carried_bone")
	_catch_pending = false
	carried = null


func _carry_away(dt: float) -> void:
	var w := walker
	if not carried.is_inside_tree() or carried.missing or carried.freeze or carried.spots.any(func(s): return s.kind == "fire" and s.t > 0.0):
		_drop()
		note("dropped")
		w.retire()
		return
	w.curl = minf(1.0, (age - taken) * 3.2)
	w.palm = carried.to_global(_grasp_local)
	# Back away facing the cut. Turning first would pull the loose body
	# through the hunter's solid chest instead of into its closing hands.
	w.fist = move_toward(w.fist, 0.0, dt * 4.2)
	var goal := w.global_position + UP * (0.52 + 0.39 * w.curl) + w.face * (0.56 + 0.45 * w.curl)
	var delta := goal - carried.global_position
	if delta.length() > 2.36 or not w.clear_to(carried.global_position):
		_drop()
		w.retire()
		note("escaped")
		return
	# A point strike now imparts its recoil to this very limb. On the
	# first step after detachment the closing hand absorbs only momentum
	# travelling away from it. Later blows can still knock the part loose.
	var catch_dv := Vector3.ZERO
	if _catch_pending and age > taken:
		_catch_pending = false
		var inward := delta.normalized()
		var outward := maxf(0.0, -carried.linear_velocity.dot(inward))
		catch_dv = inward * minf(outward, Tuning.f("knockback.part_dv_max"))
	var velocity_ := (delta * 8.6).limit_length(float(cfg.transfer_mps))
	var change := (velocity_ - carried.linear_velocity - catch_dv).limit_length(float(cfg.transfer_mps2) * dt)
	carried.apply_central_impulse((catch_dv + change) * carried.mass)
	# Only real, unobstructed steps while the part is within grasp
	# count toward the carry. A pinned walker cannot animate in place.
	var pace := float(cfg.return_mps)
	if delta.length() >= 0.67 or pace <= 0.0:
		return
	var before := w.global_position
	_walk(_return_path, pace, dt)
	w.face = -_return_path
	_retreat_m += clampf((w.global_position - before).dot(_return_path), 0.0, pace * dt)
	if _retreat_m < pace * Tuning.f("combo.bone_carrier.carry_s"):
		return
	note("retreated", _retreat_m)
	var piece := carried
	_drop()
	var crawl := Crawl.new()
	if crawl.wake(self, piece):
		crawler = crawl
	else:
		crawl.free()
		note("full")
	w.retire()


func act(dt: float) -> void:
	if is_instance_valid(carried):
		_carry_away(dt)
		return
	if charge <= 0.0:
		walker.recover_hand(dt)
	walker.fist = move_toward(walker.fist, 0.0, dt * 3.4)
	if rest > 0.0:
		rest -= dt
		return
	var origin := walker.global_position + UP * 1.04
	if charge > 0.0:
		charge = maxf(0.0, charge - dt)
		walker.breath = 1.0 - charge / float(cfg.wind_s)
		walker.fist = smoothstep(0.35, 1.0, walker.breath)
		var touch := walker.swing_hand(walker.breath)
		if touch.is_empty() and charge > 0.0:
			return
		charge = 0.0
		walker.breath = 0.0
		rest = float(cfg.pause_s)
		cue("stone_whistle", origin)
		var limb: VoxelPart = touch.get("part")
		if is_instance_valid(limb) and eligible(target) and Body.hostile(self, target) and limb.fighter == target and not limb.severed and not limb.missing:
			_edge(target, limb, touch.way, 1.0, touch.at)
			return
		note("miss")
		return
	var nearest := INF
	for f: Fighter in others():
		if not eligible(f) or not Body.hostile(self, f) or struck.has(f.get_instance_id()):
			continue
		var p := _weak(f, origin, true)
		if is_instance_valid(p) and preload("res://scripts/duel/pairs/scent_hunt.gd").prefer(f, source, target if is_finite(nearest) else null, p.global_position.distance_to(origin), nearest):
			nearest = p.global_position.distance_to(origin)
			target = f
			marked = p
	if not is_finite(nearest):
		return
	var way := (marked.global_position - origin).slide(UP).normalized()
	if way.is_zero_approx():
		return
	if nearest > float(cfg.reach_m):
		_walk(way, float(cfg.walk_mps), dt)
		return
	walker.face = way
	_ready_cut = prepared(target, marked)
	aim_at = marked.global_position
	walker.wind_hand(aim_at, float(cfg.reach_m), 1.0)
	charge = float(cfg.wind_s)
	note("aimed", marked)
	if _ready_cut:
		note("qualified", marked)
	cue("hand_open", origin)


func _stationary() -> void:
	if ground_tooth.is_finite() and age > float(cfg.rise_s):
		var from := ground_tooth + UP * 0.64
		pulse(from, flat_aim(), float(cfg.bare_m), false)
		for item: Array in near(from, float(cfg.bare_m)):
			var p := _weak(item[0], from, false)
			if is_instance_valid(p):
				_edge(item[0], p, from.direction_to(p.global_position), 0.76)
				note("bare_edge")
				break
		ground_tooth = Vector3.INF
	if not trap.is_empty():
		var f := sprung(true)
		if is_instance_valid(f):
			var p := leg(f)
			var a: Vector3 = trap.at + UP * 0.19
			if is_instance_valid(p) and sees(a, p.global_position):
				_edge(f, p, a.direction_to(p.global_position), 0.86)
				trap.clear()
				cue("stone_whistle", a)
	if age >= float(cfg.arm_s):
		for foot: Vector3 in posts:
			for item: Array in near(foot + UP, float(cfg.gate_m)):
				var p: VoxelPart = item[2]
				_edge(item[0], p, flat_aim(), 0.85)
	if not _reply.is_empty():
		var a: Vector3 = _reply.at
		for f: Fighter in others():
			if not coat_from(f, _reply):
				continue
			var p := brushes(f, a, float(cfg.coat_m))
			if is_instance_valid(p) and sees(a, p.global_position):
				_edge(f, p, a.direction_to(p.global_position), 0.75)
				cue("stone_whistle", a)
				break
		_reply.clear()


func dismiss(body: Walker) -> void:
	_drop()
	super(body)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if retired or school not in ["life","ice","earth","fire"]:
		return
	if is_instance_valid(crawler) and crawler.alive() and school in ["life","fire"] and crawler.part.global_position.distance_to(at) <= r:
		crawler.retire()
		note("dusted_limb")
	if is_instance_valid(carried) and school in ["life","fire"] and carried.global_position.distance_to(at) <= r:
		_drop()
		note("dropped")
	if school == "fire":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.state = SolidPieces.GONE
			note("stopped")
	if is_instance_valid(walker) and walker.gap(at) <= r:
		rest = float(cfg.pause_s)
		charge = 0.0
		walker.breath = 0.0
		note("stopped")
	if ground_tooth.is_finite() and near_flat(ground_tooth, at, r):
		ground_tooth = Vector3.INF


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	_seek(dt)
	_stationary()
	jet = stream(dt)
	if not jet.is_empty() and age > next_breath:
		next_breath = age + float(cfg.beat_s)
		if jet.hit.get("fighter") != null:
			_edge(jet.hit.fighter, jet.hit.part, jet.dir, float(cfg.beam_k), jet.to)
	if is_instance_valid(crawler):
		crawler.step(dt)


func retire() -> void:
	super()
	ground_tooth = Vector3.INF
	_reply.clear()
	if is_instance_valid(crawler):
		crawler.retire()


func _exit_tree() -> void:
	_drop()
	if is_instance_valid(crawler):
		crawler.retire()
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)

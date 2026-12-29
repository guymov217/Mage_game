extends "res://scripts/duel/pairs/mass_stone.gd"
## Earth first. The travelling rock stays the heart of a new solid
## guardian. Only real, nearby, unspent bones can grow grasping arms.
const Heart := preload("res://scripts/duel/pairs/cairn_heart_art.gd")
const Guard := preload("res://scripts/duel/pairs/ossuary_guard.gd")
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
var keeper: Guard
var last_target: VoxelPart
var heart: SolidPieces.Piece
var bones := []
var claws := []
var began := -1.0
var ended := -1.0
var raised := false
var waited := {}
var _swung := {}
var _arm_lost := false


func start() -> void:
	lasting = true
	court.solid.contacted.connect(_against)
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.STRATA, "sparks": [Heart.EMERALD, Hands.IVORY], "light": Heart.EMERALD, "shape":"block", "n":14}


func supports(f: Fighter) -> bool:
	return super(f) and not _allied_summon(f)


func launch_stone(dir: Vector3, k := 1.0) -> void:
	var p := throw_body("earth", budget * k, _land, Heart.flight, ev.tip, dir, float(cfg.strike_mps))
	if p != null:
		p.mass_kg = stone_mass()
		p.g = 0.0
		p.can_sever = false
		p.hits = p.bounces + 1
		p.set_meta(&"strike_k", k)
		heart = p


func surface(hit: Dictionary, _k: float) -> void:
	if not hit.get("curtain", false):
		var a: Vector3 = hit.at + hit.normal * 0.09
		_wait(a, false)


func after(_f: Fighter, at: Vector3, _d: Vector3) -> void:
	if spec.form in ["bolt", "beam", "imbue", "rune"]:
		_wait(at, false)


func burst() -> void:
	sweep(float(cfg.burst_m), true)
	var d := flat_aim()
	_wait(feet_point() + d.cross(UP) * 1.22 + d * 0.48, true)


func nova() -> void:
	sweep(float(cfg.nova_m), false)
	var origin := feet_point()
	var closest := Hands.nearest(self, origin, float(cfg.bone_m))
	_wait(closest.get("at", origin + flat_aim() * 1.37), false)


func spray(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < beat_at or jet.hit.is_empty():
		return
	beat_at = age + float(cfg.beat_s)
	if is_instance_valid(jet.hit.get("fighter")):
		receive(jet.hit.fighter, jet.hit.part, jet.to, jet.dir)
	else:
		_wait(jet.to - jet.dir * 0.09, false)


func build(at: Vector3, post: bool) -> void:
	_wait(at, not post)


func worn(h: HitEvent, p: VoxelPart) -> void:
	if coat > 0.0 and h.kind != "burn" and h.momentum() > 0.0:
		super(h, p)
		coat = 0.0


func _answer() -> void:
	super()
	if told.has("shed"):
		coat = 0.0


func _wait(at: Vector3, fixed: bool) -> void:
	if raised or retired or not waited.is_empty() or not at.is_finite():
		return
	var floor_at := ground(at)
	if not floor_at.is_finite():
		return
	waited = {"at": floor_at, "fixed": fixed, "due": age + float(cfg.heave_s)}
	note("heart", floor_at)
	cue("rock_roll", floor_at)


func _space() -> bool:
	if duel == null:
		return home.room.d.projectiles.summon_space()
	var places := Tuning.i("duel.max_summons")
	for child: Node in court.get_children():
		if child.get_meta(&"raised_by", -1) == source.get_instance_id() and not child.is_queued_for_deletion():
			places -= 1
	return places > 0


func _rise() -> void:
	var a: Vector3 = waited.at
	var fixed: bool = waited.fixed
	waited.clear()
	raised = true
	if not _space():
		note("full")
		return
	var d := flat_aim()
	var side := d.cross(UP)
	var size := Vector3(0.91, 1.79, 0.9)
	match spec.form:
		"wall": size = Vector3(float(cfg.wall_half_m) * 2.0, 1.53, 0.55)
		"burst": size = Vector3(1.39, 1.21, 0.93)
		"raise": size = Vector3(1.03, 2.28, 0.91)
	var candidate := Guard.new()
	for v: Vector3 in [Vector3.ZERO, -d * 0.81, -d * 1.19, side * 1.05, -side * 1.05, d * 1.06]:
		var at := ground(a + v)
		if not at.is_finite() or absf(at.y - a.y) > 0.33 or not sees(a + UP * 0.29, at + UP * 0.29):
			continue
		if not candidate.plant(self, at, size, d, not fixed):
			continue
		keeper = candidate
		break
	if not is_instance_valid(keeper):
		candidate.free()
		note("no_room")
		return
	keeper.set_meta(&"raised_by", source.get_instance_id())
	keeper.hp = minf(keeper.hp, float(Tuning.value("lab.ossuary").cover_J)) * Tuning.f("combo.payload_share")
	if duel == null:
		home.room.d.projectiles.register_summon(keeper)
	if heart != null and spec.form == "bolt":
		keeper.set_meta(&"cairn_heart", heart)
	# Spend only after the full-size body has passed its collision
	# check and a summon slot belongs to it. One arm per real source.
	for i in 2:
		if _arm_lost:
			break
		var stock := Hands.nearest(self, a, float(cfg.bone_m))
		if stock.is_empty() or not Hands.spend(stock):
			break
		bones.append(stock.at)
	began = age
	ended = age + float(cfg.guard_s)
	home.scar.mark(keeper.global_position, 0.55, "soil")
	splash(keeper.global_position, UP, 18, 2.8, 0.093, Art.STRATA)
	cue("chunk_rise", a)
	note("risen", keeper.global_position)
	note("arms", bones.size())
	for item: Array in near(a + UP * 0.81, float(cfg.heave_m)):
		var p: VoxelPart = item[2]
		var axis := (p.global_position - a).slide(UP).normalized()
		punch(item[0], p, p.global_position, (axis + UP * 0.34).normalized(), 0.76)


func _can_swing(f: Fighter) -> bool:
	if not is_instance_valid(f) or f == source or _swung.has(f.get_instance_id()) or not eligible(f) or Suture.friendly(self, f):
		return false
	if _allied_summon(f):
		return false
	return not struck.has(f.get_instance_id()) or not bones.is_empty()


func strength() -> float:
	return Tuning.f("combo.bone_stone.grip_per_bone") * bones.size()


func _wind_guard(g: Guard, from: Vector3) -> void:
	var aim := skin_at(g.target, from)
	var axis := (aim - from).slide(UP).normalized()
	if not g.walks:
		# A long rampart strikes from the nearest face, never its centre.
		var local := g.frame.to_local(aim)
		var half := g.box.size * 0.5
		var excess := local.abs() - half
		var normal := Vector3.RIGHT * signf(local.x) if excess.x > excess.z else Vector3.BACK * signf(local.z)
		axis = g.global_basis * normal
	if axis.is_zero_approx():
		axis = g.way
	var side := axis.cross(UP)
	var centre := g.frame.to_global(g.frame.to_local(aim).clamp(-g.box.size * 0.5, g.box.size * 0.5))
	if g.walks:
		centre = from + axis * g.full.z * 0.5
	centre.y = clampf(aim.y, g.global_position.y + 0.22, g.global_position.y + g.full.y - 0.12)
	g.stone_side = 1 if bones.size() > 1 and (aim - from).dot(g.way.cross(UP)) > 0.0 else -1
	var socket := centre - axis * 0.06
	if bones.is_empty():
		# The unarmed stone uses a short, solid shoulder instead of a claw.
		g.stone_wind(g.target, socket, socket - axis * 0.06 + UP * 0.10, aim, axis, 0.148)
	else:
		var wrist := socket + side * float(g.stone_side) * 0.24 + UP * 0.31 - axis * 0.06
		g.stone_wind(g.target, socket, wrist, aim, axis, 0.116)


func _swing(at: Vector3) -> void:
	var f: Fighter = keeper.target if is_instance_valid(keeper.target) else null
	keeper.target = null
	keeper.pause = float(cfg.retry_s)
	var hit := keeper.stone_hit
	if not _can_swing(f) or hit.is_empty() or not keeper._clear(at, hit.at):
		note("miss")
		return
	var p: VoxelPart = hit.part
	var point: Vector3 = hit.at
	var axis: Vector3 = hit.way
	_swung[f.get_instance_id()] = true
	last_target = p
	if bones.is_empty():
		if punch(f, p, point, axis, 0.66):
			note("bumped", f)
		return
	if warded(f, axis, point, "earth"):
		return
	var h := blow(f, p, point, axis, budget * float(cfg.fist_k), "earth")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * 0.65)
	pay_off(f, axis, 0.54, Art.mark(false), "earth")
	cue("rock_knock", h.point)
	note("punched", f)
	if f.in_air() or (f is Creature and ((f as Creature).boss or (f as Creature).reactor().guarded())):
		return
	var ankle := leg(f)
	if not is_instance_valid(ankle) or ankle.missing or ankle.severed or not keeper._clear(at, ankle.global_position):
		return
	var anchor := ground(ankle.global_position)
	if not anchor.is_finite():
		return
	var k := strength()
	var span := float(cfg.grip_s) * k * clampf(float(home.room.dazes(f)), 0.0, 1.0)
	if span < 0.04:
		return
	var g := hold(f, anchor, span, {"limbs":[ankle], "colors":[Hands.IVORY, Hands.BONE, Heart.EMERALD],
		"width_m":0.052, "strands":bones.size(), "turns":1.45, "slow":maxf(0.06, 1.0 - k)})
	if g != null:
		claws.append(g)
		note("gripped", f)


func _reach() -> float:
	return float(cfg.fist_m) if not bones.is_empty() else float(cfg.bump_m)


func _walk(dt: float) -> void:
	var g := keeper
	var floor_at := g._floor(g.global_position)
	if not floor_at.is_finite():
		g.retire()
		return
	g._height(clampf((age - began) / float(cfg.rise_s), 0.06, 1.0))
	if g.standing < 1.0:
		return
	g.stone_retract(dt)
	g.pause = maxf(0.0, g.pause - dt)
	if g.pause > 0.0:
		return
	var from := g.frame.global_position
	if g.wind > 0.0:
		if g.stone_step(dt):
			_swing(from)
		return
	var best := INF
	var head := Vector3.ZERO
	for f: Fighter in others():
		if not _can_swing(f):
			continue
		var p := skin_at(f, from)
		var gap := g.gap(p)
		if gap < best and g._clear(from, p):
			best = gap
			head = (p - from).slide(UP).normalized()
			g.target = f
	if not is_finite(best):
		return
	if g.walks and not head.is_zero_approx():
		g.way = head
	if best <= _reach():
		last_target = null
		_wind_guard(g, from)
		note("windup")
		cue("rock_roll", from)
	elif g.walks:
		var speed := float(cfg.bare_mps if bones.is_empty() else cfg.armed_mps)
		var next := g._floor(g.global_position + head * speed * dt)
		if next.is_finite():
			var old := g.global_position
			g.move_and_collide(next - old)
			g.stride += old.distance_to(g.global_position) * 6.2


func _against(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not is_instance_valid(keeper) or p.ward_hit or hit.get("collider") != keeper or not hit.get("first", false):
		return
	if p.school == "life":
		_disarm()
		return
	keeper.hp -= maxf(float(hit.get("J", 0.0)), p.mass_kg * float(hit.get("speed", 0.0)))
	cue("rock_knock", hit.at)
	note("chipped", hit.at)
	if keeper.hp <= 0.0:
		keeper.retire()


func _release() -> void:
	for g: Grip in claws:
		if is_instance_valid(g):
			g.release("life")
	claws.clear()


func _disarm() -> void:
	_arm_lost = true
	if not bones.is_empty():
		bones.clear()
		_release()
		if is_instance_valid(keeper):
			keeper.stone_cancel()
			keeper.pause = float(cfg.retry_s)
			splash(keeper.frame.global_position, UP, 19, 2.33, 0.082, [Hands.BONE, Hands.IVORY])
			cue("bone_crack", keeper.global_position)
	note("disarmed")


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school != "life":
		return
	if (is_instance_valid(keeper) and keeper.gap(at) <= r) or (not waited.is_empty() and at.distance_to(waited.at) <= r):
		_disarm()
	for g: Grip in claws:
		if is_instance_valid(g) and g.anchor.distance_to(at) <= r + 0.29:
			g.release("life")


func collapse(block: Guard) -> void:
	if block == keeper:
		_release()
		if not retired:
			splash(block.frame.global_position, UP, 17, 2.42, 0.099, Art.STRATA)
			cue("stone_burst", block.global_position)
			note("crumbled")
		keeper = null


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if not waited.is_empty() and age >= float(waited.due):
		_rise()
	for g: Grip in claws.duplicate():
		if not is_instance_valid(g) or g.done:
			claws.erase(g)
		elif _allied_summon(g.f):
			g.release("released")
			claws.erase(g)
		elif is_instance_valid(g.f) and g.f is Creature and not (g.f as Creature).reactor().guarded():
			var rx := (g.f as Creature).reactor()
			rx.reel_t = maxf(rx.reel_t, dt * 2.0)
	if is_instance_valid(keeper):
		if age >= ended:
			keeper.retire()
		else:
			_walk(dt)


func hazard(at: Vector3) -> Vector3:
	if is_instance_valid(keeper) and keeper.gap(at) <= _reach():
		return keeper.global_position
	if not waited.is_empty() and near_flat(waited.at, at, float(cfg.heave_m)):
		return waited.at
	return super(at)


func busy() -> bool:
	return super() or not waited.is_empty() or is_instance_valid(keeper) or not claws.is_empty()


func retire() -> void:
	super()
	_release()
	held = -1.0
	coat = 0.0
	waited.clear()
	if is_instance_valid(keeper):
		keeper.retire()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func _exit_tree() -> void:
	if is_instance_valid(keeper) and not keeper.is_queued_for_deletion():
		keeper.queue_free()
	super()


func paint(out: Array) -> void:
	if line.is_empty():
		Art.common(self, out)
	Heart.paint(self, out)


func glows() -> Array:
	if is_instance_valid(keeper):
		return [{"at": keeper.frame.global_position + keeper.way * 0.51, "c": Heart.EMERALD, "e": 1.04, "r": 1.82}]
	return super()

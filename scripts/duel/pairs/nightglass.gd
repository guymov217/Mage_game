extends "res://scripts/duel/pairs/pair_forms.gd"
## Shadow then Ice: Black Ice. A wisp dulls one joint. The second half is
## hidden underfoot: a runner's feet shoot forward, a walker can cross.
## No fog, no frozen case and no change to ordinary acceleration.
const Art := preload("res://scripts/duel/pairs/nightglass_art.gd")
const Glaze := preload("res://scripts/duel/pairs/nightglass_floor.gd")
var glass: Glaze
var cuffs: Array = []
var jet := {}
var needle := {}
var look := {"bright": false}
var _next := 0.0
var _last_heel := Vector3.INF
var _flares: Array = []


func start() -> void:
	lasting = true
	glass = Glaze.new(self, float(cfg.spread_mps))
	glass.cap = int(cfg.cell_cap)
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.DARK, "sparks": [], "light": Color.BLACK, "n": 11}


func busy() -> bool:
	return not glass.cells.is_empty() or glass.running() or not needle.is_empty() or not cuffs.is_empty() or not _flares.is_empty()


func bolt() -> void:
	var p := throw_body("shadow", budget, _meet, Art.wisp.bind(look), ev.tip, ev.aim_dir, by_size("speed_mps"))
	if p != null:
		p.can_sever = false
		p.hits = p.bounces + 1  # the one contact goes through blow()
	cue("snow_wind", ev.tip)


func _meet(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var at: Vector3 = hit.at
	var f: Fighter = hit.get("fighter")
	var seed: Vector3 = at + (hit.get("normal", -hit.dir) as Vector3) * 0.09
	if f != null:
		if not _sting(f, hit.part, at, hit.dir):
			return
		seed = f.torso.global_position if not f is Creature else at
	# In the two-seat lesson the Bolt coats a grounded opponent.
	# A miss, a jump or a Ward leaves no sheet on the paving.
	var lab: Node = home.lab()
	if lab == null or f is Creature or (f != null and f.on_ground and not duel.wizard(f.slot).airborne()):
		var foot := ground(seed)
		if foot.is_finite() and sees(seed, foot + UP * 0.035):
			_lay(foot, by_size("patch_m"))
			if lab != null and not f is Creature:
				glass.warn_until = age + preload("res://scripts/duel/school_murk.gd").TELL_S
	splash(at, -hit.dir + UP, 13, 2.6, 0.072, Art.DARK)


func burst() -> void:
	var at := feet_point()
	_lay(at, float(cfg.burst_m))
	_sweep(at, float(cfg.burst_m))


## The halo has a dry island in the middle. The blow itself passes over
## the ground on its way to the rim.
func nova() -> void:
	var at := feet_point()
	var rim := maxf(1.3, spec.radius_m - float(cfg.ring_m) * 0.6)
	for spot: Vector3 in ring(int(cfg.ring_n), rim):
		if sees(at + UP * 0.15, spot + UP * 0.15):
			glass.lay(spot, float(cfg.ring_m))
	_announce(at)
	_sweep(at, spec.radius_m)


func wall() -> void:
	var mid := spot_ahead()
	if mid.is_finite():
		for foot: Vector3 in row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k)):
			if sees(mid + UP * 0.12, foot + UP * 0.12):
				glass.lay(foot, float(cfg.wall_m))
		_announce(mid)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		_lay(at, minf(spec.radius_m, by_size("patch_m")))


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		needle = {"at": at, "body": null, "up": false, "h": 0.0}
		cue("ice_grow", at)


func imbue() -> void:
	set_coat(_shed)
	cue("ice_grow", feet_point())


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if coat <= 0.0 or retired or not is_instance_valid(p):
		return
	coat = 0.0
	note("shed", p)
	splash(p.global_position, -h.velocity.normalized(), 11, 3.0, 0.077, Art.DARK)
	var at := feet_point()
	_lay(at, by_size("patch_m"))
	_sweep(at, by_size("patch_m"))


func _announce(foot: Vector3) -> void:
	if not told.has("glaze"):
		cue("ice_grow", foot)
		note("glaze", foot)
	_flares.append({"at": foot, "born": age})


func _lay(foot: Vector3, r: float) -> void:
	if foot.is_finite():
		glass.lay(foot, r)
		if glass.has(foot):
			_announce(foot)


func _sting(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3) -> bool:
	if not is_instance_valid(p) or p.severed or p.missing or not home.can_hit(f) or f == source:
		return false
	if DuelDodge.passing(f) or struck.has(f.get_instance_id()):
		return false
	var dir := way.normalized() if not way.is_zero_approx() else flat_aim()
	if warded(f, dir, at, "shadow"):
		return false
	if f.torso.linear_velocity.slide(UP).length() <= float(cfg.slip_mps):
		glass.safe_until[f.get_instance_id()] = age + float(cfg.settle_s)
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k), "shadow")
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.groove_m) * clampf(sqrt(spec.power), 0.65, 1.0))
	var flat := dir.slide(UP)
	# Payoff goes through the same impulse multiplier as a solid hit.
	var speed := float(cfg.recoil_mps) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat.normalized() if not flat.is_zero_approx() else flat_aim(), speed,
		{"kind": "plaster", "colors": Art.DARK, "size": 0.042, "fill": 0.11, "climb_s": 0.08, "burn_s": 0.17, "linger_s": 0.43, "top": 0.62}, "shadow")
	var strength := clampf(float(share.get("ice", 0.0)), 0.0, 1.0)
	# Surface rime belongs to the same impact as the angular drag.
	# It must not schedule a second strike or a hard freeze.
	if is_instance_valid(court.matter):
		court.matter.add_part(p, "cold", strength)
	if not f is Creature:
		ClothLayer.frost(f, p, h.point, strength)
	cuffs.append({"p": p, "f": f, "local": p.to_local(h.point), "end": age + float(cfg.rime_s), "k": strength})
	note("rimmed", p)
	cue("impact_ice_body", h.point)
	return true


## A little angular drag at the joint. Do not change the limb's function,
## set frozen_until, arm a shatter, or leave altered damping on the body.
func _drag(dt: float) -> void:
	for s: Dictionary in cuffs.duplicate():
		var p: VoxelPart = s.p
		if age >= float(s.end) or not is_instance_valid(p) or p.severed or p.missing or not home.can_hit(s.f):
			cuffs.erase(s)
			continue
		if p.freeze or s.f.state != "stand":
			continue
		var parent := p.parent_part as VoxelPart
		var spin := parent.angular_velocity if is_instance_valid(parent) else Vector3.ZERO
		var amount := float(cfg.drag_per_s) * float(s.k) * dt * float(home.room.yields(s.f))
		p.angular_velocity = p.angular_velocity.lerp(spin, clampf(amount, 0.0, 1.0))


func _sweep(at: Vector3, reach: float) -> void:
	var from := at + UP * 0.52
	for q: Array in near(from, reach):
		var f: Fighter = q[0]
		var p: VoxelPart = q[2] if f is Creature else leg(f)
		if not is_instance_valid(p):
			continue
		var to := skin_at(f, from) if f is Creature else p.global_position
		if sees(from, to):
			_sting(f, p, to, (to - at).slide(UP) + UP * 0.2)


func _raise_step() -> void:
	var at: Vector3 = needle.at
	needle.h = float(cfg.tall_m) * minf(1.0, age / float(cfg.rise_s))
	if age >= spec.duration_s:
		_break()
		return
	if age < float(cfg.rise_s):
		return
	if not needle.up:
		needle.up = true
		_lay(at, float(cfg.skirt_m))
		_sweep(at, float(cfg.skirt_m))
	if needle.body != null:
		return
	for f: Fighter in others() + [source]:
		if is_instance_valid(f) and flat_gap(f, at) <= float(cfg.width_m) * 0.72 + 0.48:
			return
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	var box := BoxShape3D.new()
	box.size = Vector3(float(cfg.width_m), float(cfg.tall_m), float(cfg.width_m))
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	body.global_position = at + UP * float(cfg.tall_m) * 0.5
	needle.body = body


func _break() -> void:
	if is_instance_valid(needle.get("body")):
		needle.body.collision_layer = 0
		needle.body.queue_free()
	needle.clear()


func _on_glass() -> void:
	if glass.cells.is_empty() or not trap.is_empty():
		return
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or blocked.has(f.get_instance_id()) or (f == source and coat > 0.0):
			continue
		var soles := glass.under(f)
		if soles.is_empty():
			continue
		var under := glass.place(soles.front())
		if f != source and spec.form in ["wall", "imbue"] and not struck.has(f.get_instance_id()):
			var p := leg(f) if not f is Creature else brushes(f, under, 0.85)
			if is_instance_valid(p) and sees(under + UP * 0.05, p.global_position):
				_sting(f, p, skin_at(f, under) if f is Creature else p.global_position, flat_aim() + UP * 0.15)
		if not blocked.has(f.get_instance_id()):
			glass.step_on(f, under)


func work(dt: float) -> void:
	if retired:
		return
	_drag(dt)
	_flares = _flares.filter(func(q): return age - float(q.born) < 0.32)
	jet = stream(dt)
	if not jet.is_empty() and age >= _next:
		_next = age + float(cfg.beat_s)
		var f: Fighter = jet.hit.get("fighter")
		if f != null and not struck.has(f.get_instance_id()):
			_sting(f, jet.hit.part, jet.to, jet.dir)
		if f == null or struck.has(f.get_instance_id()):
			var point: Vector3 = jet.to - jet.dir * 0.09
			var foot := ground(point)
			if foot.is_finite() and sees(point, foot + UP * 0.035):
				_lay(foot, float(cfg.beam_patch_m))
	if not needle.is_empty():
		_raise_step()
	if coat > 0.0 and not source.in_air():
		var heel := feet_point()
		if _last_heel.distance_to(heel) > float(cfg.stride_m):
			_lay(heel, float(cfg.track_m))
			_last_heel = heel
	var spring := sprung()
	if spring != null:
		var at: Vector3 = trap.at
		trap.clear()
		_sweep(at, spec.radius_m)
	glass.advance(dt)
	_on_glass()


func retire() -> void:
	super()
	_break()
	coat = 0.0
	held = -1.0
	jet.clear()
	trap.clear()
	glass.cells.clear()
	glass.pours.clear()
	cuffs.clear()
	_flares.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func flame(at: Vector3, r: float) -> void:
	var touched := glass.melt(at, r)
	if not needle.is_empty():
		var p: Vector3 = needle.at
		if Geometry3D.get_closest_point_to_segment(at, p, p + UP * maxf(0.01, float(needle.h))).distance_to(at) <= r:
			_break()
			touched = true
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap.clear()
		touched = true
	for s: Dictionary in cuffs.duplicate():
		if is_instance_valid(s.p) and at.distance_to(s.p.global_position) <= r:
			cuffs.erase(s)
			touched = true
	if touched:
		note("melted", at)
		cue("steam_hiss", at)


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if school != "light":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not look.bright and p.pos.distance_to(at) <= r and sees(at, p.pos):
			var sign_ := -1.0 if from.is_finite() and p.vel.cross(at - from).y < 0.0 else 1.0
			p.vel = p.vel.rotated(UP, sign_ * float(cfg.bend_rad)) * float(cfg.bend_k)
			look.bright = true
			note("turned", p.pos)
			cue("snow_glint", p.pos)
	for k: Vector2i in glass.around(at, r):
		if sees(at + UP * 0.07, glass.place(k) + UP * 0.07):
			glass.flashed_until = age + float(cfg.lit_s)
			note("glint", at)
			cue("snow_glint", at)
			break


func hazard(at: Vector3) -> Vector3:
	# A concealed patch is no more legible to the bot than to its rival.
	if glass.flashed_until > age:
		return glass.near(at, 0.72)
	return Vector3.INF


func paint(out: Array) -> void:
	if not thrown.is_empty():
		var camera := get_viewport().get_camera_3d()
		if is_instance_valid(camera):
			var p: SolidPieces.Piece = thrown.front()
			look.haze = p.pos.distance_to(camera.global_position) < float(cfg.haze_m)
	Art.paint(self, out)

extends RefCounted
## A frost bond needs an intact, mapped cloth cell and a real fixed
## surface. Losing either releases the body at its current height.
const UP := Vector3.UP
var cast: Node3D
var f: Fighter
var start := Vector3.ZERO
var at := Vector3.INF
var normal := UP
var root := Vector3.ZERO
var drift := Vector3.ZERO
var sheet: ClothSurface
var cell := -1
var wall: CollisionObject3D
var input: CasterInput
var until := 0.0
var limit := 0.0
var next := 0.0
var beam_due := INF
var done := false
var parts: Array = []


func lift(c: Node3D, who: Fighter, dir: Vector3) -> bool:
	cast = c
	f = who
	var span := Tuning.f("levitation.hang_s") * Tuning.f("combo.payload_share") * float(c.home.room.dazes(f))
	var extra := float(c.cfg.weld_s) * float(c.home.room.dazes(f))
	if span <= 0.0 or float(c.home.room.yields(f)) <= 0.0 or Knockback.guarded(f) or not RuneTrap.claim_control(f, span + extra):
		return false
	start = f.torso.global_position
	until = c.age + span
	limit = until + extra
	# Select the stitch after HitQueue has opened the initial wound.
	next = c.age + float(c.cfg.check_s)
	drift = dir.slide(UP).normalized()
	if c.spec.form == "beam":
		beam_due = c.age + float(c.cfg.beam_s) * 1.6
	if not f is Creature and ClothLayer.on():
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing:
				var s := ClothLayer.surface(p)
				if s != null:
					parts.append(s)
		var hat := ClothLayer.hat_surface(f)
		if hat != null:
			parts.append(hat)
		var hand: Caster = c.home.room.hand(f.slot)
		if is_instance_valid(hand) and is_instance_valid(hand.input):
			input = hand.input
	c.note("rising", f)
	return true


func _valid(s: ClothSurface) -> bool:
	return s.live() and is_instance_valid(s.p) and not s.p.missing and not s.p.severed and (s.hat == null or not s.hat.flown)


func _scan() -> void:
	if parts.is_empty():
		return
	var space := cast.get_world_3d().direct_space_state
	var best := float(cast.cfg.reach_m)
	var dirs := [UP, drift, Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]
	for s: ClothSurface in parts:
		if not _valid(s):
			continue
		if s.hat != null and not is_instance_valid(s.mi):
			continue
		var frame: Transform3D = s.p.global_transform if s.hat == null else s.mi.global_transform
		var origin := s.p.global_position
		var reach := (s.p.half_ext.length() if s.hat == null else 1.07) + best + 0.18
		for d: Vector3 in dirs:
			if d.is_zero_approx():
				continue
			var q := PhysicsRayQueryParameters3D.create(origin, origin + d * reach, VoxelPart.LAYER_WORLD)
			var hit := space.intersect_ray(q)
			if hit.is_empty() or not hit.collider is StaticBody3D or hit.collider is AnimatableBody3D or hit.normal.y > 0.42:
				continue
			var local: Vector3 = frame.affine_inverse() * hit.position
			for i: int in s.lay.near(local, best + 0.03):
				if s.opened(i) or not s.is_cloth(i) or not s.over_live(i):
					continue
				var dist := (frame * s.lay.pos[i]).distance_to(hit.position)
				if dist > best:
					continue
				best = dist
				at = hit.position
				wall = hit.collider
				normal = hit.normal
				sheet = s
				cell = i
	if cell < 0:
		return
	root = f.torso.global_position
	until = minf(limit, cast.age + float(cast.cfg.weld_s))
	ClothLayer.frost(f, sheet.p, at, 1.0)
	if is_instance_valid(input):
		input.jump_pressed.connect(tear)
	cast.note("welded", at)
	cast.cue("ice_grow", at)


func tear() -> void:
	if done or cell < 0 or not _valid(sheet) or not is_instance_valid(ClothLayer.current):
		return
	# Use the ordinary cloth operation, not a hit or a body-voxel edit.
	var c := sheet.lay.pos[cell]
	var r := float(cast.cfg.tear_m)
	var change := ClothLayer.current._op(f, sheet, "hole", {"c": c, "r": r, "ld": UP, "d": r})
	if int(change.get("_opened", 0)) > 0 or sheet.opened(cell):
		cast.note("torn", cell)
		release()


func release() -> void:
	if done:
		return
	done = true
	if is_instance_valid(input) and input.jump_pressed.is_connected(tear):
		input.jump_pressed.disconnect(tear)
	if is_instance_valid(f) and is_instance_valid(f.torso) and not cast.retired and cast.is_inside_tree():
		cast.note("released", f.torso.global_position)
		if cell >= 0:
			cast.cue("ice_crack", at)
		cast.fallen(self)


func step(dt: float) -> void:
	if done:
		return
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or (f != cast.source and not cast.home.can_hit(f)):
		release()
		return
	var pos := f.torso.global_position
	if cast.age >= until or cast.age >= beam_due or (not f is Creature and f.state != "stand"):
		release()
		return
	if cell < 0 and cast.age >= next:
		next = cast.age + float(cast.cfg.check_s)
		_scan()
	var rise := float(cast.cfg.lift_mps) * float(cast.home.room.yields(f))
	var target := drift * 0.83 + UP * rise
	if cell >= 0:
		if not is_instance_valid(wall) or wall.collision_layer == 0 or not _valid(sheet) or sheet.opened(cell) or not sheet.over_live(cell):
			release()
			return
		target = ((root - pos) * 7.8).limit_length(2.62)
		f.slow(3.0 * dt, 0.05)
	elif pos.y - start.y >= Tuning.f("levitation.max_drift_m"):
		target.y = 0.0
	if not f is Creature:
		f.jump_t = maxf(f.jump_t, dt * 3.0)
	else:
		(f as Creature).reactor().reel_t = maxf((f as Creature).reactor().reel_t, 2.0 * dt)
	var rate := minf(1.0, dt * Tuning.f("rune.drive_hz"))
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.freeze:
			continue
		var adjust := (target - p.linear_velocity) * rate
		if cell < 0:
			adjust.x *= 0.27
			adjust.z *= 0.27
		p.apply_central_impulse((adjust + UP * f.gravity * p.gravity_scale * dt) * p.mass)

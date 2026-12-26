extends Node3D
## A shackle has two different targets. One blunt hit on the exposed knot
## frees both legs. Only a sufficiently hard hit on a frozen shin can snap it.
const UP := Vector3.UP
const Seam := preload("res://scripts/duel/pairs/frost_seam.gd")
const MARK := &"hoarfrost_shin"
var cast: Node3D
var f: Fighter
var legs: Array
var primary: VoxelPart
var origin: Vector3
var peg: StaticBody3D
var bind_at: Vector3
var until := 0.0
var prior := 0.0
var age := 0.0
var span := 0.0
var taps := 0
var done := false
var why := ""


func _live(p: Variant) -> bool:
	return is_instance_valid(p) and not p.severed and not p.missing


func tie(pair: Node3D, target: Fighter, limb: VoxelPart, foot: Vector3, secs: float) -> void:
	cast = pair
	f = target
	primary = limb
	origin = f.torso.global_position
	span = secs
	add_to_group("pair_grips")
	var side: Vector3 = cast.flat_aim().cross(UP)
	var reach := float(cast.cfg.knot_m)
	bind_at = foot
	for dir: Vector3 in [side, -side, -cast.flat_aim()]:
		var base: Vector3 = cast.ground(foot + dir * reach, 0.35)
		if not base.is_finite() or not cast.sees(foot + UP * 0.2, base + UP * 0.2):
			continue
		var shape := SphereShape3D.new()
		shape.radius = float(cast.cfg.knot_radius_m)
		var p := base + UP * (shape.radius + 0.032)
		var q := PhysicsShapeQueryParameters3D.new()
		q.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
		q.transform = Transform3D(Basis.IDENTITY, p)
		q.shape = shape
		if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			continue
		bind_at = p
		peg = StaticBody3D.new()
		peg.collision_layer = VoxelPart.LAYER_WORLD
		peg.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = shape
		peg.add_child(cs)
		peg.position = to_local(p)
		add_child(peg)
		break
	if peg == null:
		release("no_anchor")
		return
	if not RuneTrap.claim_control(f, secs):
		release("immune")
		return
	if f is Creature:
		legs = [primary]
		return
	legs = RuneTrap.shins_of(f)
	# The ice supports the legs together. Weaken only the leading joint
	# in the motor. Freezing both motors drops a healthy wizard instantly.
	prior = primary.frozen_until
	until = maxf(prior, VoxelPart.clock() + secs + 0.04)
	primary.frozen_until = until
	for p: VoxelPart in legs:
		if _live(p):
			p.set_meta(MARK, cast.cast_id)
			ClothLayer.frost(f, p, p.global_position, 0.87)
	f.slow(0.04, 0.0)


func step(dt: float) -> void:
	if done:
		return
	age += dt
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not cast.home.can_hit(f) or not _live(primary):
		release("lost")
	elif age >= span:
		release("time")
	elif origin.distance_to(f.torso.global_position) > float(cast.cfg.tear_m):
		release("torn")
	elif f is Creature:
		# Only suppress the drive while this grip lives. Never take
		# control of a monster's pose or overwrite a longer stagger.
		f.stagger = maxf(f.stagger, dt * 2.0)
	elif primary.frozen_until <= VoxelPart.clock():
		release("melted")
	elif f.state != "stand" or DuelDodge.passing(f):
		release("torn")
	else:
		f.slow(dt * 3.0, 0.0)


func knocks() -> void:
	if done:
		return
	taps += 1
	if taps >= Tuning.i("combo.hoarfrost.break_hits"):
		release("freed")


func on_hit(h: HitEvent, p: VoxelPart, res: Dictionary) -> void:
	if done or res.is_empty() or f is Creature or not _live(p) or p not in legs or p.get_meta(MARK, -1) != cast.cast_id:
		return
	if h.school == "fire" or h.heat > 0.0:
		release("melted")
		return
	if age < float(cast.cfg.show_s) or not _live(primary) or primary.frozen_until <= VoxelPart.clock():
		return
	if not cast.home.can_hit(f) or f.untouchable or not f.alive or h.caster_id == f.slot or h.has_meta(&"hoar_root"):
		return
	if not Seam.breaks(h, false, false, Tuning.value("lab.frostbite")):
		return
	# Spend the follow-up spell's one sever, not another charge of ours.
	h.set_meta(&"severed_part", String(p.part_name))
	if h.has_meta(&"cast"):
		SpellHits.spell_state(h)["severed_part"] = String(p.part_name)
	var pieces: Dictionary = res if res.has("severed") else {"severed": [], "removed": []}
	release("snapped")
	f.detach_limb(p, pieces, true)
	SpellHits.send_off(p, {"dir": h.velocity.normalized(), "axis": SpellHits.edge_line(h, -h.normal)})


func release(reason: String) -> void:
	if done:
		return
	done = true
	why = reason
	if is_in_group("pair_grips"):
		remove_from_group("pair_grips")
	if is_instance_valid(peg):
		peg.collision_layer = 0
		peg.queue_free()
	if is_instance_valid(f) and not f is Creature and not legs.is_empty():
		for p: VoxelPart in legs:
			if _live(p) and p.get_meta(MARK, -1) == cast.cast_id:
				p.remove_meta(MARK)
				if reason == "melted" and is_instance_valid(Matter.current):
					Matter.current.wet_part(p, 0.65)
		if _live(primary) and is_equal_approx(primary.frozen_until, until):
			primary.frozen_until = prior if prior > VoxelPart.clock() else 0.0
		if f.slow_factor == 0.0 and f.slow_timer < 0.08:
			f.slow_timer = 0.0
		if reason == "time" and f.alive:
			f.slow(Tuning.f("combo.hoarfrost.slow_s"), float(cast.cfg.slow_k))


func _exit_tree() -> void:
	if not done:
		release("gone")

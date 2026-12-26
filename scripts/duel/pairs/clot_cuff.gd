extends Node3D
## A second, angular-only constraint at the angle of impact. The body's
## own pin and motor keep their limits. Detaching this child removes the
## whole constraint even on an interrupted cast or a round change.
const MARK := &"clot_cuff"
const Lodged := preload("res://scripts/duel/pairs/lodged.gd")
var cast: Node3D
var f: Fighter
var limb: VoxelPart
var brace: Generic6DOFJoint3D
var lodging: Lodged
var anchor := Vector3.ZERO
var age := 0.0
var span := 0.0
var knocks := 0
var brittle := false
var done := false


static func live(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.severed and not p.missing


static func nearest(body: Fighter, at: Vector3, low: bool) -> VoxelPart:
	var chosen: VoxelPart
	var best := INF
	for p: VoxelPart in body.parts:
		if not live(p) or not live(p.parent_part) or not is_instance_valid(p.joint) or p.hanging or p.freeze:
			continue
		if low and not p.part_name.begins_with("shin"):
			continue
		# Do not arrest the head or trunk. They carry the player's view.
		if p == body.head or p == body.torso:
			continue
		var d := p.to_global(p.ca).distance_squared_to(at)
		if d < best:
			chosen = p
			best = d
	return chosen


func set_on(pair: Node3D, body: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, seconds: float) -> void:
	cast = pair
	f = body
	limb = p
	span = seconds
	add_to_group("pair_grips")
	if f is Creature:
		# Impacts in a story room are delivered on its next step. Seat
		# the brace on surviving skin after that bite.
		anchor = p.to_local(at)
		set_meta(&"normal", -dir)
		return
	anchor = p.ca
	brace = Generic6DOFJoint3D.new()
	brace.exclude_nodes_from_collision = false
	for axis: String in ["x", "y", "z"]:
		brace.call("set_flag_" + axis, Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, false)
		brace.call("set_flag_" + axis, Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
		brace.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -float(pair.cfg.slack_rad))
		brace.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, float(pair.cfg.slack_rad))
	add_child(brace)
	brace.global_transform = Transform3D(p.global_basis.orthonormalized(), point())
	brace.node_a = p.parent_part.get_path()
	brace.node_b = p.get_path()
	p.set_meta(MARK, self)


func point() -> Vector3:
	return lodging.at() if lodging != null and lodging.holds() else limb.to_global(anchor)


func step(dt: float) -> void:
	if done:
		return
	age += dt
	if not is_instance_valid(f) or not cast.home.can_hit(f) or not live(limb):
		release("gone")
	elif age >= span:
		release("crumbled" if brittle else "expired")
	elif f is Creature:
		if lodging == null and age > dt * 2.0:
			lodging = Lodged.new(f, limb, point(), get_meta(&"normal"))
		if lodging != null and not lodging.holds():
			release("gone")
			return
		# Suppress only this step's drive. The room still controls
		# damage, boss resistance and any longer knockdown.
		var rx := (f as Creature).reactor()
		rx.reel_t = maxf(rx.reel_t, dt * 2.0)
	elif not live(limb.parent_part) or limb.hanging:
		release("gone")
	elif f.state != "stand" and is_instance_valid(brace):
		# The joint must not fight a fall or delay getting up. The visible
		# stone shell still intercepts a direct blow until its original expiry.
		brace.queue_free()
		brace = null
		remove_from_group("pair_grips")


## Only a direct knock on the plated part spends the cuff. Neither the
## element of a flame nor an area blast is a tool to break the shell.
func absorb(h: HitEvent, p: VoxelPart, impulse: float) -> bool:
	if done or p != limb or not live(limb) or not is_instance_valid(f) or not f.alive:
		return false
	if h.kind != "blunt" or h.radius_m > 0.0 or h.school in ["fire", "water", "air", "ice"] or h.heat != 0.0:
		return false
	if (h.momentum() if impulse < 0.0 else impulse) <= 0.0:
		return false
	if cast.spec.form != "beam" and h.point.distance_to(point()) > float(cast.cfg.cuff_m):
		return false
	knocks += 1
	if brittle or knocks >= Tuning.i("combo.clot.break_hits"):
		release("knocked")
	return true


func dry() -> void:
	if not done and not brittle and live(limb):
		brittle = true
		span = minf(span, age + float(cast.cfg.brittle_s))
		cast.note("brittle", limb)
		cast.cue("rock_knock", point())


func release(why: String) -> void:
	if done:
		return
	done = true
	if is_in_group("pair_grips"):
		remove_from_group("pair_grips")
	if is_instance_valid(limb) and limb.has_meta(MARK) and limb.get_meta(MARK) == self:
		limb.remove_meta(MARK)
	if is_instance_valid(brace) and not brace.is_queued_for_deletion():
		brace.queue_free()
	if why != "gone" and is_instance_valid(cast) and live(limb):
		cast.shed_cuff(why, point())


func _exit_tree() -> void:
	release("gone")

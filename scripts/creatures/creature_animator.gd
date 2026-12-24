class_name CreatureAnimator
extends RefCounted
## The shared animation player every creature can use (docs/bestiary/FRAMEWORK.md "animation"). It drives the creature's own voxel
## bodies through its rig's hinge motors (CreatureRig.drive asks joint_goal for every joint), so every pose is physical: a pose a
## wall blocks stays blocked, a hit knocks the limb off its pose and the motor brings it back. Layers, summed per joint, per step:
##   1. base       the rig's own procedural motion (CreatureRig._target: its idle sines, the tell lean), damped by
##                 CreatureReact.idle_k after a hit (REACTIONS.md 2.5) and stilled when frozen or gripped
##   2. pose       keyed poses from its file (anim.poses: {"section.channel": rad}), played as tracks (play / play_state: keys
##                 [[t, pose]] at the state's dur_s), blended in over anim.blend_s with smooth easing; a move's phases play its
##                 poses (CreatureMoves: <move>_tell, <move>_strike, <move>_recover when the file names them)
##   3. secondary  layered procedural motion added by a creature file (add_layer(callable(key, axis, t) -> rad))
##   4. additive   the hit reaction: the struck section bends away from the hit by its flinch (CreatureReact.flinch_now), the
##                 status bias (burning paper curls, soaked paper sags: CreatureReact.rig_bias), the tell's falter
##   5. feet IK    sections named as feet (set_feet) follow the floor: a ray down from each foot body, the hinge bent by
##                 anim.foot_gain x the gap (within anim.foot_reach_m), so a foot on a step or a crater stays planted
## post_visual (every creature, with or without an animator) draws the flinch's shove and squash on the whole drawing on top of
## the bodies (style by matter: rigid shoves and shudders with no squash, soft squashes, liquid dents and ripples), and the
## animator's own squash and stretch (a hop's take-off stretch, a landing's squash from the torso's vertical speed).
## Death is physical (Creature.collapse): its joints let go and it falls the way the last push sent it (that push's speed and a
## spin of anim.death_spin_k about the axis square to it), never a canned slump.

var c: Creature
var poses: Dictionary = {}
var states: Dictionary = {}
var t := 0.0
var _from: Dictionary = {}        # the pose blended from (channel -> rad)
var _to: Dictionary = {}          # the pose blended to
var _blend_t0 := 0.0
var _blend_s := 0.12
var _track: Dictionary = {}       # {keys: [[t, pose]], t0, dur, loop}
var layers: Array = []            # Callables (key, axis, t) -> rad
var feet: Array = []              # sections that follow the floor
var playing := ""
var _vy := 0.0
var squash := 0.0                 # the animator's own squash (+) / stretch (-), decays
var played: Array = []            # names played (tests)


func _init(owner: Creature, def: Dictionary = {}) -> void:
	c = owner
	poses = def.get("poses", {})
	states = def.get("states", {})
	_blend_s = CreatureReactData.f("anim.blend_s")


## Blend to the pose `name` over `blend` s (< 0: anim.blend_s). Unknown names hold the current pose.
func pose(name: String, blend := -1.0) -> void:
	if not poses.has(name):
		return
	_from = current()
	_to = poses[name]
	_blend_t0 = t
	_blend_s = blend if blend >= 0.0 else CreatureReactData.f("anim.blend_s")
	playing = name
	played.append(name)
	if played.size() > 32:
		played.pop_front()


## Play a track of keys [[t, pose], ...] over `dur` s (loop: from the start again).
func play(keys: Array, dur: float, loop := false) -> void:
	_track = {"keys": keys, "t0": t, "dur": maxf(dur, 0.001), "loop": loop, "next": 0}


## Play the file's state `name` (anim.states: dur_s and keys [[t, pose]]); a state with no keyed poses only records its name.
func play_state(name: String) -> void:
	var s: Dictionary = states.get(name, {})
	var keys := []
	for k in s.get("keys", []):
		if k is Array and (k as Array).size() >= 2 and poses.has(String(k[1])):
			keys.append([float(k[0]), String(k[1])])
	var dur: Variant = s.get("dur_s", 1.0)
	var d := float(dur) if (dur is float or dur is int) else (float((dur as Array)[0]) if dur is Array and not (dur as Array).is_empty() else 1.0)
	if keys.is_empty():
		pose(name)
		return
	play(keys, d, dur is String)


func add_layer(fn: Callable) -> void:
	layers.append(fn)


func set_feet(sections: Array) -> void:
	feet = sections.duplicate()


## The blended pose now (channel -> rad).
func current() -> Dictionary:
	var u := clampf((t - _blend_t0) / maxf(_blend_s, 0.001), 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	var out := {}
	for ch in _from:
		out[ch] = float(_from[ch]) * (1.0 - u)
	for ch in _to:
		out[ch] = float(out.get(ch, 0.0)) + float(_to[ch]) * u
	return out


## A channel's share on a hinge about `axis` ("x"/"pitch" on an x hinge...; any other channel name on the hinge's own axis).
static func channel_on(ch: String, axis: Vector3) -> float:
	match ch:
		"x", "pitch":
			return signf(axis.x) if absf(axis.x) > 0.5 else 0.0
		"y", "yaw":
			return signf(axis.y) if absf(axis.y) > 0.5 else 0.0
		"z", "roll":
			return signf(axis.z) if absf(axis.z) > 0.5 else 0.0
	return 1.0


## The goal (rad) for joint `key` about `axis`: CreatureRig.drive's base goal with every layer on it.
func joint_goal(key: String, axis: Vector3, base: float) -> float:
	var rx := c.rx
	var g := base
	if rx != null:
		g = 0.0 if rx.rig_still() else base * rx.idle_k()
	var cur := current()
	for ch: String in cur:
		var dot := ch.find(".")
		if dot > 0 and ch.substr(0, dot) == key:
			g += float(cur[ch]) * channel_on(ch.substr(dot + 1), axis)
	for fn: Callable in layers:
		if fn.is_valid():
			g += float(fn.call(key, axis, t))
	if rx != null:
		g += rx.rig_bias(key)
		g += _flinch_bend(key, axis)
	if key in feet:
		g += _foot(key, axis)
	return g


## The struck section bends away from the hit (its flinch, tier-scaled), about this hinge's axis.
func _flinch_bend(key: String, axis: Vector3) -> float:
	var rx := c.rx
	if rx.flinch.is_empty() or String(rx.flinch.get("section", "")) != key:
		return 0.0
	var fn := rx.flinch_now()
	var off: Vector3 = fn[0]
	var b: VoxelPart = c.bodies.get(key)
	if b == null or not is_instance_valid(b) or off.length() < 0.0001:
		return 0.0
	var arm := b.global_position - c.torso.global_position
	var world_axis := (c.torso.global_basis * axis).normalized()
	var turn := arm.cross(off).dot(world_axis) / maxf(0.05, arm.length_squared())
	return clampf(turn, -0.6, 0.6)


## Feet IK: the gap between the foot body's sole and the floor under it, turned into a bend of its hinge.
func _foot(key: String, axis: Vector3) -> float:
	var b: VoxelPart = c.bodies.get(key)
	if b == null or not is_instance_valid(b) or not b.is_inside_tree():
		return 0.0
	var reach := CreatureReactData.f("anim.foot_reach_m")
	var from := b.global_position
	var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * reach, from + Vector3.DOWN * reach * 2.0, VoxelPart.LAYER_WORLD)
	var hit := b.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	var sole := from.y - (b as VoxelPart).half_ext.y
	var gap := clampf((hit.position as Vector3).y - sole, -reach, reach)
	return gap * CreatureReactData.f("anim.foot_gain") * (1.0 if absf(axis.x) > 0.5 else 0.0)


## A step of the animator (CreatureVisual.animate calls post_visual, which calls this): tracks advance, squash from the hop.
func step(dt: float) -> void:
	t += dt
	if not _track.is_empty():
		var local := t - float(_track.t0)
		if bool(_track.loop):
			local = fmod(local, float(_track.dur))
		var keys: Array = _track.keys
		var n := int(_track.next)
		while n < keys.size() and local >= float(keys[n][0]):
			pose(String(keys[n][1]), minf(_blend_s, maxf(0.02, (float(keys[mini(n + 1, keys.size() - 1)][0]) - float(keys[n][0])))))
			n += 1
		_track.next = n
		if local >= float(_track.dur):
			if bool(_track.loop):
				_track.t0 = t
				_track.next = 0
			else:
				_track = {}
	if is_instance_valid(c.torso):
		var vy := c.torso.linear_velocity.y
		var sq: Array = CreatureReactData.shared().read.squash
		if _vy < -1.5 and vy > -0.3:
			squash = maxf(squash, float(sq[1]))   # (a landing squashes it)
		elif _vy < 0.5 and vy > 2.0:
			squash = minf(squash, -float(sq[0]))  # (a take-off stretches it)
		_vy = vy
	squash = move_toward(squash, 0.0, dt * 1.2)


## The flinch's drawn shove and squash and the animator's squash, on the drawing over the bodies (every creature).
static func post_visual(c: Creature, dt: float) -> void:
	if c.anim != null:
		c.anim.step(dt)
	if c.memory.has("life"):
		c.memory.life.step(dt)      # (what it does between its blows: boss_life.gd)
		c.memory.life.pose(c.visual)
	var off := Vector3.ZERO
	var sq := 0.0
	var way := Vector3.UP
	if c.rx != null:
		var fn := c.rx.flinch_now()
		off = fn[0]
		sq = float(fn[1])
		if off.length() > 0.0001:
			way = off.normalized()
	if c.anim != null and absf(c.anim.squash) > 0.0001:
		sq += c.anim.squash
		way = Vector3.UP if absf(c.anim.squash) > sq * 0.5 else way
	if off.length() < 0.0001 and absf(sq) < 0.0001:
		return
	var v := c.visual as Node3D
	if v == null or not is_instance_valid(v) or not is_instance_valid(c.torso):
		return
	var parent_basis := (v.get_parent() as Node3D).global_basis.orthonormalized().inverse()
	var lo: Vector3 = parent_basis * off
	var d: Vector3 = (parent_basis * way).normalized()
	# Squash along the hit (shorter), bulging across it (volume kept roughly): S = I - s dd^T + s/2 (I - dd^T)
	var s := clampf(sq, -0.5, 0.5)
	var bx := Vector3(1, 0, 0) * (1.0 + s * 0.5) - d * (d.x * s * 1.5)
	var by := Vector3(0, 1, 0) * (1.0 + s * 0.5) - d * (d.y * s * 1.5)
	var bz := Vector3(0, 0, 1) * (1.0 + s * 0.5) - d * (d.z * s * 1.5)
	v.transform = Transform3D(Basis(bx, by, bz), lo) * v.transform

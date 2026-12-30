extends RefCounted
## A short change to the body's voluntary step, after camera/input
## processing. Neither aim, movement intent nor drawing is overwritten.
const KEY := &"psychic_step"
const TRIED := &"mind_tried"


class Turn:
	extends Node
	const MARK := &"psychic_step"
	var cast: Node
	var f: Fighter
	var owner_slot := -1
	var pair := ""
	var left := 0.0
	var delay := 0.0
	var invert := false
	var panic := false
	var sideways := false
	var trail := []
	var active := true
	var last_frame := -1
	var last_wish := Vector3.ZERO
	var lag_cap := 0.0

	func valid() -> bool:
		return active and left > 0.0 and is_instance_valid(cast) and not cast.retired and not cast.is_queued_for_deletion() \
			and is_instance_valid(f) and f.alive and not f.is_queued_for_deletion()

	func panic_jump() -> bool:
		return panic and valid()

	func drive(intent: Vector3) -> Vector3:
		if not valid():
			return intent
		if sideways:
			# Reflect voluntary strafe across this viewer's facing.
			# Their aim, forward travel, vertical velocity and glyph stay intact.
			var yaw := f.torso.global_rotation.y
			var front := Vector3(sin(yaw), 0.0, cos(yaw))
			if f is Creature and f.brain != null:
				front = f.brain.gaze_axis().slide(Vector3.UP).normalized()
			else:
				var w := ClothLayer.wizard_of(f) as Wizard
				if is_instance_valid(w):
					front = Vector3(sin(w.face_yaw), 0.0, cos(w.face_yaw))
			var side := front.cross(Vector3.UP)
			return intent - side * (2.0 * side.dot(intent))
		if invert:
			return Vector3(-intent.x, intent.y, -intent.z)
		# Only horizontal requests are sampled. One sample per physics
		# frame, even when animation asks for the same input again.
		var frame := Engine.get_physics_frames()
		if frame != last_frame:
			last_frame = frame
			var rate := float(Engine.physics_ticks_per_second)
			var n := maxi(1, roundi(minf(delay, lag_cap) * rate))
			trail.append({"frame":frame, "v":intent})
			last_wish = Vector3.ZERO
			while not trail.is_empty() and int(trail[0].frame) <= frame - n:
				var previous: Dictionary = trail.pop_front()
				if int(previous.frame) == frame - n:
					last_wish = previous.v
		return Vector3(last_wish.x, intent.y, last_wish.z)

	func release() -> void:
		if not active:
			return
		active = false
		trail.clear()
		if is_instance_valid(f) and f.has_meta(MARK) and is_same(f.get_meta(MARK), self):
			f.remove_meta(MARK)
		if not is_queued_for_deletion() and is_inside_tree():
			queue_free()

	func _exit_tree() -> void:
		if is_instance_valid(f) and f.has_meta(MARK) and is_same(f.get_meta(MARK), self):
			f.remove_meta(MARK)
		active = false
		trail.clear()

	func _physics_process(dt: float) -> void:
		left -= dt
		if not valid() or not cast.home.can_hit(f):
			release()

	func landed(h: HitEvent, body: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if not valid() or f != body:
			return
		# Ignore this cast's own queued wound and all its later Beam
		# ticks. A different caster or a genuinely new blow clears it.
		if h.caster_id == owner_slot and h.get_meta(&"pair", "") == pair and int(h.get_meta(&"mind_cast", cast.cast_id)) == cast.cast_id:
			return
		if h.school == "light" or h.momentum() > 0.05:
			release()


static func span(c: Node) -> float:
	return Tuning.f("psychic.confusion_s") * Tuning.f("combo.payload_share") * clampf(c.spec.power, 0.7, 1.25)


static func current(f: Fighter) -> Turn:
	if not is_instance_valid(f) or not f.has_meta(KEY):
		return null
	var q: Variant = f.get_meta(KEY)
	if is_instance_valid(q) and q is Turn and q.valid():
		return q
	return null


static func owns(c: Node, f: Fighter) -> bool:
	var q := current(f)
	return q != null and q.cast == c


static func busy(c: Node) -> bool:
	for child in c.get_children():
		if child is Turn and child.valid():
			return true
	return false


static func clear_cast(c: Node, f: Fighter) -> void:
	var q := current(f)
	if q != null and q.cast == c:
		q.release()


static func _take(c: Node, f: Fighter, span_s: float, reverse: bool, jump: bool, lag: float) -> bool:
	if is_instance_valid(f) and f.has_meta(&"ord_clear_mind"):
		return false
	if c.retired or not c.home.can_hit(f) or f == c.source or f.torso.freeze:
		return false
	if not c.has_meta(TRIED):
		c.set_meta(TRIED, {})
	var used: Dictionary = c.get_meta(TRIED)
	var key := f.get_instance_id()
	if used.has(key):
		return false
	used[key] = true
	if current(f) != null or DuelDodge.passing(f) or (not f is Creature and (c.friend(f) or f.state != "stand" or Knockback.guarded(f))):
		return false
	var duration := minf(Tuning.f("psychic.motion_cap_s"), span_s * float(c.home.room.dazes(f)))
	if duration <= 0.0 or not RuneTrap.claim_control(f, duration):
		return false
	var q := Turn.new()
	q.cast = c
	q.f = f
	q.owner_slot = c.source.slot
	q.pair = c.spec.subject + "+" + c.spec.payload
	q.left = duration
	q.invert = reverse
	q.panic = jump and reverse and not f is Creature
	q.lag_cap = minf(0.16, duration * 0.31)
	q.delay = clampf(lag, 0.0, q.lag_cap)
	c.add_child(q)
	f.set_meta(KEY, q)
	c.court.hits.landed.connect(q.landed)
	return true


static func invert(c: Node, f: Fighter, seconds: float, panic_jump := false) -> bool:
	return _take(c, f, seconds, true, panic_jump, 0.0)


static func lag(c: Node, f: Fighter, seconds: float, delay: float) -> bool:
	return _take(c, f, seconds, false, false, delay)


static func lengthen(c: Node, f: Fighter, amount: float) -> void:
	var q := current(f)
	if q != null and q.cast == c and not q.invert:
		q.delay = clampf(q.delay + amount, 0.0, q.lag_cap)

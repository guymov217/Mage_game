class_name BotEyes
extends RefCounted
## The only observer of the *other* wizard and of incoming spells. Each
## sighting owns its numbers and colours. An occluded body is never updated
## through cover. Discard a sighting only once the brain has had time to see it.

var buffer: Array[Dictionary] = []
var reaction_s: float
var enemy_input: CasterInput
var blank := Color.hex((Tuning.i("trace.color_hex") << 8) | 0xff)


func _init(delay: float) -> void:
	reaction_s = BotBrain.delay_s({"reaction_s": delay}, Tuning.f("bot.read_floor_s"))


func observe(now: float, sighting: Dictionary) -> Dictionary:
	buffer.append(sighting)
	var ready := {}
	while not buffer.is_empty() and float(buffer[0].t) <= now - reaction_s + 1e-6:
		ready = buffer.pop_front()
	return ready


static func self_state(w: Wizard, cs: Caster) -> Dictionary:
	var ward := DuelWard.of(w)
	var dash := DuelDodge.of(w)
	return {"pos": w.f.torso.global_position, "floor_y": w.f.torso.global_position.y - w.f.torso_y * w.f.S,
		"down": w.f.state != "stand", "airborne": w.airborne(), "mana": cs.pool.mana,
		"focus": cs.pool.focus, "can_echo": cs.last_event != null and not cs.echo_pending(),
		"ward": ward.state() if ward != null else {}, "can_ward": ward != null and ward.can_raise(),
		"dash": dash.state() if dash != null else {}, "can_dash": dash != null and dash.can_dash()}


## A wall between the camera and an object blocks the view. The view is
## checked before queuing a snapshot, never again at the decision tick.
func visible(cam: MagisterCam, p: Vector3) -> bool:
	if not cam.is_position_in_frustum(p):
		return false
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position, p, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
	return cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func see(c: Courtyard, ci: CasterInput, now: float) -> Dictionary:
	var w := ci.wizard
	var other: Wizard = c.wizards[1 - w.slot]
	var state := {"t": now, "foe": {}, "incoming": []}
	if not is_instance_valid(enemy_input):
		for child in c.get_children():
			if child is CasterInput and child.wizard == other:
				enemy_input = child
				break
	var f := other.f
	if is_instance_valid(f.torso) and visible(ci.cam, f.torso.global_position):
		var arm: VoxelPart = f.by_name.get("forearm" + other.wand_side())
		var human := {"pos": f.torso.global_position, "vel": f.torso.linear_velocity,
			"facing": other.face_yaw, "airborne": other.airborne(), "down": f.state != "stand",
			"hands": [CastBody.hand_there(other, "L"), CastBody.hand_there(other, "R")],
			"arm": f.torso.global_position, "head": f.torso.global_position,
			"ward": DuelWard.held(other), "dashing": DuelDodge.passing(f),
			"drawing": false, "colors": [], "orb": {}}
		if is_instance_valid(arm) and not arm.severed and visible(ci.cam, arm.global_position):
			human.arm = arm.global_position
		if is_instance_valid(f.head) and not f.head.severed and visible(ci.cam, f.head.global_position):
			human.head = f.head.global_position
		if enemy_input != null:
			var trace := enemy_input.trace
			if is_instance_valid(trace) and visible(ci.cam, trace.global_position):
				human.drawing = true
				for i in trace.part_count():
					var col := trace.part_color(i)
					if not col.is_equal_approx(blank):
						human.colors.append(col)
			if enemy_input.caster != null and enemy_input.caster.charge != null and visible(ci.cam, other.tip()):
				human.orb = enemy_input.caster.charge.seen()
				human.orb["tip"] = other.tip()
				human.orb["direction"] = (other.tip() - (human.arm as Vector3)).normalized()
		state.foe = human
	# The sweep's read-only fallback for R9. Only the visible flight is copied.
	if is_instance_valid(c.solid):
		for p: SolidPieces.Piece in c.solid.pieces:
			if p.caster == w.f or not p.in_flight() or not visible(ci.cam, p.pos):
				continue
			state.incoming.append({"pos": p.pos, "vel": p.vel, "school": p.school, "form": p.form,
				"caster_slot": other.slot if p.caster == f else -1, "born_t": now - p.age, "radius": p.radius})
	return observe(now, state)

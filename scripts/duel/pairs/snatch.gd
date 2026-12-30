extends "res://scripts/duel/pairs/pair_forms.gd"
## Space then Telekinesis. Every exit is fixed before its fingers appear.
## The Ward looks at that opening. There is no direct blow from the wand.
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Tug := preload("res://scripts/duel/pairs/snatch_hand.gd")
const Prop := preload("res://scripts/duel/pairs/snatch_prop.gd")
const Art := preload("res://scripts/duel/pairs/snatch_art.gd")
var gates := []
var entry := Vector3.INF
var arrival := Vector3.INF
var forward := Vector3.ZERO
var warning := 0.0
var jet := {}
var _coat_slot := -1
var _tried := {}
var _beam_set := false
var _wall_used := false
var _stone: RigidBody3D
var _stone_end := 0.0


func start() -> void:
	entry = ev.tip
	forward = flat_aim()
	warning = Tuning.f("combo.space_exit_telegraph_s")
	var here := feet_point()
	# Leave elbow room beyond the five points beneath the feet. The
	# arriving body is checked again on catch and just before passage.
	var box := BoxShape3D.new()
	box.size = Vector3(1.90, 2.12, 1.90)
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = box
	clearance.collision_mask = Path.SOLID
	for angle in [1.13, -1.13, 1.63, -1.63, 0.6, -0.6, 0.0, 2.12, -2.12, 2.44, -2.44]:
		var foot := ground(here + forward.rotated(UP, angle) * float(cfg.entry_m))
		if foot.is_finite() and absf(foot.y - here.y) < 0.27 and sees(entry, foot + UP * 0.51) and Path._stand(self, foot):
			clearance.transform = Transform3D(Basis.IDENTITY, foot + UP * 1.14)
			if not get_world_3d().direct_space_state.intersect_shape(clearance, 1).is_empty():
				continue
			arrival = foot
			break
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.WAKE, "sparks": [Art.FOAM, Art.Hand.RIM], "light": Art.TEAL, "n": 14}


func busy() -> bool:
	return not gates.is_empty() or _coat_slot >= 0 or is_instance_valid(_stone)


func _opening(spot: Vector3, mouth: Vector3, dir: Vector3, radius: float, seconds: float) -> void:
	if not spot.is_finite() or not mouth.is_finite() or entry.distance_to(mouth) > float(cfg.range_m) + float(cfg.side_m):
		return
	if ev.has_meta(&"ord_rolled_mouth") and get_meta(&"rolled_receipt","")=="space+chaos":
		const RolledGate := preload("res://scripts/duel/pairs/portal_mouth.gd")
		mouth = RolledGate.rolled(self,spot,mouth)
		if not RolledGate.clear(self,spot,mouth,radius):
			return
		dir = mouth.direction_to(spot+UP*0.89)
	var g := {"spot": spot, "exit": mouth, "dir": dir, "r": radius, "born": age,
		"due": age + warning, "end": age + warning + seconds, "part": null, "hook": null, "spent": false}
	gates.append(g)
	if gates.size() == 1:
		note("exit", mouth)
		cue("charge_hum_rise", mouth)


## Side mouths need a real standing place and an unobstructed path to
## the mark. A corner can deny both, even with an unobstructed crosshair.
func _beside(spot: Vector3, span: float) -> void:
	if not spot.is_finite() or entry.distance_to(spot) > float(cfg.range_m):
		return
	var lean := forward.cross(UP)
	# Keep the opening at the advertised distance. If there is a pillar
	# on the first side line, test both flanks of the same side arc.
	for slope: float in [0.16, 0.45, 0.68, 0.9, -0.16, -0.45, -0.68]:
		if _try_side(spot, span, lean, slope):
			return
	note("corner", spot)
	cue("hand_open", spot)
	splash(spot, UP, 14, 2.9, 0.068, Art.WAKE, 0.34)


func _try_side(spot: Vector3, span: float, lean: Vector3, slope: float) -> bool:
	for side: float in [1.0, -1.0]:
		var across := (lean * side + forward * slope).normalized()
		var foot := ground(spot + across * float(cfg.side_m))
		if not foot.is_finite() or absf(spot.y - foot.y) > 0.3 or not Path._stand(self, foot):
			continue
		var mouth := foot + UP * 1.08
		if not sees(foot + UP * 0.11, mouth + UP * 1.04):
			continue
		if not sees(spot + UP * 1.04, mouth) or not sees(spot + UP * 0.23, foot + UP * 0.23):
			continue
		# The centre ray can graze cover that would stop a shoulder.
		var flank := across.cross(UP) * 0.33
		var shin := UP * 0.23
		if not sees(spot + shin + flank, foot + shin + flank) or not sees(spot + shin - flank, foot + shin - flank):
			continue
		_opening(spot, mouth, -across, span, 0.31)
		return true
	return false


func bolt() -> void:
	_beside(spot_ahead(), float(cfg.reach_m))


func burst() -> void:
	var front := ground(feet_point() + forward * float(cfg.burst_m))
	if front.is_finite() and sees(entry, front + UP * 0.38):
		_opening(front, front + UP * 0.78, forward, float(cfg.loot_m), 0.18)


func beam() -> void:
	super()
	cue("prism_ray", entry)


func nova() -> void:
	var centre := feet_point()
	for p: Vector3 in ring(int(cfg.nova_n), float(cfg.nova_m) * 0.43, centre):
		var away := (p - centre).slide(UP).normalized()
		_opening(p, p + UP * 0.94, away, float(cfg.nova_m) * 0.61, 0.35)


func wall() -> void:
	var centre := spot_ahead()
	for p: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		var mouth := p + UP * 1.07
		if centre.is_finite() and sees(centre + UP * 0.14, p + UP * 0.14) and sees(p + UP * 0.12, mouth + UP * 0.99):
			_opening(p, mouth, forward, float(cfg.wall_m), spec.duration_s)
	lasting = not gates.is_empty()


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		lasting = true
		_opening(at, at + UP * 0.12, UP, float(cfg.raise_m), spec.duration_s)


func imbue() -> void:
	set_coat(func(h: HitEvent, p: VoxelPart):
		if coat > 0.0 and not retired:
			coat = 0.0
			_coat_slot = h.caster_id
			note("shed", p))
	cue("hand_out", entry)


func _arm(dt: float) -> void:
	if _coat_slot >= 0:
		for f: Fighter in others():
			if f.slot == _coat_slot and source.torso.global_position.distance_to(f.torso.global_position) < float(cfg.coat_m):
				_beside(ground(f.torso.global_position), float(cfg.reach_m))
				break
		_coat_slot = -1
	if not trap.is_empty() and sprung() != null:
		_opening(trap.at, trap.at + UP * 0.12, UP, float(trap.r), 0.46)
		trap.clear()
	jet = stream(dt)
	if not jet.is_empty() and not _beam_set:
		var spot := ground(jet.to)
		if spot.is_finite():
			_beam_set = true
			_beside(spot, float(cfg.reach_m))


func _wizard(f: Fighter) -> Wizard:
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and w.f == f:
			return w
	return null


func _part(f: Fighter, w: Wizard, at: Vector3) -> VoxelPart:
	if f is Creature:
		return brushes(f, at, float(cfg.hand_m))
	if spec.form in ["rune", "raise"]:
		return leg(f)
	if w == null or not CastBody.hand_there(w, w.wand_side()):
		return null
	return f.arm[w.wand_side()].fore


func _can_pull(f: Fighter) -> bool:
	if Knockback.guarded(f) or home.room.yields(f) <= 0.0:
		return false
	if f is Creature:
		return not (f as Creature).boss and not (f as Creature).reactor().guarded() and afloat(f).is_empty()
	return f.state == "stand" and f.holding == null and not is_instance_valid(f.grabbed_by) and not f.in_air() and "step" not in RuneTrap.takes(f)


func _repel(f: Fighter) -> void:
	for grip in get_tree().get_nodes_in_group("pair_grips"):
		if grip.done or grip.f != source:
			continue
		var owner_cast: Node = grip.get_parent()
		if is_instance_valid(owner_cast) and owner_cast.get("source") == f:
			grip.release("slipped")
			note("pried", f)


func _grasp(g: Dictionary, f: Fighter) -> void:
	var w := _wizard(f)
	var p := _part(f, w, g.exit)
	if not is_instance_valid(p) or p.severed or p.missing:
		return
	var at := skin_at(f, g.exit) if f is Creature else p.global_position
	if at.distance_to(g.exit) > float(cfg.hand_m) or not sees(g.exit, at):
		return
	var dir := (at - (g.exit as Vector3)).normalized()
	if dir.is_zero_approx():
		dir = g.dir
	_tried[f.get_instance_id()] = true
	g.spent = true
	g.end = age + 0.23
	if spec.form == "wall":
		_wall_used = true
	# The pane is aimed from the player's centre towards the warned
	# opening. A swinging wand must not change which way to face.
	var approach := dir
	if spec.form in ["bolt", "beam", "imbue"]:
		approach = (f.torso.global_position - (g.exit as Vector3)).slide(UP).normalized()
	if spec.form not in ["rune", "raise"] and warded(f, approach, at, "telekinesis"):
		cue("impact_ward", at)
		return
	var launch := spec.form in ["nova", "burst", "imbue"]
	var can_pull := not launch and _can_pull(f)
	var k := 0.49 if spec.form == "burst" else (0.72 if launch else 1.0)
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k) * k, "telekinesis", "blunt")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.crush_m) * sqrt(k * minf(1.0, spec.power)))
	g.part = p
	note("marked", p)
	cue("hand_close", at)
	var push := dir.slide(UP).normalized()
	if launch:
		push = (f.torso.global_position - feet_point()).slide(UP).normalized()
		_repel(f)
	if push.is_zero_approx():
		push = forward
	var speed := float(cfg.repel_mps if launch else cfg.recoil_mps) * sqrt(k)
	pay_off(f, push, speed / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.imprint(), "telekinesis")
	if not can_pull:
		return
	if spec.form == "raise":
		var grip := hold(f, g.spot, float(cfg.hold_s) * float(home.room.dazes(f)),
			{"limbs": [p], "colors": Art.WAKE, "width_m": 0.047, "strands": 1})
		if grip != null:
			g.hook = grip
			note("rooted", p)
		return
	var base := ground(f.torso.global_position)
	if not arrival.is_finite() or not base.is_finite() or not Path.clear(self, f, base, arrival, 0.12):
		note("blocked", at)
		return
	if not RuneTrap.claim_control(f, float(cfg.pull_s) + float(cfg.stumble_s)):
		note("immune", p)
		return
	var hand := Tug.new()
	add_child(hand)
	hand.bind(self, f, p, w)
	g.hook = hand
	note("held", p)


func _select(g: Dictionary) -> Fighter:
	var chosen: Fighter
	var best := float(g.r)
	for f: Fighter in others():
		if not f.alive or _tried.has(f.get_instance_id()) or DuelDodge.passing(f) or (not f is Creature and friend(f)):
			continue
		if spec.form == "nova":
			var out := (f.torso.global_position - feet_point()).slide(UP)
			if out.length() > float(cfg.nova_m) + 0.72 or out.normalized().dot(g.dir) < 0.7:
				continue
		var gap := flat_gap(f, g.spot)
		if gap <= best:
			best = gap
			chosen = f
	return chosen


func _step_gate(g: Dictionary, dt: float) -> void:
	if is_instance_valid(g.hook):
		if g.hook is Tug:
			g.hook.tug(g, dt)
		if g.hook.done:
			_finish(g, "")
		return
	if age > float(g.end) or (spec.form == "beam" and held < 0.0) or (spec.form == "wall" and _wall_used and not g.spent):
		_finish(g, "")
		return
	if g.spent or age < float(g.due):
		return
	var f := _select(g)
	if spec.form == "burst":
		# The prop passes alone. A rival within reach can be bruised by
		# the closing fingers but is never transported by a Burst.
		Prop.take(self, g)
		g.spent = true
		g.end = age + 0.22
	if f != null:
		_grasp(g, f)


func work(dt: float) -> void:
	if retired:
		return
	if is_instance_valid(_stone) and age > _stone_end:
		_stone.queue_free()
	_arm(dt)
	for g: Dictionary in gates.duplicate():
		_step_gate(g, dt)


func _finish(g: Dictionary, reason: String) -> void:
	gates.erase(g)
	if is_instance_valid(g.hook) and not g.hook.done:
		g.hook.release(reason)
	if reason == "closed":
		note("closed", g.exit)
		cue("hand_open", g.exit)
		splash(g.exit, g.dir, 23, 3.2, 0.061, Art.WAKE, 0.68)


func arcane(at: Vector3, r: float) -> void:
	if not trap.is_empty() and at.distance_to(trap.at) <= float(trap.r) + r:
		trap.clear()
		note("closed", at)
	for g: Dictionary in gates.duplicate():
		if at.distance_to(g.exit) <= r + 0.54 or (is_instance_valid(g.part) and at.distance_to(g.part.global_position) <= r):
			_finish(g, "closed")


func hazard(at: Vector3) -> Vector3:
	for g: Dictionary in gates:
		if not g.spent and near_flat(g.spot, at, g.r):
			return g.spot
	return Vector3.INF


func retire() -> void:
	super()
	trap.clear()
	coat = 0.0
	held = -1.0
	_coat_slot = -1
	jet.clear()
	for g: Dictionary in gates.duplicate():
		_finish(g, "")
	if is_instance_valid(_stone):
		_stone.queue_free()


func paint(out: Array) -> void:
	Art.paint(self, out)

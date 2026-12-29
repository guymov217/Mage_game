extends "res://scripts/duel/pairs/ember_bones.gd"
## A burning skeleton that closes its arms once. The heap is a
## passable fire, with no collider and no second grip or explosion.
var grip: Grip
var _grip_local := Vector3.ZERO
var body_hold := false
var grasped := 0
var heap := {}
var _burn_due := 0.0
var _heap_probe := 0.0
var _controls := 0
var _heap_s := 0.0
var _heap_r := 0.0


func start() -> void:
	_controls = Tuning.i("combo.summon_control_hits")
	_heap_s = Tuning.f("combo.pyre.heap_s")
	_heap_r = Tuning.f("combo.pyre.heap_radius")
	super()


func release_look() -> Dictionary:
	return {"chunks":[Hands.BONE, Hands.JOINT], "sparks":[Bones.EYE, Bones.HOT[1]], "light":Bones.EYE, "n":15}


func bolt() -> void:
	var p := throw_body("necromancy", budget, _land, Bones.spear, ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p != null:
		p.can_sever = false
		p.kind = "blunt"
		p.hits = p.bounces + 1
	cue("stone_whistle", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f) and strike_bone(f, hit.part, hit.at, hit.dir, not p.has_meta(&"cold_spear")):
		var ankle := leg(f)
		if is_instance_valid(ankle):
			_claim(f, ankle, false)
	else:
		splash(hit.at, UP, 8, 1.64, 0.084, [Hands.IVORY, Hands.BONE])


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		# A grave can still heave without an available corpse.
		pulse(at + UP * 0.67, float(cfg.raise_m), true)
		awaken(at)


func burst() -> void:
	pulse(source.torso.global_position, float(cfg.burst_m), true, true)
	awaken(source.torso.global_position + flat_aim() * 1.76)


func nova() -> void:
	var at := feet_point() + UP * 0.49
	var r := float(cfg.nova_m)
	var list := near(at, r)
	list.sort_custom(func(a, b): return a[1] < b[1])
	wave = {"at":at, "r":r, "born":age, "fan":false, "hot":true}
	for item: Array in list:
		if _ankle(item[0], at, true):
			break
	cue("chunk_rise", at)


func _ray() -> void:
	var before := _beam_met
	super()
	if not before and _beam_met and not is_instance_valid(walker):
		var f: Fighter = jet.hit.fighter
		var foot := leg(f)
		if is_instance_valid(foot):
			_claim(f, foot, false)


func _ankle(f: Fighter, from: Vector3, hot: bool) -> bool:
	var p := brushes(f, from, 99.0) if f is Creature else leg(f)
	if not is_instance_valid(p) or not sees(from, p.global_position):
		return false
	if not strike_bone(f, p, p.global_position, from.direction_to(p.global_position), hot):
		return false
	_claim(f, p, false)
	return true


func _claim(f: Fighter, p: VoxelPart, hug: bool, point := Vector3.INF) -> bool:
	if grasped >= _controls or is_instance_valid(grip) or Knockback.guarded(f) or DuelDodge.passing(f):
		return false
	if f is Creature and (float(home.room.yields(f)) <= 0.0 or (f as Creature).reactor().guarded()):
		return false
	var foot := point if hug else ground(p.global_position, 4.5)
	if not foot.is_finite() or (not hug and p.global_position.y - foot.y > 1.18):
		return false
	var time := float(cfg.grip_s) * (1.0 if hug else 0.65) * float(home.room.dazes(f))
	if time <= 0.0:
		return false
	grip = hold(f, foot, time, {"limbs":[p], "colors":[Hands.JOINT, Hands.IVORY, Bones.EYE],
		"width_m":0.052, "strands":2, "turns":1.18, "slow":0.31 if hug else 0.42})
	if grip == null:
		return false
	grasped += 1
	body_hold = hug
	_burn_due = age + float(cfg.heap_tick_s)
	note("hug" if hug else "hem", f)
	if hug:
		_grip_local = p.to_local(point)
	cue("bone_crack", point if hug else p.global_position)
	return true


func encounter(body: Walker, f: Fighter, p: VoxelPart, at: Vector3) -> void:
	if strike_bone(f, p, at, body.way, body.lit, 0.32, true) and _claim(f, p, true, at):
		body.closed = true
		body.target = f
	else:
		body.fall("spent")


func _free(reason: String) -> void:
	if is_instance_valid(grip) and not grip.done:
		grip.release(reason)
	grip = null
	body_hold = false


func _grasp_step() -> void:
	if not is_instance_valid(grip) or grip.done or not is_instance_valid(grip.f) or not home.can_hit(grip.f):
		_free("released")
		if is_instance_valid(walker) and walker.closed:
			walker.fall("spent")
		return
	var f := grip.f
	if not body_hold:
		if grip.body0.distance_to(f.torso.global_position) > float(cfg.tear_m):
			_free("torn")
		return
	if not is_instance_valid(walker):
		_free("released")
		return
	var p := grip.limbs[0] as VoxelPart
	if not is_instance_valid(p) or p.fighter != f or p.severed or p.missing:
		walker.fall("spent")
		return
	# Keep the flame and the clasp on the moving surface that was touched.
	var from := walker.global_position + UP * 0.87
	var at := p.to_global(_grip_local)
	grip.anchor = at
	walker.hand.palm = at
	if from.distance_to(at) > float(cfg.reach_m) + 0.53 or not walker._clear(from, at):
		walker.fall("spent")
	elif walker.lit and age >= _burn_due:
		_burn_due = age + float(cfg.heap_tick_s)
		ignite(f, p, at, 0.64)


func break_arm(body: Walker, p: SolidPieces.Piece, at: Vector3, force: float) -> bool:
	if not body.closed or p.kind != "blunt" or force < float(cfg.blunt_J) or not body.arm_hit(at):
		return false
	body.fall("arms")
	return true


func fallen(at: Vector3, why: String, lit: bool) -> void:
	if body_hold:
		_free(why)
	if not lit or why not in ["arms", "spent", "cracked"]:
		return
	var foot := ground(at + UP * 0.2)
	if not foot.is_finite():
		return
	heap = {"at":foot, "born":age, "end":age + _heap_s, "seen":{}}
	note("heap", foot)
	cue("wildfire_catch", foot)


func _embers() -> void:
	if heap.is_empty():
		return
	if age >= float(heap.end):
		heap.clear()
		return
	if age < _heap_probe:
		return
	_heap_probe = age + float(cfg.probe_s)
	var at: Vector3 = heap.at + UP * 0.19
	for f: Fighter in others() + [source]:
		if not is_instance_valid(f) or not home.can_hit(f) or flat_gap(f, at) > _heap_r or DuelDodge.passing(f):
			continue
		if f != source and not f is Creature and friend(f):
			continue
		var id := f.get_instance_id()
		if age < float(heap.seen.get(id, 0.0)):
			continue
		var p := brushes(f, at, _heap_r) if f is Creature else leg(f)
		if is_instance_valid(p) and p.global_position.y - at.y < 0.82 and sees(at, p.global_position):
			heap.seen[id] = age + float(cfg.heap_tick_s)
			ignite(f, p, p.global_position, 0.59)
			note("crossed", f)


func water(at: Vector3, r: float) -> void:
	super(at, r)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r + p.radius:
			p.set_meta(&"cold_spear", true)
	if not heap.is_empty() and near_flat(heap.at, at, _heap_r + r):
		heap.clear()
		note("doused")
		cue("steam_hiss", at)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if school != "life":
		return
	if is_instance_valid(grip) and near_flat(grip.anchor, at, r):
		_free("dust")
	if not heap.is_empty() and near_flat(heap.at, at, _heap_r + r):
		heap.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r + p.radius:
			p.state = SolidPieces.GONE
			note("dust")


func work(dt: float) -> void:
	if retired:
		return
	if not trap.is_empty():
		var f := sprung(true)
		if f != null and _ankle(f, trap.at + UP * 0.53, not fire_out):
			trap.clear()
	step_bones(dt)
	if body_hold or is_instance_valid(grip):
		_grasp_step()
	_embers()


func busy() -> bool:
	return super() or not heap.is_empty() or (is_instance_valid(grip) and not grip.done)


func hazard(at: Vector3) -> Vector3:
	if not heap.is_empty() and near_flat(heap.at, at, _heap_r):
		return heap.at
	return super(at)


func retire() -> void:
	_free("dismissed")
	heap.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	if not heap.is_empty():
		Bones.heap(out, heap.at, _heap_r, age - float(heap.born), float(heap.end) - age)
	if is_instance_valid(grip) and not grip.done and not body_hold:
		Hands.hand(out, grip.anchor + UP * 0.048, UP, flat_aim(), 0.81, 0.91)

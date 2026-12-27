extends "res://scripts/duel/pairs/light_bearer.gd"
## A white needle arrives at once. The purple pinch stays put in the
## room. Its owner can keep drawing, change hands, or break the tether.
const Pin := preload("res://scripts/duel/pairs/wand_fastener.gd")
const Art := preload("res://scripts/duel/pairs/wand_pinch_art.gd")
const Optics := preload("res://scripts/duel/pairs/burning_ray.gd")
const Path := preload("res://scripts/duel/pairs/light_path.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
var pins := []
var lines := []
var dark := []
var guard := {}
var _next_ray := 0.0
# Only the latest pulse's final, exposed leg can steer each grip.
var beam_legs := {}


func release_look() -> Dictionary:
	return {"chunks": [Art.AMBER, Art.CORE], "sparks": [Art.IRIS], "light": Art.CORE, "n": 10}


func bolt() -> void:
	_pending = true


func burst() -> void:
	_pending = true


func nova() -> void:
	_pending = true


func wall() -> void:
	_pending = true


func raise() -> void:
	_pending = true


func beam() -> void:
	super()
	cue("hand_out", ev.tip)


func rune() -> void:
	_rune()


func imbue() -> void:
	guard = Pin.varnish(self)
	set_coat(_answer)
	cue("orb_seat", ev.tip)


func _answer(_h: HitEvent, _part: VoxelPart) -> void:
	if not guard.is_empty() and is_instance_valid(guard.weapon):
		note("shed", guard.weapon)
		cue("snow_glint", guard.weapon.tip_world())


func open_form() -> void:
	match spec.form:
		"bolt":
			_needle(ev.tip, ev.aim_dir, float(cfg.beam_m))
		"burst":
			# One paid contact. Two supporting threads reach the brim
			# and cuff of that body, or frame the miss on either side.
			_needle(ev.tip, ev.aim_dir, float(cfg.burst_m))
			if not told.has("brim") and not told.has("sleeve"):
				for i: int in [-1, 1]:
					_needle(ev.tip, ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * i), float(cfg.burst_m), 0.39)
		"nova":
			_range(feet_point() + UP, float(cfg.nova_m))
		"wall":
			_wall()
			# A tip projects farther than a sleeve. Give the sheet time
			# to unfold before the one paid crossing can take a wrist.
			_scan = age + float(cfg.arm_s)
		"raise":
			var foot := spot_ahead()
			if foot.is_finite() and sees(ev.tip, foot + UP):
				anchors.append(foot + UP * 1.19)


func _line(a: Vector3, b: Vector3, dim: bool) -> void:
	if lines.size() < 28 and a.distance_squared_to(b) > 0.0001:
		lines.append({"a": a, "b": b, "dim": dim, "end": age + float(cfg.trace_s)})


func gleam(a: Vector3, b: Vector3, skin: Fighter = null) -> bool:
	if a.distance_squared_to(b) < 0.00001:
		return true
	var shadow := Optics._shadow(self, a, b)
	var turn: Vector3 = shadow.at
	if turn.is_finite():
		Contacts.light(self, a, turn)
		Contacts.intercept(self, shadow.piece, a, turn)
		_line(a, turn, false)
		_line(turn, turn + (UP - a.direction_to(b) * 0.37) * 0.84, true)
		note("deflected", turn)
		return false
	_line(a, b, false)
	Contacts.light(self, a, b, skin)
	return true


func _needle(a: Vector3, d: Vector3, reach_m: float, k := 1.0, depth := 0) -> void:
	if d.is_zero_approx() or reach_m < 0.042 or depth > 2:
		return
	var ray := Path.trace(self, a, a + d.normalized() * reach_m)
	var end: Vector3 = ray.to
	var turn: Vector3 = ray.turn
	if turn.is_finite():
		if not gleam(a, turn):
			return
		note("bent", turn)
		reach_m -= a.distance_to(turn)
		a = turn
	# Only the last, unobstructed leg can touch the wearer. A pane
	# may report its owner as the fighter without reaching the skin.
	var f: Fighter = ray.hit.get("fighter")
	var skin: Fighter = f
	if ray.hit.get("ward", false) or (is_instance_valid(f) and (not _eligible(f) or DuelWard.covers(f, ray.dir))):
		skin = null
	if not gleam(a, end, skin) or ray.hit.is_empty():
		return
	if is_instance_valid(f):
		if spec.form == "beam" and skin != null:
			var part := ray.hit.get("part") as VoxelPart
			var id := f.get_instance_id()
			if is_instance_valid(part) and not part.missing and not part.severed and not beam_legs.has(id):
				beam_legs[id] = {"a": a, "b": end}
		_pit(f, ray.hit.part, end, ray.dir, k)
		return
	var col := ray.hit.collider as CollisionObject3D
	if col == null:
		return
	var b := SolidPieces.breakable_of(col)
	var left_m := reach_m - a.distance_to(end) - 0.014
	var way: Vector3 = ray.dir
	var normal := Optics._mirror(b, end)
	if depth >= 2:
		note("cover", end)
	elif Optics._clear(self, col, b):
		note("through", end)
		_needle(end + way * 0.014, way, left_m, k, depth + 1)
	elif not normal.is_zero_approx():
		way = way.bounce(normal).normalized()
		note("reflected", end)
		_needle(end + way * 0.014, way, left_m, k * 0.86, depth + 1)
	elif col.has_meta(&"pair_ice") or (is_instance_valid(b) and b.kind in ["ice", "crystal"]):
		note("split", end)
		cue("prism_split", end)
		for i in range(-1, 2):
			var child := way.rotated(UP, i * deg_to_rad(float(cfg.split_deg)))
			_needle(end + child * 0.014, child, left_m, k / 3.0, depth + 1)
	else:
		note("cover", end)


func _pit(f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3, k: float) -> void:
	if not _eligible(f) or not is_instance_valid(part) or part.severed or part.missing:
		return
	# A Ward raised during a grip can intercept the next pulse. Never
	# repay a wound or reclaim control after releasing the first grip.
	if warded(f, dir, at, "light") or struck.has(f.get_instance_id()):
		return
	var power := clampf(sqrt(spec.power * k), 0.62, 1.0)
	var impulse := maxf(Tuning.f("combo.min_body_impact"), budget * k * float(cfg.hit_k))
	var h := blow(f, part, at, dir, impulse, "light", "burn", 0.2)
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.opening_m) * power)
	var grip := Pin.new()
	if grip.take(self, f, part, k):
		pins.append(grip)
		_line(h.point, grip.at, true)
	var along := dir.slide(UP).normalized()
	pay_off(f, flat_aim() if along.is_zero_approx() else along, float(cfg.push_mps) * power / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.print_style(), "light")
	note("impact", h.point)


func _range(at: Vector3, r: float, _fan := false) -> void:
	if not at.is_finite():
		return
	var options := []
	for row_: Array in near(at, r + 1.21):
		var f: Fighter = row_[0]
		if not _eligible(f) or struck.has(f.get_instance_id()):
			continue
		var p: VoxelPart = row_[2]
		var aim := skin_at(f, at)
		var range_to := float(row_[1])
		var w := Pin.wizard_of(self, f)
		if is_instance_valid(w) and is_instance_valid(w.held_wand()):
			var tip := w.tip()
			var grip: VoxelPart = f.arm[w.wand_side()].fore
			if sees(at, tip) and is_instance_valid(grip) and not grip.severed and not grip.missing and sees(at, grip.global_position):
				if at.distance_to(tip) < range_to + float(cfg.gate_tip_m):
					range_to = minf(range_to, at.distance_to(tip))
					p = grip
					aim = grip.global_position
		if range_to <= r:
			var priority := range_to
			if spec.form == "raise" and is_instance_valid(w) and is_instance_valid(w.held_wand()):
				priority = at.distance_to(w.tip())
			options.append({"f": f, "part": p, "at": aim, "d": priority})
	options.sort_custom(func(a, b): return a.d < b.d)
	for e: Dictionary in options:
		var dir := at.direction_to(e.at)
		if spec.form == "wall" or dir.is_zero_approx():
			dir = flat_aim()
		var covered := DuelWard.covers(e.f, dir)
		var end: Vector3 = e.at
		if covered and not at.is_equal_approx(end):
			end = Geometry3D.get_closest_point_to_segment(SpellPhysics.pane(e.f, at).at, at, end)
		if gleam(at, end, null if covered else e.f):
			_pit(e.f, e.part, end, dir, 1.0)
		if spec.form in ["raise", "rune"]:
			if spec.form == "raise":
				anchors.clear()
			break


func _drop(q: Pin, why: String) -> void:
	pins.erase(q)
	q.release(self)
	note(why, q.at)
	if not retired:
		cue("hand_open", q.at)


# Pry just the grip in reach. No reflected ray, fresh hit or new pin.
func arcane(at: Vector3, r: float) -> void:
	for q: Pin in pins.duplicate():
		if at.distance_to(q.at) <= r and sees(at, q.at):
			_drop(q, "pried")


func shade(at: Vector3, r: float) -> void:
	if dark.size() >= 8:
		dark.pop_front()
	dark.append({"at": at, "r": r, "end": age + float(cfg.tint_s)})
	for q: Pin in pins.duplicate():
		if at.distance_to(q.at) <= r and sees(at, q.at):
			_drop(q, "unlit")
	for p: Vector3 in anchors.duplicate():
		if at.distance_to(p) <= r and sees(at, p):
			anchors.erase(p)
	if not guard.is_empty() and is_instance_valid(guard.weapon):
		var tip: Vector3 = guard.weapon.tip_world()
		if at.distance_to(tip) <= r and sees(at, tip):
			Pin.uncoat(guard)
			coat = 0.0
			note("unlit", tip)


func during(dt: float) -> void:
	if held >= 0.0:
		jet = stream(dt)
		if jet.is_empty() or age >= _next_ray:
			beam_legs.clear()
		if not jet.is_empty() and age >= _next_ray:
			_next_ray = age + float(cfg.beam_step_s)
			_needle(jet.from, jet.dir, float(cfg.beam_m))
	if not guard.is_empty() and (coat <= 0.0 or not is_instance_valid(guard.f) or not is_instance_valid(guard.weapon) or guard.weapon.holder != source):
		Pin.uncoat(guard)
	for q: Pin in pins.duplicate():
		if not q.step(self, dt):
			_drop(q, "freed")
	lines = lines.filter(func(e): return e.end > age)
	dark = dark.filter(func(e): return e.end > age)


func left() -> bool:
	return not pins.is_empty() or not lines.is_empty() or not guard.is_empty()


func glows() -> Array:
	var out := []
	for q: Pin in pins:
		if not q.falling:
			out.append({"at": q.at, "c": Art.IRIS, "e": 0.89, "r": 1.22})
	for p: Vector3 in anchors:
		out.append({"at": p, "c": Art.CORE, "e": 0.52, "r": 1.09})
	return out


func paint(out: Array) -> void:
	Art.paint(self, out)


func _free_all() -> void:
	for q: Pin in pins:
		q.release(self)
	pins.clear()
	beam_legs.clear()
	Pin.uncoat(guard)
	lines.clear()
	dark.clear()


func retire() -> void:
	super()
	_free_all()


func _exit_tree() -> void:
	_free_all()
	super()

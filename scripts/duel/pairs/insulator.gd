extends "res://scripts/duel/pairs/pair_forms.gd"
## Ice + Lightning. Each shard is its own sealed circuit. It can cut a
## wet robe, but neither the wearer nor a puddle becomes a conductor.
const Art := preload("res://scripts/duel/pairs/insulator_art.gd")
const Earth := preload("res://scripts/duel/pairs/ground_arc.gd")
var pins: Array = []
var panes: Array = []
var sleeve := {}
var sleet := {}
var wave := Vector3.INF
var _next := 0.0
var _first := 0
var _windows := {}


func release_look() -> Dictionary:
	return {"chunks": Art.GLASS, "sparks": [Art.GOLD, Art.WHITE], "shape": "shard", "light": Art.CYAN, "n": 18}


func busy() -> bool:
	return not pins.is_empty() or not panes.is_empty() or not sleeve.is_empty() or wave.is_finite()


func bolt() -> void:
	_shard(ev.aim_dir, 1.0)
	cue("shard_out", ev.tip)


func burst() -> void:
	# The first body to collect a shard owns the entire salvo.
	for i in [0, -1, 1]:
		_shard(ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * float(i)), 0.72)
	cue("shard_out", ev.tip)


func _shard(dir: Vector3, scale_: float) -> void:
	var p := throw_body("ice", budget * float(cfg.shard_k), _strike_glass, Art.dart.bind(scale_), ev.tip, dir, float(cfg.speed_mps))
	if p != null:
		# The sweeper still resolves Ward, stone and flight. Spend the
		# actual hit through blow() once, including the Burst budget.
		p.hits = p.bounces + 1
		p.mass_kg = float(cfg.mass_kg) * scale_
		p.heat = -1.0
		p.can_sever = false
		p.g = 0.0
		p.g_after = 0.0


func _strike_glass(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	splash(hit.at, hit.normal, 13, 3.7, 0.075, Art.GLASS, 0.24, 0.9)
	cue("ice_crack", hit.at)
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if f == null:
		home.scar.mark(hit.at, 0.29, "frost")
		return
	if spec.form == "burst":
		if _first != 0 and f.get_instance_id() != _first:
			return
		_first = f.get_instance_id()
	_stab(f, hit.part, hit.at, hit.dir, 0.30 if spec.form == "burst" else float(cfg.shard_k))


func beam() -> void:
	super()
	cue("shard_out", ev.tip)


func wall() -> void:
	for foot: Vector3 in row(int(cfg.row_n), float(cfg.row_m)):
		_pane(foot, float(cfg.wall_h), float(cfg.wall_m))


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		_pane(foot, float(cfg.raise_h), float(cfg.raise_m))


func _pane(foot: Vector3, height: float, reach: float) -> void:
	lasting = true
	if panes.is_empty():
		cue("ice_grow", foot)
	panes.append({"foot": foot, "h": height, "r": reach, "axis": flat_aim().cross(UP)})
	home.scar.mark(foot, 0.41, "frost")


func nova() -> void:
	wave = feet_point()
	cue("ice_grow", wave)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


func imbue() -> void:
	set_coat(_shed)
	cue("ice_grow", source.torso.global_position)


func _shed(h: HitEvent, part: VoxelPart) -> void:
	if retired or not is_instance_valid(part):
		return
	coat = 0.0
	note("shed")
	splash(part.global_position, UP, 13, 2.7, 0.069, Art.GLASS, 0.28)
	# Never nest another attack in the queue's landed callback.
	sleeve = {"id": h.caster_id, "at": part.global_position}


func _touch() -> void:
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and source.grabbed_by == w and w.f.holding != null:
			coat = 0.0
			sleeve = {"id": w.f.slot, "at": source.torso.global_position, "hand": w.f.holding.side}
			note("burst_coat")
			return


func _answer() -> void:
	var q := sleeve
	sleeve = {}
	if not is_instance_valid(source) or not source.alive:
		return
	for f: Fighter in others():
		if f.slot != q.id:
			continue
		var p := brushes(f, q.at, float(cfg.touch_m))
		if p == null:
			continue
		if q.has("hand") and f.arm.has(q.hand):
			p = f.arm[q.hand].fore
		if is_instance_valid(p) and sees(q.at, p.global_position):
			_stab(f, p, p.global_position, (q.at as Vector3).direction_to(p.global_position), float(cfg.shard_k))
		return


func _stab(f: Fighter, p: VoxelPart, at: Vector3, direction: Vector3, k: float) -> void:
	if not is_instance_valid(f) or not is_instance_valid(p) or p.severed or p.missing or not home.can_hit(f):
		return
	var way := flat_aim() if direction.is_zero_approx() else direction.normalized()
	if warded(f, way, at, "ice"):
		return
	var id := f.get_instance_id()
	var first := not struck.has(id)
	if not first and spec.form not in ["beam", "burst"]:
		return
	# Generic negative hit heat would freeze the whole joint and slow
	# both feet on every Beam tick. The sealed wound chills only here.
	var h := blow(f, p, at, way, budget * k, "ice", "stab")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.plug_m) * (1.0 if first else 0.51))
	ClothLayer.frost(f, p, at, 0.78)
	if is_instance_valid(Matter.current):
		Matter.current.add_part(p, "cold", k)
	var sink := Earth.stop(court, at, p.global_position)
	if not sink.is_finite():
		h.charge_e = clampf(spec.power * Tuning.f("combo.payload_share"), 0.0, 1.0) * (1.0 if first else float(cfg.beam_k))
	if first:
		var shove := way.slide(UP).normalized()
		pay_off(f, flat_aim() if shove.is_zero_approx() else shove, float(cfg.recoil_mps), Art.snap(), "ice")
		note("pierced", p)
	elif spec.form == "beam":
		note("sleet")
		return
	# Earth drains the centre, leaving only the ice wound. A second
	# shard can reach another joint without buying another control.
	if sink.is_finite():
		note("grounded", sink)
		return
	if first:
		var secs := float(cfg.limp_s) * float(cfg.limp_mult) * float(home.room.dazes(f))
		if Knockback.guarded(f) or not RuneTrap.claim_control(f, secs):
			note("resisted")
			return
		_windows[id] = age + secs
	if float(_windows.get(id, -1.0)) <= age:
		return
	_pin(f, p, float(_windows[id]))
	for row_: Array in f._armor_near(p, p.to_local(at), float(cfg.metal_m)):
		var plate: Dictionary = row_[0]
		if ClashSound.is_metal(plate.mat) and not Fighter._cosmetic(plate.id):
			var next := _partner(f, p)
			if next != null:
				_pin(f, next, float(_windows[id]))
				note("bridged", next)
			break


func _partner(f: Fighter, p: VoxelPart) -> VoxelPart:
	for side: String in ["L", "R"]:
		if f.arm.has(side):
			if f.arm[side].fore == p:
				return f.arm[side].upper
			if f.arm[side].upper == p:
				return f.arm[side].fore
		if f.by_name.get("shin" + side) == p:
			return f.by_name.get("thigh" + side)
		if f.by_name.get("thigh" + side) == p:
			return f.by_name.get("shin" + side)
	return null


func _pin(f: Fighter, p: VoxelPart, until: float) -> void:
	if p.severed or p.missing:
		return
	for pin: Dictionary in pins:
		if pin.p == p:
			return
	var side := ""
	var boot := false
	var w: Wizard
	if not f is Creature:
		for s: String in ["L", "R"]:
			if f.arm.has(s) and p in [f.arm[s].upper, f.arm[s].fore]:
				side = s
			if p in [f.by_name.get("shin" + s), f.by_name.get("thigh" + s)]:
				boot = true
		for candidate: Wizard in court.wizards:
			if is_instance_valid(candidate) and candidate.f == f:
				w = candidate
				break
	var base := float(Matter.current.read(p).charge) if is_instance_valid(Matter.current) else 0.0
	var q := {"f": f, "p": p, "w": w, "side": side, "boot": boot, "end": until, "last": Vector3.INF, "base": base}
	pins.append(q)
	if side != "":
		f.set_meta("insulated_" + side, self)
	note("sealed", p)
	cue("fuse_spit", p.global_position)


func _free_pin(q: Dictionary) -> void:
	pins.erase(q)
	if is_instance_valid(q.p) and is_instance_valid(Matter.current):
		var extra := maxf(0.0, float(Matter.current.read(q.p).charge) - float(q.base))
		Matter.current.add_part(q.p, "charge", -minf(extra, spec.power * Tuning.f("combo.payload_share")))
	if q.side == "":
		return
	var f: Fighter = q.f
	if is_instance_valid(q.w) and q.w.hauled.get(q.side) == q.last:
		q.w.hauled.erase(q.side)
	var key := "insulated_" + str(q.side)
	if is_instance_valid(f) and f.has_meta(key) and f.get_meta(key) == self:
		f.remove_meta(key)


func _stone(hand: Vector3) -> bool:
	for dir: Vector3 in [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK]:
		var q := PhysicsRayQueryParameters3D.create(hand, hand + dir * float(cfg.stone_m), VoxelPart.LAYER_WORLD)
		q.hit_from_inside = true
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty():
			var prop := SolidPieces.breakable_of(h.collider)
			if prop == null or prop.kind == "stone":
				return true
	return false


func _droop(q: Dictionary, dt: float) -> void:
	if age >= float(q.end) or not is_instance_valid(q.f) or not is_instance_valid(q.p) or not q.f.alive or q.p.severed or q.p.missing:
		_free_pin(q)
		return
	var f: Fighter = q.f
	if q.boot:
		f.slow(3.0 * dt, float(cfg.stride))
	if q.side == "":
		return
	var wrist := f.hand_world(q.side)
	if _stone(wrist):
		_free_pin(q)
		note("drained", wrist)
		cue("impact_earth", wrist)
		return
	# A spell guiding this hand already keeps its own pose. Otherwise
	# pull it down beside its hip. Never steer the other hand or camera.
	if is_instance_valid(q.w) and q.w.hauled.get(q.side, q.last) == q.last:
		var shoulder: VoxelPart = f.arm[q.side].upper
		if is_instance_valid(shoulder):
			q.last = shoulder.global_position - UP * 0.51
			q.w.hauled[q.side] = q.last


func _tooth(q: Dictionary) -> void:
	var foot: Vector3 = q.foot
	for f: Fighter in others():
		var id := f.get_instance_id()
		if struck.has(id) or blocked.has(id):
			continue
		var mid := foot + UP * clampf(f.torso.global_position.y - foot.y, 0.12, float(q.h))
		var p := brushes(f, mid, float(q.r))
		if p == null or not sees(mid, p.global_position):
			continue
		if not f is Creature and spec.form == "wall":
			# A crossing foot or reaching hand touches the glass first.
			var nearest := INF
			for side: String in ["L", "R"]:
				if not f.arm.has(side):
					continue
				for end: VoxelPart in [f.arm[side].fore, f.by_name.get("shin" + side)]:
					if is_instance_valid(end) and not end.severed and not end.missing:
						var d := end.global_position.slide(UP).distance_to(foot.slide(UP))
						if d < nearest and sees(mid, end.global_position):
							nearest = d
							p = end
		var way := (p.global_position - foot).slide(UP).normalized()
		_stab(f, p, p.global_position, way, float(cfg.shard_k))
		splash(p.global_position, UP, 9, 2.5, 0.071, Art.GLASS)
		if spec.form == "raise":
			note("brushed", p)
			panes.erase(q)
			break


func _front() -> void:
	var span := float(cfg.nova_m) * minf(1.0, age / float(cfg.nova_s))
	var from := wave + UP * 0.45
	for f: Fighter in others():
		if struck.has(f.get_instance_id()):
			continue
		var p := brushes(f, from, span)
		if p != null and sees(from, p.global_position):
			_stab(f, p, p.global_position, (p.global_position - from).slide(UP), float(cfg.shard_k))
	if age >= float(cfg.nova_s):
		wave = Vector3.INF


func work(dt: float) -> void:
	if retired:
		panes.clear()
		sleeve.clear()
		coat = 0.0
	for q: Dictionary in pins.duplicate():
		_droop(q, dt)
	if coat > 0.0:
		_touch()
	if not sleeve.is_empty():
		_answer()
	sleet = stream(dt)
	if not sleet.is_empty() and age >= _next:
		_next = age + float(cfg.beam_step_s)
		var h: Dictionary = sleet.hit
		if not h.is_empty() and h.get("fighter") != null:
			_stab(h.fighter, h.part, sleet.to, sleet.dir, float(cfg.beam_k))
	if wave.is_finite():
		_front()
	if age >= spec.duration_s:
		panes.clear()
	elif age >= float(cfg.rise_s):
		for q: Dictionary in panes.duplicate():
			_tooth(q)
	var caught := sprung()
	if caught != null:
		var low := brushes(caught, trap.at, float(trap.r) + 0.48)
		if low == null:
			low = leg(caught)
		if is_instance_valid(low) and sees(trap.at + UP * 0.12, low.global_position):
			_stab(caught, low, low.global_position, (low.global_position - (trap.at as Vector3)).slide(UP), float(cfg.shard_k))
			splash(low.global_position, UP, 21, 3.6, 0.075, Art.GLASS)
			trap = {}


func _discharge(at: Vector3, r: float) -> void:
	for q: Dictionary in pins.duplicate():
		if is_instance_valid(q.p) and q.p.global_position.distance_to(at) <= r + 0.12 and sees(at, q.p.global_position):
			_free_pin(q)
			note("drained", at)
	for q: Dictionary in panes.duplicate():
		var point := Geometry3D.get_closest_point_to_segment(at, q.foot, (q.foot as Vector3) + UP * float(q.h))
		if point.distance_to(at) <= r + 0.26 and sees(at, point):
			panes.erase(q)
			note("drained", point)
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r) and sees(at, (trap.at as Vector3) + UP * 0.08):
		trap = {}
		note("drained", at)
	if coat > 0.0 and is_instance_valid(source) and brushes(source, at, r) != null:
		coat = 0.0
		note("drained", at)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "earth":
		_discharge(at, r)


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r + p.radius and sees(at, p.pos):
			p.state = SolidPieces.GONE
			cue("steam_hiss", p.pos)
			splash(p.pos, UP, 10, 1.25, 0.06, Art.GLASS)
			note("melted", p.pos)
	_discharge(at, r)


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in panes:
		if near_flat(q.foot, at, q.r):
			return q.foot
	return trap.at if not trap.is_empty() and near_flat(trap.at, at, trap.r) else Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func _exit_tree() -> void:
	for q: Dictionary in pins.duplicate():
		_free_pin(q)
	super()

extends "res://scripts/duel/pairs/bone_hurl.gd"
## A rib cage shuts round him, one large hand closes over them both, and throws them across the room: into the wall or the
## furniture that stands there, which breaks where he strikes it, as he does. While the ribs are shutting (0.45 s) he can
## still dash out of them, or a friend can pull him out. What is broken lets them through; the bones stay behind.
const Push := preload("res://scripts/duel/pairs/true_push.gd")
const Furniture := preload("res://scripts/duel/party_throw.gd")
const HandArt := preload("res://scripts/duel/pairs/hand.gd")
const Bones := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Skull := preload("res://scripts/duel/pairs/risen_skull.gd")
const HAND_M := 1.55
var catches := []            # who is in its arms, or in the air with it
var opened := []             # hands that have just let go: {at, way, t}
var catch_: Dictionary:      # the first of them
	get: return catches[0] if not catches.is_empty() else {}
var spills := []
var spent := false


func bolt() -> void:
	_shot(ev.aim_dir, Art.harpoon)
	cue("bone_click", ev.tip)


func burst() -> void:
	for side: float in [0.0, -1.0, 1.0]:
		_shot(ev.aim_dir.rotated(UP, side * deg_to_rad(float(cfg.burst_deg))), Art.harpoon)
	cue("bone_click", ev.tip)


func beam() -> void:
	super()
	cue("hand_out", ev.tip)


func wall() -> void:
	_open = true


func nova() -> void:
	_open = true


func raise() -> void:
	_open = true


func rune() -> void:
	_trap()


func imbue() -> void:
	set_coat(_shed)
	cue("bone_click", ev.tip)


func opening() -> void:
	match spec.form:
		"wall":
			_wall()
		"nova":
			_nearby(feet_point() + UP, float(cfg.nova_m), 12)
		"raise":
			var spot := spot_ahead()
			if not spot.is_finite() or not sees(ev.tip, spot + UP * 0.93):
				return
			var stock := Hands.nearest(self, spot, float(cfg.bone_m))
			if not stock.is_empty():
				for i in 9:
					var foot := spot if i == 0 else ground(spot + flat_aim().rotated(UP, PI * i * 0.25) * 0.82)
					if not foot.is_finite() or not sees(spot + UP, foot + UP):
						continue
					if not assemble(stock, foot, flat_aim(), false, 1.0).is_empty():
						return
			# No bones in the room to stand up: the ribs shut out of the floor instead, on who is near, and nobody walks.
			note("bare")
			_nearby(spot + UP, float(cfg.raise_m), 1)


func actor(e: Dictionary, dt: float) -> void:
	if e.mode != "walk":
		return
	var f := _walk(e, dt)
	if not is_instance_valid(f):
		return
	var w: Walker = e.w
	var grip: Dictionary = e.grip
	e.erase("grip")
	reach(f, grip.part, grip.at, grip.way, e)
	if e.mode == "walk":
		w.retire()


func reach(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, e: Dictionary) -> void:
	var push := 0.6 if not f is Creature else float(cfg.recoil_mps)      # (it closes on him; it does not knock him out of its own arms)
	if not _pulse(f, p, at, way, float(cfg.hit_k), "necromancy", push):
		return
	if (spent and spec.form != "nova") or not catch_for(f).is_empty():
		return
	spent = true
	var plan: Array = cfg.throws[spec.form]
	var beast := f is Creature
	if not beast and not _reserve(f, float(plan[0]) + float(cfg.flight_s)):
		note("immune", f)
		return
	if not e.is_empty():
		e.mode = "hug"
		e.w.air = true
		e.w.collision_layer = 0
		e.w.collision_mask = 0
		e.w.curl = 1.0
	var mid := f.torso.global_position
	var v := Knockback.com_velocity(f).slide(UP)
	var back := -v.normalized() if v.length() > 0.6 else -way.slide(UP).normalized()
	if back.is_zero_approx():
		back = flat_aim()
	catches.append({"f": f, "e": e, "limb": p, "point": p.to_local(at), "at": mid, "start": mid, "way": flat_aim(), "back": back, "phase": "brace",
		"born": age, "end": age + float(plan[0]), "seen": age, "wall": Vector3.INF, "hits": 0})
	cue("bone_click", at)
	cue("hand_close", at)
	note("hug", f)


## A nova may close on several at once: each is his own, and only the word of claim_control stands between him and a second.
func _reserve(f: Fighter, duration: float) -> bool:
	if spec.form == "nova":
		controls = mini(controls, Tuning.i("combo.summon_control_hits") - 1)
	return super(f, duration)


func catch_for(f: Fighter) -> Dictionary:
	for c: Dictionary in catches:
		if c.f == f:
			return c
	return {}


## The wall or the piece of furniture he is thrown at: three to seven metres off if the room has one there (a throw has to be
## seen), and of those the one nearest the way he was carried. Low things count: a table takes him across the hips.
func _wall_for(f: Fighter) -> Dictionary:
	var origin := f.torso.global_position
	var far := Tuning.f("combo.bone_throw.reach_m")
	var near_ := float(cfg.near_m)
	var best := INF
	var found := {}
	var space := get_world_3d().direct_space_state
	for i in int(cfg.wall_nray):
		var turn := TAU * i / float(cfg.wall_nray)
		var dir := flat_aim().rotated(UP, turn)
		for drop: float in [0.0, 0.5]:
			var a := origin - UP * drop
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + dir * far, MASK))
			if hit.is_empty() or absf(hit.normal.y) > 0.32:
				continue
			var dist := a.distance_to(hit.position)
			# (a piece of furniture needs no run-up: he goes through it, and on)
			var shelf := SolidPieces.breakable_of(hit.collider)
			var room_ := near_ * (0.5 if is_instance_valid(shelf) and shelf.is_in_group(Furniture.FURNITURE) else 1.0)
			var score := absf(wrapf(turn, -PI, PI)) / PI + (0.0 if dist >= room_ else 2.0 + (near_ - dist) * 0.3) + drop * 0.2
			if score < best:
				best = score
				found = {"at": hit.position, "way": dir, "collider": hit.collider, "far": dist}
			break
	return found


## Which way this ending throws him.
func _way(c: Dictionary) -> Vector3:
	var f: Fighter = c.f
	match String(cfg.throws[spec.form][2]):
		"back":
			return c.back
		"out":
			var out: Vector3 = (f.torso.global_position - source.torso.global_position).slide(UP)
			return out.normalized() if out.length() > 0.1 else flat_aim()
		"look":
			var d: Vector3 = (jet.dir if not jet.is_empty() else ev.aim_dir).slide(UP)
			return d.normalized() if d.length() > 0.05 else flat_aim()
		"arrow":
			return flat_aim()
	var wall_ := _wall_for(f)
	if wall_.is_empty():
		return Vector3.ZERO
	c.wall = wall_.at
	return wall_.way


func _launch(c: Dictionary) -> void:
	var f: Fighter = c.f
	var plan: Array = cfg.throws[spec.form]
	if f.torso.global_position.distance_to(c.start) > float(cfg.swing_m) or warded(f, flat_aim(), f.torso.global_position, "necromancy"):
		_end(c, "escaped")
		return
	var way := _way(c)
	var speed := float(plan[1])
	if way.is_zero_approx():
		# Nothing upright near: the hand has only the floor to throw them at.
		way = flat_aim()
		speed = float(cfg.open_mps)
		note("open_ground")
	if f is Creature:
		if not Knockback.guarded(f):
			Knockback.push_only(f, float(cfg.soft_mps) * Knockback.body_mass(f) * float(home.room.yields(f)), way, f.torso.global_position, "necromancy")
		_end(c, "tossed")
		return
	var k := Knockback.current
	c.from = k.hits.size() if is_instance_valid(k) else 0
	if not Push.launch(self, f, way * speed + UP * float(cfg.launch_mps), float(cfg.flight_s) + float(cfg.release_s)):
		_end(c, "braced")
		return
	c.phase = "flight"
	c.end = age + float(cfg.flight_s)
	c.way = way
	opened.append({"at": c.at, "way": way, "t": age})
	note("thrown", c.wall if (c.wall as Vector3).is_finite() else f.torso.global_position + way * speed * float(cfg.flight_s))
	cue("hand_open", f.torso.global_position)
	cue("impact_air_body", f.torso.global_position)


## Where he is hurt is where the solver says he struck: his part, his point, that wall's own voxels.
func _flight(c: Dictionary) -> void:
	var f: Fighter = c.f
	if f.state != "down" or age >= float(c.end):
		_end(c, "miss")
		return
	for h: Dictionary in Push.struck(f, int(c.from)):
		var met: Node = h.what if is_instance_valid(h.what) and h.what is Node else null
		if met is Fighter:
			continue
		var part: VoxelPart = h.get("part", h.get("source_part"))
		if not is_instance_valid(part) or part.missing or part.severed:
			continue
		var at: Vector3 = h.get("body_at", h.at) if not h.get("slam", false) else h.at
		var stone: Vector3 = h.get("wall_at", h.at)
		if h.has("prop") and not h.has("furniture") and at.y < f.ground_level + 0.3:
			continue               # (the flagstone he was thrown off is not what he is thrown at)
		var normal: Vector3 = h.get("normal", -(c.way as Vector3))
		var speed := float(h.get("speed", (c.way as Vector3).length() * float(cfg.throws[spec.form][1])))
		var thing := SolidPieces.breakable_of(met) if met != null else null
		_crash(c, f, part, at, stone, normal, speed, thing if h.has("furniture") else null)
		if h.get("broken", false) or met == null or (is_instance_valid(thing) and thing.broken):
			c.from = Knockback.current.hits.size()      # (a shelf lets them through: they go on to what is behind it)
			c.hits = int(c.hits) + 1
			if int(c.hits) >= 3:
				_end(c, "landed")
			return
		_end(c, "landed")
		return


func _crash(c: Dictionary, f: Fighter, part: VoxelPart, at: Vector3, stone: Vector3, normal: Vector3, speed: float, shelf: Breakable = null) -> void:
	var share := clampf(speed / float(cfg.throws[spec.form][1]), 0.3, 1.0)
	if not c.get("bitten", false):
		c.bitten = true
		var h := blow(f, part, at, normal, budget * float(cfg.crash_k) * share, "telekinesis")
		if h != null:
			h.set_meta(&"school_trial", true)
			h.set_meta(&"bone_safe", true)
			eats(h, float(cfg.bite_m) * 1.5 * sqrt(share))
		note("crash_part", part)
		note("crash_point", at)
		note("crash", stone)
		_scatter(stone + normal * 0.18, normal)
	# What is made of boards never stops two bodies thrown this hard, even where he met it with a shoulder only.
	if is_instance_valid(shelf) and not shelf.broken and speed >= float(cfg.through_mps):
		shelf.struck(stone, maxf(float(cfg.stone_J) * share, sqrt(shelf.hp / Breakable.DAMAGE_K) + 1.0), (c.way as Vector3).normalized())
		if shelf.broken:
			Furniture.carry_on(f, (c.way as Vector3).normalized() * speed, normal, Tuning.f("party.furniture_carry"))      # (and on through it, with what he had left)
	# The wall is broken where he struck it, not beside it.
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(stone + normal * 0.25, stone - normal * 0.25, VoxelPart.LAYER_WORLD))
	if not hit.is_empty():
		var thing := SolidPieces.breakable_of(hit.collider)
		var kind := thing.kind if is_instance_valid(thing) else "stone"
		var info: Dictionary = Breakable.KINDS.get(kind, Breakable.KINDS.stone)
		DustFx.chips(stone, -normal, float(cfg.stone_J), info.chip, kind)
		if is_instance_valid(thing) and not thing.broken:
			thing.struck(stone, float(cfg.stone_J) * share, -normal)
	cue("bone_crack", stone)
	cue("impact_stone", stone)


func _scatter(at: Vector3, normal: Vector3) -> void:
	splash(at, normal, 21, 2.87, 0.07, Art.BONES)
	# One recoverable bone, even for the heaviest skeleton.
	var p := court.solid.spawn({"mat": "bone_chunk", "school": "necromancy", "cls": "bone", "form": "bolt",
		"size_m": 0.17, "mass_kg": 0.41, "pos": at, "vel": normal + UP * 0.92, "clash": false})
	if p != null:
		p.hits = p.bounces + 1
		p.state = SolidPieces.LOOSE
		p.can_sever = false
		spills.append({"piece": p, "until": age + float(cfg.bone_s)})
		note("bone", p)


func dropped(e: Dictionary) -> void:
	for c: Dictionary in catches.duplicate():
		if c.e == e and not e.is_empty():
			_end(c, "unmade", false)


func pry_grip(f: Fighter) -> bool:
	var c := catch_for(f)
	if c.is_empty() or c.phase != "brace":
		return false
	_end(c, "rescued")
	return true


func _end(c: Dictionary, why: String, break_frame := true) -> void:
	if c not in catches:
		return
	catches.erase(c)
	var e: Dictionary = c.e
	note(why)
	if c.phase == "flight" or why in ["dusted", "broken_grip", "slipped"]:
		splash(c.at, UP, 15, 2.4, 0.075, Art.BONES)
	if break_frame and not e.is_empty() and is_instance_valid(e.w):
		e.w.retire()


func counter(school: String, at: Vector3, r: float) -> void:
	for c: Dictionary in catches.duplicate():
		if c.phase == "brace" and at.distance_to(c.at) <= r + 0.58 and sees(at, c.at) and school in ["life", "arcane"]:
			_end(c, "dusted" if school == "life" else "broken_grip")


func tick(dt: float) -> void:
	for s: Dictionary in spills.duplicate():
		var p: SolidPieces.Piece = s.piece
		if p.state not in [SolidPieces.LOOSE, SolidPieces.REST]:
			spills.erase(s)
		elif age >= float(s.until):
			p.state = SolidPieces.GONE
			spills.erase(s)
	opened = opened.filter(func(o): return age - float(o.t) < 0.4)
	for c: Dictionary in catches.duplicate():
		var f: Fighter = c.f if is_instance_valid(c.f) else null
		if is_instance_valid(f) and c.phase == "brace":
			# A dash breaks a rib cage that has not lifted him yet.
			var dash := DuelDodge.of_fighter(f)
			if is_instance_valid(dash) and dash.dashing():
				_end(c, "slipped")
				cue("bone_crack", c.at)
				continue
		if not is_instance_valid(f) or not is_instance_valid(f.torso) or (c.phase == "brace" and not eligible(f)) or not f.alive:
			_end(c, "escaped")
			continue
		c.at = f.torso.global_position
		if not c.e.is_empty():
			if not is_instance_valid(c.limb) or c.limb.severed or c.limb.missing:
				_end(c, "released")
				continue
			c.e.w.palm = c.limb.to_global(c.point)
			c.e.w.global_position = c.at - UP * 0.94
		if c.phase == "flight":
			_flight(c)
			continue
		if not f is Creature:
			Push.drive(f, Vector3.ZERO, float(cfg.hold_mps2), dt, 0.0, true)
		if spec.form == "beam":
			# The hook holds while the ray is on him, and throws him where the hand looks when it is let go.
			if not jet.is_empty() and jet.hit.get("fighter") == f:
				c.seen = age
			if held < 0.0 or age - float(c.seen) > 0.12:
				c.end = minf(float(c.end), maxf(age, float(c.born) + float(cfg.beam_least_s)))
		if age >= float(c.end):
			_launch(c)


func more() -> bool:
	return not catches.is_empty() or not spills.is_empty() or not opened.is_empty()


func retire() -> void:
	for c: Dictionary in catches.duplicate():
		_end(c, "retired")
	super()
	for s: Dictionary in spills:
		if s.piece.state in [SolidPieces.LOOSE, SolidPieces.REST]:
			s.piece.state = SolidPieces.GONE
	spills.clear()


## The rib cage: seven pairs of white ribs that stand open like jaws and shut round him, a skull at his shoulder, and one large
## violet hand from behind that closes over them both.
func _cage(out: Array, c: Dictionary) -> void:
	var u := clampf((age - float(c.born)) / maxf(0.05, float(cfg.shut_s)), 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	var way: Vector3 = c.way
	var f: Fighter = c.f
	var spine := f.torso.global_basis.y.normalized() if c.phase == "flight" and is_instance_valid(f) else UP
	var front := way.slide(spine).normalized()
	if front.is_zero_approx():
		front = way.cross(spine).normalized()
	var side := front.cross(spine).normalized()
	var mid: Vector3 = c.at
	var back := mid - front * 0.40
	for i in 9:
		out.append(VoxelShape.cube(back + spine * (0.52 - i * 0.13), 0.115, Art.BONES[2], 0.0))
	for i in 6:
		var root := back + spine * (0.44 - i * 0.165)
		var wide := (0.50 - 0.035 * absf(i - 2.0)) * lerpf(1.45, 1.0, u)
		for n: float in [-1.0, 1.0]:
			var last := root
			for j in range(1, 8):
				var a := lerpf(0.25, lerpf(1.25, 2.75, u), j / 7.0)
				var p := mid + spine * (0.44 - i * 0.165 - 0.018 * j) + side * n * sin(a) * wide - front * cos(a) * wide * 0.92
				Bones.bone(out, last, p, 0.072 - 0.003 * j, Art.BONES[(i + j) % 2])
				last = p
	Skull.draw(out, back + spine * 0.80 - front * 0.05, front, 0.74, 0.35 + 0.4 * u)
	if c.phase == "brace":
		if not c.has("near"):
			c["near"] = _near_side(mid, spine, front)
		_hand(out, mid - front * 0.7 * (1.0 - u), spine * float(c.near), front, lerpf(0.05, 0.8, u), 0.8)


## Which way round him the fingers go: by the side the looker stands on (picture only), so that he sees fingers close, not a wrist.
func _near_side(mid: Vector3, spine: Vector3, front: Vector3) -> float:
	var cam := get_viewport().get_camera_3d()
	return -1.0 if cam != null and spine.cross(-front).dot(cam.global_position - mid) > 0.0 else 1.0


## The large hand stands behind them, its back to where they came from, and its fingers go round them both.
func _hand(out: Array, mid: Vector3, spine: Vector3, front: Vector3, curl: float, power: float) -> void:
	HandArt.cubes(out, HandArt.round_limb(mid, spine, -front, 0.27, HAND_M), HAND_M, curl, power)


func paint(out: Array) -> void:
	super(out)
	for c: Dictionary in catches:
		_cage(out, c)
	for o: Dictionary in opened:
		var u := (age - float(o.t)) / 0.4
		if not o.has("near"):
			o["near"] = _near_side(o.at, UP, o.way)
		_hand(out, (o.at as Vector3) + (o.way as Vector3) * 0.9 * sqrt(u), UP * float(o.near), o.way, 0.7 * (1.0 - minf(1.0, u * 3.0)), 0.8 * (1.0 - u))
	for s: Dictionary in spills:
		Art.relic(out, s.piece.pos)

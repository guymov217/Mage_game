extends "res://scripts/duel/pairs/pair_forms.gd"
## Earth then Water: MUD that sticks to a man. A heavy clod wraps the limb it strikes and stays there: it weighs. On the wand
## arm the pen and the eye come round slowly and the line shakes; on a leg he drags it and cannot dash; in the face he sees
## nothing for a moment. Water washes it off. Fire bakes it hard: then the next blunt blow, or a wall he is thrown against,
## breaks it off, and a splinter of him with it.
const WET := [Color("6d4a2c"), Color("7d5836"), Color("5a3b22"), Color("8f6840")]
const CLAY := [Color("b98553"), Color("a97546"), Color("c99763"), Color("96643a")]     # the watchmen of the Wall: potter's clay, paler than any mud
const SHOULDER := 0.78               # of a watchman's height
const BAKED := [Color("c79d6c"), Color("b58a5b"), Color("d6b083")]
var casts_: Array = []               # {on: Lodged, k, t, life, baked, slot, kg, arm}
var slings: Array = []               # flying clods
var puddle: Zone
var bank: Array = []                 # {at, tall, body}
var mortar := {}
var mat: VoxelShape
var _held := {}
var _leant := {}
var _tick := 0.0
var _draw := 0


func start() -> void:
	puddle = Zone.new(self, 3.0)
	if DisplayServer.get_name() != "headless":
		mat = VoxelShape.new()
		mat.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(mat)
	court.hits.landed.connect(_knocked)
	super()


func release_look() -> Dictionary:
	return {"chunks": WET, "sparks": [WET[3], Color("a9d3e2")], "light": Color("a08a6c"), "n": 14}


func busy() -> bool:
	return age < 0.4 or not casts_.is_empty() or not puddle.cells.is_empty() or not bank.is_empty() or not mortar.is_empty() or slings.any(func(p): return p != null and p.in_flight())


# ------------------------------------------------------------------------------------------------ forms

func _sling(from: Vector3, dir: Vector3, k: float, mps := -1.0, g := 0.0) -> void:
	var p := throw_body("earth", budget * lerpf(1.0, float(cfg.clod_k), k) * k, _stick.bind(k), _clod.bind(k), from, dir, mps)
	if p != null:
		p.g = g
	slings.append(p)


func bolt() -> void:
	_sling(ev.tip, ev.aim_dir, 1.0)
	cue("mud_out", ev.tip)


func burst() -> void:
	for i in 3:
		_sling(ev.tip, ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.burst_deg)) * (i - 1)), 1.0 / 3.0)
	cue("mud_out", ev.tip)


## Every boot within reach is caked: low clods go out all round.
func nova() -> void:
	var c := feet_point() + UP * 0.3
	var n := int(cfg.nova_n)
	for i in n:
		var d := Vector3(cos(TAU * i / n), 0.0, sin(TAU * i / n))
		splash(c + d * 0.5, d, 3, 5.0, 0.14, WET, 0.0, 0.8)
	cue("mud_splat", c)
	for q: Array in near(c, spec.radius_m):
		var way: Vector3 = (q[0].torso.global_position - c).slide(UP).normalized()
		if not warded(q[0], way, q[2].global_position, "earth"):
			_cake_legs(q[0], way, 0.55)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("mud_out", spot)


## Five watchmen of wet clay, arm in arm. What strikes one stays in him, and he slings a clod back at the hand that sent it.
func wall() -> void:
	lasting = true
	var way := flat_aim()
	var feet := row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k))
	for foot: Vector3 in feet:
		bank.append({"at": foot, "tall": float(cfg.wall_tall_m), "n": bank.size(), "dent": 0.0})
	cue("mud_out", spot_ahead())
	for s: Dictionary in bank:
		var b := StaticBody3D.new()
		b.collision_layer = VoxelPart.LAYER_WORLD
		b.collision_mask = 0
		s["wide"] = 2.0 * spec.radius_m * float(cfg.wall_k) / maxi(1, feet.size() - 1)
		# (closed up to the shoulders; between two heads there is air)
		var tall := float(s.tall)
		for q: Array in [[Vector3(s.wide, tall * SHOULDER, 0.36), tall * (SHOULDER - 1.0) * 0.5], [Vector3(0.36, tall * (1.0 - SHOULDER), 0.34), tall * SHOULDER * 0.5]]:
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = q[0]
			cs.shape = box
			cs.position.y = q[1]
			b.add_child(cs)
		add_child(b)
		b.global_transform = Transform3D(Basis(way.cross(UP).normalized(), UP, -way).orthonormalized(), (s.at as Vector3) + UP * float(s.tall) * 0.5)
		s["body"] = b


## A clay mortar that lobs a clod at his wand arm, three times.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		mortar = {"at": spot, "next": age + 0.8, "left": int(cfg.mortar_n)}
		cue("chunk_rise", spot)


## A crust of wet clay on him: it puts out the first fire that reaches him, and each blow sends a clod back.
func imbue() -> void:
	set_coat(func(h: HitEvent, part: VoxelPart) -> void:
		if age - float(told.get("shed", -1.0)) < 0.5:
			return
		Matter.douse_part(part)
		coat = maxf(0.01, coat - spec.duration_s * 0.5)
		note("shed", age)
		splash(part.global_position, UP, 18, 2.8, 0.13, WET, 0.0, 0.8)
		_send_back(h.caster_id, part.global_position))
	cue("mud_out", source.torso.global_position)


## One clod back at the wand arm of whoever sat in seat `slot`.
func _send_back(_slot: int, from: Vector3) -> void:
	var f := foe()
	if f == null:
		return
	var arm := wand_arm(f)
	var way := from.direction_to(arm.global_position)
	_sling(from + way * 0.7, way, 0.4, float(cfg.back_mps))
	note("sent_back", f)


func wand_arm(f: Fighter) -> VoxelPart:
	for w: Wizard in court.wizards:
		if w.f == f:
			var arm: VoxelPart = f.by_name.get("forearm" + w.wand_side())
			if is_instance_valid(arm) and not arm.severed:
				return arm
	return f.torso


# ------------------------------------------------------------------------------------------------ the clod on him

func _stick(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	var f: Fighter = hit.get("fighter")
	splash(hit.at, hit.get("normal", UP), roundi(24 * sqrt(k)), 3.4, 0.12, WET, 0.0, 0.8)
	cue("mud_splat", hit.at)
	if p.ward_hit:
		note("ward")
		return
	if f == null or not home.can_hit(f):
		var foot := ground(hit.at)
		if foot.is_finite():
			puddle.pour(foot, float(cfg.puddle_m) * sqrt(k))
			home.scar.mark(foot, float(cfg.puddle_m), "soil")
			note("puddle", foot)
		return
	var way := p.vel.normalized() if p.vel.length() > 0.1 else ev.aim_dir
	_cake(f, hit.part, hit.at, hit.get("normal", -way), k)
	pay_off(f, way.slide(UP) + UP * 0.08, float(cfg.recoil_mps) * sqrt(k), {"kind": "plaster", "colors": WET, "fill": 0.12 + 0.12 * k, "size": 0.07, "sheen": 0.8, "climb_s": 0.05, "burn_s": 0.2, "linger_s": 3.0, "top": 1.0}, "earth")


func _cake(f: Fighter, part: VoxelPart, at: Vector3, out: Vector3, k: float) -> void:
	for c: Dictionary in casts_:
		if c.on.f == f and c.on.part == part and not c.baked:
			c.wash_frame = Engine.get_physics_frames()
			c.k = minf(1.3, float(c.k) + k)      # (a second clod on the same limb makes it a bigger one)
			c.life = maxf(float(c.life), float(c.t) + float(cfg.cake_s))
			return
	if casts_.size() >= int(cfg.cakes_max):
		_off(casts_[0], "time")
	var on := Lodged.new(f, part, at, out)
	var c := {"on": on, "k": k, "t": 0.0, "life": float(cfg.cake_s) * lerpf(0.7, 1.0, k), "baked": false, "kg": float(cfg.cake_kg) * k, "kind": "body", "n": casts_.size() + cast_id}
	var limb := on.part
	limb.mass += float(c.kg)                    # (it weighs: every push and turn of that limb has it to carry)
	if f is Creature:
		c.kind = "beast"
		f.stagger = maxf(f.stagger, float(cfg.daze_s) * k * home.room.dazes(f))
	elif limb == f.head:
		c.kind = "face"
		home.blind(f, float(cfg.face_s) * k)
		c.wash_token = f.get_meta(&"pair_blind")
	elif limb in RuneTrap.shins_of(f) or String(limb.name).begins_with("thigh"):
		c.kind = "leg"
	elif _is_wand_arm(f, limb):
		c.kind = "wand"
	c.wash_frame = Engine.get_physics_frames()
	casts_.append(c)
	note("caked", c.kind)


func _is_wand_arm(f: Fighter, limb: VoxelPart) -> bool:
	for w: Wizard in court.wizards:
		if w.f == f:
			var s := w.wand_side()
			return limb == f.by_name.get("forearm" + s) or limb == f.by_name.get("upperArm" + s) or limb == f.by_name.get("hand" + s)
	return false


func _cake_legs(f: Fighter, way: Vector3, k: float) -> void:
	var shins := RuneTrap.shins_of(f)
	if shins.is_empty():
		shins = [Growth.lowest(f)]
	for limb: VoxelPart in shins:
		blow(f, limb, limb.global_position - way * limb.half_ext.z, way, budget * k / shins.size(), "earth", "blunt")
		_cake(f, limb, limb.global_position - way * limb.half_ext.z, -way, k)
		splash(limb.global_position, -way, 8, 2.4, 0.12, WET, 0.0, 0.8)
	pay_off(f, way, float(cfg.recoil_mps) * sqrt(k), {"kind": "plaster", "colors": WET, "fill": 0.35, "size": 0.09, "sheen": 0.8, "climb_s": 0.05, "burn_s": 0.2, "linger_s": 3.0, "top": 0.4}, "earth")


func work(dt: float) -> void:
	puddle.grow(dt)
	_tick -= dt
	var jet := stream(dt)
	if not jet.is_empty() and _tick <= 0.0:
		_tick = float(cfg.beam_every_s)
		_sling(jet.from, (jet.dir as Vector3).rotated(UP, 0.03 * sin(age * 13.0)), _tick / spec.duration_s, float(cfg.beam_mps))
		if fposmod(held, 0.4) < _tick:
			cue("mud_out", jet.from)
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		cue("mud_splat", at)
		splash(at, UP, 30, 4.0, 0.15, WET, 0.0, 0.8)
		_cake_legs(f, UP * 0.4 + flat_aim(), 0.9)
	for c: Dictionary in casts_.duplicate():
		_weigh(c, dt)
	if not mortar.is_empty():
		_lob()
	for s: Dictionary in bank:
		for who: Fighter in others():       # (whoever leans on wet clay takes some of it along)
			if age > 0.4 and flat_gap(who, s.at) < float(cfg.wall_near_m) and not _leant.has(who.get_instance_id()):
				_leant[who.get_instance_id()] = true
				s.dent = 1.0
				var off := (who.torso.global_position - (s.at as Vector3)).slide(UP).normalized()
				var arm := wand_arm(who) if not who is Creature else brushes(who, s.at + UP * 0.8, 2.0)
				if is_instance_valid(arm):
					blow(who, arm, arm.global_position, off, budget * 0.4, "earth", "blunt")
					_cake(who, arm, arm.global_position - off * arm.half_ext.z, -off, 0.7)
					pay_off(who, off, float(cfg.recoil_mps) * 0.7, {"kind": "plaster", "colors": WET, "fill": 0.2, "size": 0.08, "sheen": 0.8, "climb_s": 0.05, "burn_s": 0.2, "linger_s": 3.0, "top": 1.0}, "earth")
					cue("mud_splat", arm.global_position)
	if not bank.is_empty() and (retired or age > spec.duration_s):
		for s: Dictionary in bank:
			splash((s.at as Vector3) + UP * 0.6, UP, 10, 2.0, 0.18, WET, 0.0, 0.6)
			s.body.queue_free()
		bank.clear()
	for foe_: Fighter in others():
		var id := foe_.get_instance_id()
		var under := puddle.under(foe_)
		if not under.is_empty() and not _held.has(id) and not DuelDodge.passing(foe_):
			_held[id] = true
			if hold(foe_, puddle.place(under[0]), float(cfg.hold_s), {"colors": WET, "mound_m": 0.26}) != null:
				note("held", foe_)
				cue("mud_suck", puddle.place(under[0]))
	for k: Vector2i in puddle.cells.keys():
		if float(puddle.cells[k].t) > float(cfg.puddle_s) * (0.8 + 0.4 * rnd(int(puddle.cells[k].n), 2)):
			puddle.cells.erase(k)


## What it does to him while it is on him. Two casts on one limb do not add up: the heavier counts.
func _weigh(c: Dictionary, dt: float) -> void:
	c.t = float(c.t) + dt
	var on: Lodged = c.on
	if not on.holds() or not on.f.alive or not home.room.stands():
		_off(c, "gone")
		return
	if float(c.t) >= float(c.life):
		_off(c, "time")
		return
	var f := on.f
	var k := float(c.k) * (1.0 if not c.baked else 1.25)
	match c.kind:
		"leg":
			f.set_meta(&"caked_leg", cast_id)
			f.slow(0.1, lerpf(1.0, float(cfg.leg_slow), minf(1.0, k)))
		"body", "beast":
			f.slow(0.1, lerpf(1.0, float(cfg.body_slow), minf(1.0, k)))
		"wand":
			for w: Wizard in court.wizards:
				if w.f == f:
					var hand: Variant = home.room.hand(w.slot)
					if is_instance_valid(hand) and hand.input != null:
						c["pen"] = hand.input
						hand.input.arm_load = maxf(hand.input.arm_load, minf(float(cfg.arm_load_max), float(cfg.arm_load) * k))
						hand.input.trial_tremor = maxf(hand.input.trial_tremor, float(cfg.tremor) * k)
	# Thrown against a wall, the baked cast breaks on it.
	if c.baked and fposmod(float(c.t), 0.05) < dt and f.torso.linear_velocity.length() > float(cfg.wall_break_mps):
		var at := on.at()
		if not sees(at, at + f.torso.linear_velocity.normalized() * 0.3):
			_break_off(c, -on.out())


func offer_rinse(f: Fighter, options: Array) -> void:
	for c: Dictionary in casts_:
		if not c.baked and is_instance_valid(c.on.f) and c.on.f == f and c.on.holds():
			options.append({"tick": c.wash_frame, "kind": "mud", "remove": _rinse.bind(c)})


func _rinse(c: Dictionary) -> void:
	if c.has("wash_token") and c.on.f.get_meta(&"pair_blind", -1.0) == c.wash_token:
		c.on.f.remove_meta(&"pair_blind")
	note("washed", c.on.f)
	_off(c, "washed")


func _off(c: Dictionary, why: String) -> void:
	casts_.erase(c)
	var on: Lodged = c.on
	if is_instance_valid(on.part):
		on.part.mass = maxf(0.05, on.part.mass - float(c.kg))
	if is_instance_valid(on.f) and c.kind == "leg" and int(on.f.get_meta(&"caked_leg", -1)) == cast_id and not casts_.any(func(o): return o.on.f == on.f and o.kind == "leg"):
		on.f.remove_meta(&"caked_leg")
	if c.has("pen") and is_instance_valid(c.pen):
		c.pen.arm_load = 0.0
		c.pen.trial_tremor = 0.0
	if is_instance_valid(on.f) and is_instance_valid(on.part) and not (on.f is Creature and not on.holds()):
		splash(on.at(), on.out(), 14, 1.8, 0.13, BAKED if c.baked else WET, 0.0, 0.0 if c.baked else 0.8)
	note("off", why)


## The baked cast shatters on him.
func _break_off(c: Dictionary, way: Vector3) -> void:
	var on: Lodged = c.on
	var at := on.at()
	note("broke_off", on.f)
	cue("chunk_rise", at)
	_off(c, "broken")
	blow(on.f, on.part, at, way, budget * float(cfg.break_k) * float(c.k), "earth", "blunt")
	pay_off(on.f, way, float(cfg.recoil_mps) * 0.7, {"kind": "plaster", "colors": BAKED, "fill": 0.1, "size": 0.06, "climb_s": 0.05, "burn_s": 0.2, "linger_s": 1.2, "top": 1.0}, "earth")


func _knocked(h: HitEvent, f: Fighter, part: VoxelPart, _res: Dictionary) -> void:
	if h.get_meta(&"pair", "") == "earth+water":
		return
	for c: Dictionary in casts_.duplicate():
		if c.on.f == f and c.baked and h.kind in ["blunt", "push"] and (c.on.part == part or f is Creature):
			_break_off.call_deferred(c, h.velocity.normalized())
			return


func _lob() -> void:
	if retired or int(mortar.left) <= 0 or age > spec.duration_s + 2.0:
		if age > float(mortar.next):
			splash(mortar.at + UP * 0.5, UP, 24, 2.2, 0.17, WET, 0.0, 0.6)
			mortar = {}
		return
	if age < float(mortar.next):
		return
	mortar.next = age + float(cfg.mortar_s)
	mortar.left = int(mortar.left) - 1
	var f := foe()
	var mouth: Vector3 = mortar.at + UP * 0.95
	var aim: Vector3 = wand_arm(f).global_position if f != null else mouth + flat_aim() * 5.0
	var far := (aim - mouth).slide(UP).length()
	var fly := clampf(far / float(cfg.lob_mps), 0.4, 1.4)
	var v := (aim - mouth) / fly + UP * 4.9 * fly
	_sling(mouth + v.normalized() * 0.3, v.normalized(), 0.45, v.length(), 9.8)
	cue("mud_out", mouth)


# ------------------------------------------------------------------------------------------------ counters

func water(at: Vector3, r: float) -> void:
	for c: Dictionary in casts_.duplicate():
		if c.on.holds() and c.on.at().distance_to(at) < r + 0.2 and not c.baked:
			note("washed", c.on.f)
			_off(c, "washed")


func cold(at: Vector3, r: float) -> void: flame(at, r)       # (frozen it is as hard, and as brittle)


func flame(at: Vector3, r: float) -> void:
	for c: Dictionary in casts_:
		if c.on.holds() and c.on.at().distance_to(at) < r + 0.2 and not c.baked:
			c.baked = true
			c.life = float(c.t) + float(cfg.baked_s)
			note("baked", c.on.f)
			cue("steam_hiss", at)


## The clay wall: a clod answers whatever struck it.
func felt(_school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	for s: Dictionary in bank:
		if (s.at as Vector3).slide(UP).distance_to(at.slide(UP)) < r * 0.55 and at.y < s.at.y + float(s.tall) + 0.2 and energy > 0.5:
			s.dent = 1.0
			if from.is_finite() and (from - at).slide(UP).dot(flat_aim()) > 0.0:
				_send_back(-1, at + flat_aim() * 0.35)
			return


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	return puddle.near(at, float(cfg.shy_m))


# ------------------------------------------------------------------------------------------------ the look

## A square, heavy brick of clay, turning end over end, with a tail of water drops.
func _clod(t: float, _v: float, k: float) -> Array:
	var out := []
	var s := by_size("clod_m") * lerpf(0.65, 1.0, sqrt(k))
	var turn := Basis(Vector3.RIGHT, t * 11.0)
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				var id := x * 9 + y * 3 + z + 13
				if absi(x) + absi(y) + absi(z) == 3 and id % 3 == 0:
					continue
				out.append(VoxelShape.cube(turn * (Vector3(x, y, z * 1.25) * s * 0.42), s * (0.46 + 0.1 * rnd(id, 2)), WET[id % 4], 0.0, 1.0, 0.7))
	for i in 9:
		var u := fposmod(t * 2.4 + i * 0.217, 1.0)
		out.append(VoxelShape.cube(Vector3((rnd(i, 1) - 0.5) * s, (rnd(i, 2) - 0.5) * s - 1.2 * u * u, 0.2 + 1.2 * u), s * 0.26 * (1.0 - u), WET[i % 4] if i % 3 else Color("a9d3e2"), 0.0, 1.0, 0.9))
	return out


func paint(out: Array) -> void:
	_draw += 1
	if mat != null and _draw % 2 == 0:
		var flat := []
		for k: Vector2i in puddle.cells:
			var n := int(puddle.cells[k].n)
			flat.append(VoxelShape.cube(puddle.place(k) + UP * (-0.05 + 0.05 * rnd(n, 1)), Zone.CELL * 1.04, WET[n % 4], 0.0, 1.0, 0.8))
		mat.set_cubes(flat)
	for c: Dictionary in casts_:
		if c.on.holds():
			_cast_cubes(out, c)
	for s: Dictionary in bank:
		_clay(out, s)
	if not mortar.is_empty():
		_mortar(out)
	if not trap.is_empty():
		var r := float(trap.r) * clampf(age * 2.5, 0.0, 1.0)
		for i in 22:       # (two hands of wet clay lie open on the floor)
			var a := i * 2.4
			var u := sqrt((i + 0.5) / 22.0)
			out.append(VoxelShape.cube(trap.at + Vector3(cos(a) * r * u, 0.02 + 0.05 * float(i % 4 == 0), sin(a) * r * u), 0.21, WET[i % 4], 0.0, 1.0, 0.8))
	if coat > 0.0:
		var k := clampf(age * 4.0, 0.0, 1.0) * clampf(coat * 2.0, 0.0, 1.0)
		var t := source.torso.global_transform.orthonormalized()
		var h := source.torso.half_ext
		for i in 34:
			var a := TAU * i / 8.5
			var y := lerpf(-0.95, 0.95, i / 33.0)
			out.append(VoxelShape.cube(t * Vector3(cos(a) * (h.x + 0.04), y * h.y, sin(a) * (h.z + 0.04)), 0.16 * k, WET[i % 4], 0.0, 1.0, 0.6))


## The cast: a thick cuff of clay all round the limb, thickest where it struck, sagging a little until it is baked and cracks.
func _cast_cubes(out: Array, c: Dictionary) -> void:
	var on: Lodged = c.on
	var grow := clampf(float(c.t) / 0.12, 0.0, 1.0)
	var left := clampf((float(c.life) - float(c.t)) * 2.0, 0.0, 1.0)
	var k := float(c.k)
	var cols: Array = BAKED if c.baked else WET
	var sheen := 0.0 if c.baked else 0.7
	var s := float(cfg.cake_m) * lerpf(0.75, 1.1, minf(1.0, k)) * grow
	if on.f is Creature:
		# On a beast it is a slab on its hide, wherever that cell of its flesh has gone.
		var t := on.frame()
		for i in 26:
			var a := i * 2.4
			var u := sqrt((i + 0.5) / 26.0)
			out.append(VoxelShape.cube(t * Vector3(cos(a) * u * s * 2.6, s * (0.55 - 0.45 * u), sin(a) * u * s * 2.6), s * (0.95 - 0.3 * u) * left, cols[i % cols.size()], 0.0, 1.0, sheen))
		return
	var p := on.part
	var t := p.global_transform.orthonormalized()
	var at := t.affine_inverse() * on.at()
	var half := p.half_ext
	var span := minf(half.y * 0.9, s * 2.2)
	var mid := clampf(at.y, -half.y + span, half.y - span)
	var face := atan2(at.z, at.x)
	var wide := 0.0
	if c.kind == "leg":       # (round his boot and the hem of his robe with it: that is what he drags)
		mid = -half.y + span * 0.7
		wide = float(cfg.boot_m) * minf(1.0, k + 0.3)
	for j in 6:
		var y := mid + lerpf(-span, span, j / 5.0)
		for i in 10:
			var a := TAU * i / 10.0 + j * 0.3
			var id := j * 10 + i
			var front := 0.5 + 0.5 * cos(a - face)
			var crack: bool = c.baked and (id * 7) % 5 == 0
			if crack:
				continue
			var fat := s * (0.55 + 0.6 * front * (1.0 - absf(j - 2.5) / 3.5))
			var sag := 0.0 if c.baked else 0.05 * minf(1.0, float(c.t) * 0.5) * rnd(id, 4)
			out.append(VoxelShape.cube(t * Vector3(cos(a) * (half.x + wide * front_wide(j) + fat * 0.3), y, sin(a) * (half.z + wide * front_wide(j) + fat * 0.3)) - UP * sag, fat * left * (0.95 + 0.25 * rnd(id, 5)), cols[id % cols.size()], 0.0, 1.0, sheen))


static func front_wide(j: int) -> float: return 1.0 - 0.17 * j


## A watchman: a skirt that touches the next one's, a chest, a round head with two thumb holes for eyes, arms linked at the shoulder. He grows
## out of the floor, sways a little, and the one that was struck bends back and swings his arm.
func _clay(out: Array, s: Dictionary) -> void:
	var up := clampf(age * 3.0 - int(s.n) * 0.08, 0.0, 1.0)
	s.dent = maxf(0.0, float(s.dent) - 0.03)
	var hit := float(s.dent)
	var way := flat_aim()
	var side := way.cross(UP).normalized()
	var foot: Vector3 = s.at
	var c := float(s.tall) / 11.0
	var sway := 0.02 * sin(age * 1.6 + int(s.n) * 1.9)
	var put := func(x: float, row: float, z: float, id: int, size := 1.12) -> void:
		var h := row / 11.0
		var lean := -way * 0.16 * hit * h + side * sway * h * 3.0
		out.append(VoxelShape.cube(foot + side * x + way * z + lean + UP * (row + 0.5) * c * up, c * size, CLAY[absi(id) % 4], 0.0, 1.0, 0.55))
	for j in 9:
		# (skirt, waist, chest, shoulders)
		var half: float = float(s.wide) * [0.5, 0.48, 0.44, 0.37, 0.33, 0.37, 0.42, 0.44, 0.3][j]
		var deep: float = [0.2, 0.19, 0.18, 0.16, 0.14, 0.16, 0.17, 0.15, 0.12][j]
		var n := maxi(2, roundi(2.0 * half / c))
		for i in n + 1:
			var x := lerpf(-half, half, i / float(n))
			var z := deep * sqrt(maxf(0.0, 1.0 - pow(x / (half + 0.05), 2.0)))
			for f: float in [-1.0, 1.0]:
				put.call(x, float(j), z * f, j * 13 + i * 5 + int(s.n) * 7)
	for j in 3:            # the head
		var r: float = [0.13, 0.17, 0.12][j]
		for i in 9:
			var a := TAU * i / 9.0
			if j == 1 and (i == 1 or i == 3):
				continue       # (his eyes: two holes, on the side the foe is)
			put.call(cos(a) * r, 8.4 + j, sin(a) * r, j * 7 + i + int(s.n), 0.98)
		put.call(0.0, 8.4 + j, 0.0, 3 if j == 1 else j, 1.0)
	for k: float in [-1.0, 1.0]:
		var swing := hit if k > 0.0 else 0.0
		for i in 5:         # an arm over the next one's shoulder, or up and over when he throws
			var u := i / 4.0
			var at := Vector3(k * (0.2 + 0.26 * u * (1.0 - 0.6 * swing)), 7.6 + (0.9 * sin(u * PI) + swing * 3.6 * u), 0.1 + 0.5 * swing * u * (1.0 - hit))
			put.call(at.x, at.y, at.z, i + int(s.n) * 3 + (0 if k > 0.0 else 9), 1.2)


## A squat clay pot on its side, mouth up to the foe; it swells before it throws.
func _mortar(out: Array) -> void:
	var swell := clampf(1.0 - (float(mortar.next) - age) / 0.4, 0.0, 1.0)
	var up := clampf(age * 3.0, 0.0, 1.0)
	var way := flat_aim()
	var f := foe()
	if f != null:
		way = (f.torso.global_position - (mortar.at as Vector3)).slide(UP).normalized()
	var axis := (UP * 1.5 + way).normalized()
	var side := axis.cross(way.cross(UP)).normalized()
	var other := axis.cross(side)
	for j in 8:
		var u := j / 7.0
		var r := (0.22 + 0.22 * sin(u * PI * 0.75) + 0.05 * swell * sin(u * PI)) * up
		for i in 11:
			var a := TAU * i / 11.0 + j * 0.3
			out.append(VoxelShape.cube(mortar.at + axis * (0.1 + 0.95 * u * up) + (side * cos(a) + other * sin(a)) * r, 0.2, WET[(i + j) % 4], 0.0, 1.0, 0.7))


func _exit_tree() -> void:
	for c: Dictionary in casts_.duplicate():
		var on: Lodged = c.on
		casts_.erase(c)
		if is_instance_valid(on.part):
			on.part.mass = maxf(0.05, on.part.mass - float(c.kg))
		if is_instance_valid(on.f) and on.f.has_meta(&"caked_leg"):
			on.f.remove_meta(&"caked_leg")
		if c.has("pen") and is_instance_valid(c.pen):
			c.pen.arm_load = 0.0
			c.pen.trial_tremor = 0.0
	super()

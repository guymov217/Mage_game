extends RefCounted
## WHO CRASHES THROUGH A THING IS HURT WHERE HE HIT IT (Guy, 31 Dec, CLAUDE.md). A wizard (or a creature) thrown into a wall, a
## piece of furniture or any other prop takes a wound at every part of him that truly met it:
##   where    the solver's own contacts of his flight (`feel`), each kept on the part it is on, with the speed that very spot of
##            him had INTO the face a step before. Nothing is ever placed on him by a guess; a part that met nothing has nothing.
##   when     the three places where a throw meets a thing (Knockback: a wall slam, `_meet_furniture`, `_strike_props`) call the
##            one `crash`. A hand comes before the shoulder: what met the thing up to lead_s before that and window_s after it
##            (the boards he is going through included) belongs to the same crash. A foot in a piece of furniture
##            that waits for the man behind it (party.furniture_wait_s) is remembered as long as the piece waits. One thing is one crash a flight,
##            and a part that meets two things pays for the harder of them, once.
##   how much by that speed and by what it is (knockback.crash "matter"): glass scratches, wood bruises and leaves slivers,
##            stone and metal crater. The robe tears first (from tear_mps), then voxels go at that spot (from skin_mps), through
##            HitChips, as real pieces, onto flesh and bone. It never takes a part off and breaks no limb's bone (nosever, bone_safe).
##   the bill the crash and the floor after it are one fall: `budget` is what the plain landing blow of a man that fast takes
##            (Social.landing_blow on trunk and head); the crash spends at most crash_share of it (one wound at most wound_share of
##            that, so that every part has its own), the floor what is left
##            (`floor_share`), never less than floor_least.
## Gameplay: runs where Knockback runs (the host, or offline); a guest gets the voxels with the host's pose (DuelPose) and the
## torn robe, the bits and the slivers by the "crash" cue (DuelWorld, `receive`).
## Off in ranked play until its balance is decided (knockback.crash "ranked"). No RNG: parts in f.parts order, strongest first.

## A wound was given (DuelWorld sends it to the guests, who draw it by `receive`).
const PartySmash := preload("res://scripts/duel/party_smash.gd")

signal wounded(slot: int, part: int, on: Vector3, n: Vector3, kind: String, over: float, tear: float)

var log: Array = []   # the wounds given, the last 64 (tests): {f, part, on (its own frame), at, n, speed, kind, thing, J, dmg, took, opened, severed}


static func live() -> bool:
	var cfg: Dictionary = Tuning.value("knockback.crash")
	if not cfg.on:
		return false
	var m := DuelMatch.current
	return cfg.ranked or not (Knockback.ranked or (is_instance_valid(m) and bool(m.opts.get("ranked", false))))


## What a thing is made of, for him who flies into it ("": soft, it does nothing to him).
## `smash`: at the speed of an aimed throw of the social rooms the academy's ward bruises him too (elsewhere it is soft).
static func matter_of(thing: Object, smash := false) -> String:
	if smash and thing is AcademyWard:
		return "ward"
	if not is_instance_valid(thing) or not thing is StaticBody3D:
		return ""
	if thing is Breakable:
		return String((Tuning.value("knockback.crash").of as Dictionary).get((thing as Breakable).kind, "stone"))
	return String(thing.get_meta("matter", "stone")) if not thing is AcademyWard else ""   # (a market bell: "metal", ArenaRelics.place)


## Every step of a flight: which spot of him is on what, and how fast it went in. `fl` is his flight's own record.
func feel(f: Fighter, fl: Dictionary, dt: float) -> void:
	if not live():
		return
	var cfg: Dictionary = Tuning.value("knockback.crash")
	var met: Dictionary = fl.get_or_add("met", {})          # his part -> the hardest contact of the last lead_s
	var was: Dictionary = fl.get_or_add("was", {})          # body -> its velocity a step ago, before the solver stopped it
	var open: Dictionary = fl.get("crash", {})
	for q: Variant in met.keys():
		met[q].age += dt
		if not is_instance_valid(q) or open.is_empty() and met[q].age > (float(cfg.lead_s) if not met[q].waits else Tuning.f("party.furniture_touch_s") + Tuning.f("party.furniture_wait_s")):
			met.erase(q)
	var paid: Dictionary = fl.get("paid", {})               # his part -> the hardest it has a wound for on this flight
	for body: VoxelPart in f.parts:
		if not is_instance_valid(body) or body.severed or body.missing or not body.is_inside_tree():
			continue
		var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
		if state == null:
			continue
		var v: Array = was.get(body, [state.linear_velocity, state.angular_velocity])
		for i in state.get_contact_count():
			var other := state.get_contact_collider_object(i) as CollisionObject3D
			if not is_instance_valid(other):
				continue
			var kind := ""
			if other.collision_layer & VoxelPart.LAYER_WORLD:
				kind = matter_of(other, fl.has("smash"))
			elif not open.is_empty() and other.collision_layer & Breakable.LAYER_RUBBLE:
				kind = open.kind                 # (the boards of what he is going through)
			if kind == "" or (open.is_empty() and fl.get("crashed", {}).has(other.get_instance_id())):
				continue                         # (what he has paid for already is paid for)
			var at := state.get_contact_local_position(i)
			var n := state.get_contact_local_normal(i).normalized()
			if n.y > 0.7 and at.y - f.ground_level < float(cfg.floor_m) * f.S:
				continue                         # (the floor: that is the landing's)
			var own: Vector3 = v[0] + (v[1] as Vector3).cross(at - state.transform.origin - state.center_of_mass)
			var speed := minf(-own.dot(n), float(cfg.max_mps))   # (his own speed: a board the break throws at him is the wreck's)
			if speed < float(cfg.tear_mps):
				continue
			var shape := state.get_contact_local_shape(i)
			if shape >= PhysicsServer3D.body_get_shape_count(body.get_rid()):
				continue                         # (a wound changed his shapes since the solver looked)
			var host := body.host_part(shape)
			if not is_instance_valid(host) or host.fighter != f or host.severed or host.missing or (paid.has(host) and speed < float(paid[host]) + float(cfg.again_mps)):
				continue
			if not met.has(host) or speed > float(met[host].speed):
				met[host] = {"speed": speed, "kind": kind, "thing": other.get_instance_id(), "age": 0.0, "waits": (other as Node).is_in_group(&"party_furniture"),
					"at": host.global_transform.affine_inverse() * at, "n": (host.global_basis.inverse() * n).normalized()}
		was[body] = [state.linear_velocity, state.angular_velocity]


## He has flown into `thing` at the spot `at` (the one door for walls, furniture and props). `came`: how fast he flew.
func crash(f: Fighter, fl: Dictionary, thing: Object, at: Vector3, came: float) -> void:
	var kind := matter_of(thing, fl.has("smash"))
	if kind == "" or not live() or not f.alive or f.untouchable:
		return
	# (A tile he comes down on is the landing's. Not a table: over its edge the ground under him is its own top.)
	if at.y - f.ground_level < Tuning.value("knockback.crash").floor_m * f.S and not (thing as Node).is_in_group(&"party_furniture"):
		return
	var known: Dictionary = fl.get_or_add("crashed", {})
	if known.has(thing.get_instance_id()):
		return
	known[thing.get_instance_id()] = true
	fl.budget = maxf(float(fl.get("budget", 0.0)), full_bill(PartySmash.charged(fl, came)))
	if fl.has("crash"):   # (the next stone of the same wall)
		return
	fl.crash = {"kind": kind, "t": float(Tuning.value("knockback.crash").window_s)}


## Every step after `feel`: the open crash gives its wounds, the hardest first, one every second step (a wound opens voxels and
## cloth: never two of them in one drawn frame). A smash's are larger: one every fourth step, the robe over it two steps later, so
## that flesh, robe and the next stone of the wall (PartySmash.settle) never fall on one drawn frame either
## (nor his first wound on the step in which the thing itself bursts).
func step(f: Fighter, fl: Dictionary, dt: float) -> void:
	if not fl.has("crash"):
		return
	var c: Dictionary = fl.crash
	c.t = float(c.t) - dt
	c.n = int(c.get("n", -1)) + 1
	c.rest = int(c.n) % (4 if fl.has("smash") else 2) != (1 if fl.has("smash") else 0)
	if c.rest:
		return
	var best: VoxelPart = null
	for q: Variant in f.parts:
		if fl.met.has(q) and (best == null or fl.met[q].speed > fl.met[best].speed):
			best = q
	if best != null and f.alive:
		_wound(f, best, fl.met[best], fl)
		fl.met.erase(best)
	elif float(c.t) <= 0.0:
		fl.erase("crash")
		if f.torso.global_position.y - f.ground_level > 0.8 * f.S:
			fl.peak = Knockback.com_velocity(f).length()   # (what the floor is owed is what he falls from here)


## What the landing blow of a man this fast takes in all, trunk and head (Knockback._land), N s.
static func full_bill(mps: float) -> float:
	return Social.landing_blow(mps) * (1.0 + Knockback.HEAD_SHARE)


## What of the landing blow the floor still takes after the crash.
static func floor_share(fl: Dictionary) -> float:
	if not fl.has("spent"):
		return 1.0
	return clampf(1.0 - float(fl.spent) / maxf(0.001, float(fl.budget)), float(Tuning.value("knockback.crash").floor_least), 1.0)


## How much of the man is behind this part: all behind the trunk, least behind a hand.
static func weight(f: Fighter, part: VoxelPart) -> float:
	return clampf(sqrt(part.mass / maxf(0.001, f.torso.mass)), float(Tuning.value("knockback.crash").limb_least), 1.0)


func _wound(f: Fighter, part: VoxelPart, e: Dictionary, fl: Dictionary) -> void:
	var cfg: Dictionary = Tuning.value("knockback.crash")
	var m: Dictionary = cfg.matter[e.kind]
	# (A part that met something twice on one flight pays for the harder one, once: the second time only what is over the first.)
	var had: Dictionary = fl.get_or_add("paid", {})
	var over := maxf(0.0, float(e.speed) - maxf(float(m.skin_mps), float(had.get(part, 0.0))))
	had[part] = float(e.speed)
	var k := weight(f, part)
	if PartySmash.spent(f, part) if fl.has("smash") or fl.has("heave") else part.function() < float(cfg.legs_least) and (String(part.part_name).begins_with("shin") or String(part.part_name).begins_with("thigh")):
		over = 0.0   # (a leg already this bad is only torn cloth: no number of throws leaves him lying for good)
	var J := float(m.J_per_mps) * over * k
	var purse := float(fl.budget) * float(cfg.crash_share)
	var left := maxf(0.0, minf(purse * float(cfg.wound_share), purse - float(fl.get("spent", 0.0))))
	var paid := 1.0 if J <= left else left / J
	J *= paid
	paid = maxf(paid, float(cfg.mark_least))   # (the bill is of hit points; the mark stays, smaller)
	fl.spent = float(fl.get("spent", 0.0)) + J
	# (An aimed throw of the social rooms smashes: the same bill, a bigger mark and more of the robe gone. party.smash)
	var bigger := PartySmash.wound_k(fl)
	var at: Vector3 = part.global_transform * (e.at as Vector3)
	var dir: Vector3 = (part.global_basis * (e.n as Vector3)).normalized()   # (the thing's face pushes into him)
	var h := {"impulse": J, "type": "blunt", "hardness": float(m.hardness), "sharpness": 0.0, "point": at, "dir": dir, "axis": dir,
		"nosever": true, "bone_safe": true, "tear": minf(20.0, (float(m.tear_cells[0]) + float(m.tear_cells[1]) * maxf(0.0, float(e.speed) - float(cfg.tear_mps)) * paid) * bigger.y * float(fl.get("tear_k", 1.0))),
		"chip": {"school": "", "kind": "crash", "shape": fl.get("shape", m.shape), "vox": mini(roundi(float(m.vox_per_mps) * float(fl.get("vox_k", 1.0)) * over * maxf(k, float(cfg.limb_vox_least)) * paid * bigger.x), roundi(float(cfg.part_share) * bigger.z * part.fx.size())), "piece_most": int(fl.get("piece_most", 0))}}
	if part == f.head and f is Fighter and f.get_parent() is Wizard:   # (a scrape: HitChips.graze. A throw's is on the throw's bill: `mark`)
		h["graze"] = roundi(float(Tuning.value("party.smash").toll.head_share) * part.fx.size())
	var kept := PartySmash.mark(f, part, h) if fl.has("smash") else PartySmash.mark(f)
	HitChips.before(f, part, h)
	var robed := ClothLayer.whole_at(part, h)
	var res := f.apply_hit(part, h)
	if over <= 0.0 or (robed and ClothLayer.took_whole(part, h, res)):
		h.chip.through = 0.0   # (the robe took it)
	HitChips.after(f, part, h, res)
	if fl.has("smash"):   # (however deep in his back: a throw into a thing never takes his legs from him for good)
		PartySmash.spare(f, kept)
	else:
		f.cord_legs = kept[0].x
		f.cord_arms = kept[0].y
	# (A smash's wound is large: the robe over it opens 1/60 s later, not in the step that opened the flesh.)
	var entry := {}
	if fl.has("smash") and f.is_inside_tree():
		_robe(f.get_tree(), f.get_instance_id(), part.get_instance_id(), res, entry)
	else:
		ClothLayer.after_chips(f, part, res)
	var took := 0
	var most := 0     # (and the largest single piece of it)
	for r: Dictionary in res.get("removed", []):
		took += (r.get("indices", []) as Array).size()
		most = maxi(most, (r.get("indices", []) as Array).size())
	entry.merge({"f": f, "part": String(part.part_name), "on": e.at, "at": at, "n": dir, "speed": e.speed, "kind": e.kind, "thing": e.thing, "J": J, "dmg": float(res.get("dmg", 0.0)),
		"took": took, "most": most, "opened": int((res.get("cloth", {}) as Dictionary).get("opened", 0)), "severed": (res.get("severed", []) as Array).size()})
	log.append(entry)
	if log.size() > 64:
		log.pop_front()
	_show(at, dir, m, over)
	_stick(f, part, at, dir, m, over)
	wounded.emit(int(f.slot), f.parts.find(part), e.at, e.n, String(e.kind), over, float(h.tear))


## (By their numbers: the round may end in between.)
static func _robe(tree: SceneTree, who: int, where: int, res: Dictionary, entry: Dictionary) -> void:
	await tree.physics_frame
	await tree.physics_frame
	var f := instance_from_id(who) as Fighter
	var part := instance_from_id(where) as VoxelPart
	if f != null and part != null and not part.severed and not part.missing:
		ClothLayer.after_chips(f, part, res)
		entry.opened = int((res.get("cloth", {}) as Dictionary).get("opened", 0))


## A guest is told of a wound the host gave (the voxels come with the host's pose): the robe tears there, the thing's bits
## fly, the slivers stay. No harm and no hit is worked out here.
static func receive(f: Fighter, part_i: int, on: Vector3, n: Vector3, kind: String, over: float, tear: float) -> void:
	if not is_instance_valid(f) or part_i < 0 or part_i >= f.parts.size():
		return
	var part: VoxelPart = f.parts[part_i]
	if not is_instance_valid(part) or part.severed or part.missing:
		return
	ClothLayer.tear(f, part, on, n, tear)
	var m: Dictionary = Tuning.value("knockback.crash").matter[kind]
	var at := part.global_transform * on
	var dir := (part.global_basis * n).normalized()
	_show(at, dir, m, over)
	_stick(f, part, at, dir, m, over)


## The thing's own bits fly from the spot (its chips' colour): drawing only.
static func _show(at: Vector3, dir: Vector3, m: Dictionary, over: float) -> void:
	var fx := Fx.current
	if over <= 0.0 or not is_instance_valid(fx) or fx.headless:
		return
	fx.burst("debris", at, roundi(float(m.bits) * minf(1.0, over / 4.0)), dir, 0.7, Color(String(m.bit_rgb)))


## Slivers of the wood he went through stay in the wound, points out, to the end of the round: drawing only (no body, no
## harm), a few a wound and never more than a man can wear, and none in his head (they stood on it as horns). Their lean comes from their number: no RNG.
static func _stick(f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3, m: Dictionary, over: float) -> void:
	if not m.has("slivers") or over < 0.8 or part == f.head or DisplayServer.get_name() == "headless":
		return
	var worn := int(f.get_meta(&"slivers", 0))
	var n := mini(int(m.slivers), int(m.slivers_most) - worn)
	if n <= 0:
		return
	f.set_meta(&"slivers", worn + n)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(String(m.bit_rgb))
	wood.roughness = 0.9
	var u := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := dir.cross(u)
	for i in n:
		var turn := (worn + i) * 2.399   # (the golden angle: never two side by side)
		var out_ := (u * cos(turn) + w * sin(turn))
		var way := (-dir + out_ * 0.55).normalized()
		var long := (0.07 + 0.022 * ((worn + i) % 3)) * f.S
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.012, 0.018, long) * Vector3(f.S, f.S, 1.0)
		mesh.material = wood
		var s := MeshInstance3D.new()
		s.mesh = mesh
		part.add_child(s)
		s.global_transform = Transform3D(Basis.looking_at(way, u), at + out_ * 0.03 * f.S + way * long * 0.25)


## A creature in flight (CreatureReact): the same wounds, by the first thing it flies into hard enough.
func beast(c: Fighter, fl: Dictionary, dt: float) -> void:
	if not live():
		return
	feel(c, fl, dt)
	if not fl.has("crash"):
		for q: Variant in fl.met:
			var thing := instance_from_id(fl.met[q].thing)
			if float(fl.met[q].speed) >= Tuning.f("party.furniture_min_mps") and is_instance_valid(thing) and not fl.get("crashed", {}).has(fl.met[q].thing):
				crash(c, fl, thing, (q as VoxelPart).global_transform * (fl.met[q].at as Vector3), fl.met[q].speed)
				break
	step(c, fl, dt)

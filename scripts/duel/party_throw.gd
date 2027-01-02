extends RefCounted
## Social rooms only. The referee reads normal player aim when the grip
## expires. No client chooses a victim, a force or a collision point.
const Rules := preload("res://scripts/duel/party_rules.gd")
const Smash := preload("res://scripts/duel/party_smash.gd")
const FURNITURE := &"party_furniture"


static func eligible(m: DuelMatch, slot: int, f: Fighter) -> bool:
	if not is_instance_valid(m) or not Rules._authority(m) or m.decided or m.phase not in ["fight", "final_test"] \
			or m.opts.get("cup", false) or m.opts.get("teams", false) or m.opts.get("coop", false) \
			or not is_instance_valid(m.court) or m.court.rules.over or not is_instance_valid(f) \
			or slot == f.slot or slot < 0 or slot >= m.cams.size() or not is_instance_valid(m.cams[slot]) \
			or m.is_out(slot) or m.is_out(f.slot) or m.wizard(f.slot).f != f:
		return false
	return f.alive and not f.untouchable and m.wizard(slot).f.alive and not Rules.shielded(m, f.slot)


static func source(ev: HitEvent, f: Fighter) -> int:
	if ev.spell_name != "bolt" or ev.school != "telekinesis" or ev.radius_m > 0.0 \
			or ev.has_meta(&"mix") or ev.has_meta(&"fixed_throw") or f.state != "stand" \
			or not eligible(DuelMatch.current, ev.caster_id, f) \
			or load("res://scripts/duel/bot/bot_throw.gd").spares(DuelMatch.current, ev.caster_id, f):
		return -1
	return ev.caster_id


static func aimed(m: DuelMatch, slot: int, strength: float) -> Vector3:
	# A little clearance over the floor for the default downward view.
	# A high aim makes a lob. The normal per-wizard speed cap still applies.
	var look: Vector3 = m.cams[slot].look_dir()
	var lift := clampf(look.y + 0.25, -0.22, 0.58)
	var speed := Smash.speed(strength) if Smash.on() else clampf(4.0 + 0.5 * strength, 4.6, 7.0)
	return (Rules.facing(m, slot) + Vector3.UP * lift).normalized() * speed


## Contact normals from the solver distinguish a masonry hit from a skid,
## a brush along a wall, or the loss of velocity when a prop splinters.
## `furniture`: only the social courts' marked breakables, met on any face
## (a table's lip or its top too). They stand on the floor by themselves, so
## the masonry's seam test has nothing to tell apart there. `dead`: a man
## already out, for the live landing.
static func contact(f: Fighter, incoming: Vector3, wall_only: CollisionObject3D = null, min_speed := 2.4, furniture := false, dead := false) -> Dictionary:
	if not is_instance_valid(f) or f.alive == dead or f.untouchable or not incoming.is_finite() or not is_finite(min_speed):
		return {}
	min_speed = maxf(min_speed, 0.0001)
	if incoming.length_squared() < min_speed * min_speed:
		return {}
	# A hand or shin can stop a throw before the torso ever touches the
	# stone. If several parts touch this tick, keep one real contact pair
	# from the strongest normal impulse, including the shell's host.
	var best := {}
	var strongest := -1.0
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.severed or part.missing or not part.is_inside_tree():
			continue
		var state := PhysicsServer3D.body_get_direct_state(part.get_rid())
		if state == null:
			continue
		for i in state.get_contact_count():
			var wall := state.get_contact_collider_object(i)
			if not is_instance_valid(wall) or wall.is_queued_for_deletion():
				continue
			if wall_only != null:
				if wall != wall_only or not (wall_only.collision_layer & (VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)):
					continue
			elif not wall is StaticBody3D or not (wall.collision_layer & VoxelPart.LAYER_WORLD):
				continue
			if furniture and (not wall.is_in_group(FURNITURE) or (wall as Breakable).broken):
				continue
			# A hand or shin scraping a floor tile can meet the tile's thin
			# vertical edge. Keep the physical collision but do not count a
			# floor seam at sole height as a second wall impact.
			var surface := state.get_contact_collider_position(i)
			var normal := state.get_contact_local_normal(i).normalized()
			var speed := -incoming.dot(normal)
			if speed < min_speed or (not furniture and not _upright(part, wall, surface, normal)):
				continue
			# A neighbouring limb may have taken the solver impulse first.
			var stopped := state.linear_velocity.dot(normal) > -0.45 * speed
			var impulse := absf(state.get_contact_impulse(i).dot(normal))
			if not stopped and impulse <= 0.01:
				continue
			# Of a table's lip and its face, the squarest contact tells how he came.
			var weight := speed * bearing(f, wall, incoming) if furniture else impulse
			if weight <= strongest:
				continue
			var host := part.host_part(state.get_contact_local_shape(i))
			if not is_instance_valid(host) or host.fighter != f or host.severed or host.missing:
				continue
			strongest = weight
			best = {"part":host, "wall":wall, "body_at":state.get_contact_local_position(i),
				"at":surface, "normal":normal, "speed":minf(speed, 12.0)}
	return best


## Ground height changes during a throw. Verify that this collider actually
## rises above the contact instead of relying on foot height, and above what
## lies in front of it: a limb pressed a few centimetres into the floor meets
## the hidden edge of the next tile, which rises no higher than its neighbour.
static func _upright(part: VoxelPart, wall: CollisionObject3D, surface: Vector3, normal: Vector3) -> bool:
	if absf(normal.y) > 0.5:
		return false
	var space := part.get_world_3d().direct_space_state
	var out := normal.slide(Vector3.UP).normalized()
	var front := surface + out * 0.05
	var down := PhysicsRayQueryParameters3D.create(front + Vector3.UP * 0.15, front, wall.collision_layer | VoxelPart.LAYER_WORLD)
	var ground := space.intersect_ray(down)
	var test := surface + Vector3.UP * 0.032
	if not ground.is_empty() and ground.collider != wall:
		test.y = (ground.position as Vector3).y + 0.032
	var across := out * 0.09
	var ray := PhysicsRayQueryParameters3D.create(test + across, test - across, wall.collision_layer)
	return space.intersect_ray(ray).get("collider") == wall


## How much of him is behind a contact with `prop`: all of it where the line his middle flies on goes into the thing,
## whichever limb of a tumbling man is there first, and less the further that line passes beside it: a trailing heel
## that clips a corner brings only itself.
static func bearing(f: Fighter, prop: Node3D, incoming: Vector3) -> float:
	var way := Vector3(incoming.x, 0, incoming.z)
	if way.length() < 0.1:
		return 1.0
	var side := way.normalized().cross(Vector3.UP)
	var wide := _timber(prop, side)
	if wide.x > wide.y:
		return 1.0
	var at := Knockback.com(f).dot(side)
	var c := Tuning.arr("party.furniture_clip")
	return lerpf(1.0, float(c[2]), smoothstep(float(c[0]), float(c[1]), maxf(wide.x - at, at - wide.y)))


## From where to where a piece's timber reaches along `axis` (the crockery's hulls are none of it).
static func _timber(prop: Node3D, axis: Vector3) -> Vector2:
	var span := Vector2(INF, -INF)
	for cs: Node in prop.get_children():
		if cs is CollisionShape3D and (cs as CollisionShape3D).shape is BoxShape3D:
			var half: Vector3 = ((cs as CollisionShape3D).shape as BoxShape3D).size * 0.5
			var b := (cs as CollisionShape3D).global_basis
			var mid := (cs as CollisionShape3D).global_position.dot(axis)
			var r := absf(b.x.dot(axis)) * half.x + absf(b.y.dot(axis)) * half.y + absf(b.z.dot(axis)) * half.z
			span = Vector2(minf(span.x, mid - r), maxf(span.y, mid + r))
	return span


## Only a foot or a hand has met it so far (the awning over a stall, a table's lip): the man himself is still before it and
## flies into it.
static func still_coming(f: Fighter, prop: Node3D, incoming: Vector3) -> bool:
	var way := Vector3(incoming.x, 0, incoming.z).normalized()
	var deep := _timber(prop, way)   # (its awning reaches out over him: as far as the middle of it he is still before it)
	return Knockback.com_velocity(f).dot(way) > Tuning.f("party.furniture_min_mps") and bearing(f, prop, incoming) > 0.9 \
		and Knockback.com(f).dot(way) < (deep.x + deep.y) * 0.5


## A thrown wizard meets a table or a cabinet. The blow is the speed he went
## INTO the face with, at the solver's own point: a brush along it is none.
## A shin on the edge comes a step or two before the man: a first touch that
## does not break it is held for `party.furniture_touch_s`, and as long as
## the man himself is still on his way into it (furniture_wait_s at most),
## and the squarest one is the blow. One blow a flight for each piece.
## `known`: this flight's register, prop id -> true (struck) or its open touch.
## Returns the contact with "J" and "smashed" once it is struck, else {}.
static func meet_furniture(f: Fighter, incoming: Vector3, known: Dictionary, dt: float) -> Dictionary:
	var m := DuelMatch.current
	if is_instance_valid(m) and is_instance_valid(m.court) and m.court.is_ancestor_of(f) and Rules.shielded(m, f.slot):
		return {}
	var hit := contact(f, incoming, null, Tuning.f("party.furniture_min_mps"), true)
	if not hit.is_empty():
		var id: int = (hit.wall as Object).get_instance_id()
		# Down on its top or over its edge: the boards stop all of him, not only his fall. (Along a side he glances off.)
		if (hit.normal as Vector3).y > 0.3:
			hit.speed = minf(incoming.length(), 12.0)
		hit.J = Tuning.f("knockback.impact_J_k") * Knockback.body_mass(f) * float(hit.speed) * bearing(f, hit.wall, incoming)
		hit.incoming = incoming
		var open: Variant = known.get(id)
		if open == null:
			hit.t = Tuning.f("party.furniture_touch_s")
			known[id] = hit
		elif open is Dictionary and float(hit.J) > float(open.J):
			hit.t = open.t
			known[id] = hit
	for id: Variant in known:
		if not known[id] is Dictionary:
			continue
		var blow: Dictionary = known[id]
		blow.t = float(blow.t) - dt
		var prop: Breakable = blow.wall if is_instance_valid(blow.wall) else null
		if prop == null or prop.broken:
			known[id] = true
			return {}
		var soft := float(blow.J) * float(blow.J) * Breakable.DAMAGE_K < prop.hp
		if soft and (float(blow.t) > 0.0 or (float(blow.t) > -Tuning.f("party.furniture_wait_s") and still_coming(f, prop, blow.incoming))):
			continue
		known[id] = true
		prop.struck(blow.at, blow.J, (blow.incoming as Vector3).normalized())
		blow.smashed = prop.broken
		return blow
	return {}


## A piece of furniture he is touching and has not yet struck: no wall till then.
static func open_touch(known: Dictionary) -> bool:
	return known.values().any(func(v): return v is Dictionary)


## The solver stopped him against a table that is no longer there. Give back
## what the wood did not take: all he had along the face, a share of what he
## had into it. Never more than he came with, so nothing pulls him anywhere.
static func carry_on(f: Fighter, incoming: Vector3, normal: Vector3, share: float) -> Vector3:
	var into := maxf(0.0, -incoming.dot(normal))
	var way := incoming + normal * into * (1.0 - share)
	var push := way - Knockback.com_velocity(f)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed:
			p.apply_central_impulse(push * p.mass)
	return way


## Apply the existing get-up assistance once, after landing. The motor
## still owns the rise. A wall touch in midair is not a landing.
## Down on the floor after a throw. Where party.fun lie_there is on he lies in what he broke for a moment, counted from here
## and not from the throw; `gone`: how long he has been helpless already, for the one cap on all of it (party.lie_there).
static func recover(f: Fighter, gone := 0.0, smash := false) -> bool:
	if not f.alive or f.limp or f.state != "down" or not f.can_stand() or is_instance_valid(f.grabbed_by):
		return false
	if f.torso.global_position.y - f.ground_level > Tuning.f("court.practice_landed_m") * f.S \
			or absf(f.torso.linear_velocity.y) > Tuning.f("court.practice_landed_mps"):
		return false
	f.help_up()
	if Rules.gag("lie_there"):
		var lie: Array = Smash.cfg().lie_s if smash else Tuning.arr("party.lie_there")   # (a longer way to fall: never longer on the floor)
		f.down_timer = clampf(float(lie[1]) - gone, Tuning.f("court.practice_rest_s"), float(lie[0]))
	else:
		f.down_timer = minf(f.down_timer, Tuning.f("court.practice_rest_s"))
	return true


static func rebound(f: Fighter, normal: Vector3, speed: float) -> void:
	var away := Vector3(normal.x, 0.0, normal.z).normalized()
	# One soft recoil. Do not restart the fall timer or apply another hit.
	var dv := clampf(speed * 0.27, 0.6, 1.65) - Knockback.com_velocity(f).dot(away)
	if dv > 0.0:
		var push := Knockback._cap(f, away * minf(dv, 2.2))
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed:
				p.apply_central_impulse(push * p.mass)
	var m := DuelMatch.current
	if is_instance_valid(m) and is_instance_valid(m.wizard(f.slot)) and m.wizard(f.slot).f == f:
		var hat := m.wizard(f.slot).hat
		if is_instance_valid(hat) and not hat.flown:
			hat.fly()


static func show_slam(at: Vector3, normal: Vector3, speed: float) -> void:
	var fx := Fx.current
	if not is_instance_valid(fx) or fx.headless:
		return
	Sfx.play("thud", at, clampf(speed / 6.0, 0.5, 1.0))
	fx.burst("dust", at, 9, normal, 0.5, Color("d6cbb8"))
	fx.burst("debris", at, 8, normal, 0.6, Color("d2b086"))


## The stone met his head or his shoulders: that, and nothing else, makes him see stars.
static func on_the_head(f: Fighter, hit: Dictionary) -> bool:
	var part := hit.get("part") as VoxelPart
	if not f.alive or not is_instance_valid(part) or not is_instance_valid(f.head) or f.head.severed or f.head.missing:
		return false
	return part == f.head or (String(part.part_name) in ["torso", "upperArmL", "upperArmR"] \
		and (hit.at as Vector3).distance_to(f.head.global_position) < Tuning.f("party.stars_reach_m") * f.S)


## His feet met the stone first, as they mostly do, and his head a moment after them (CrashWounds.feel has it on the stone, and fast).
static func head_follows(f: Fighter, fl: Dictionary) -> bool:
	if not fl.has("stone_t") or fl.has("stars") or float(fl.age) - float(fl.stone_t) > Tuning.f("party.stars_wait_s"):
		return false
	for q: Variant in fl.get("met", {}):
		if is_instance_valid(q) and fl.met[q].speed >= 2.4 and not fl.met[q].waits and fl.met[q].kind != "wood" and on_the_head(f, {"part": q, "at": (q as VoxelPart).to_global(fl.met[q].at)}):
			return true
	return false


static func show_stars(f: Fighter) -> void:
	var fx := Fx.current
	if not is_instance_valid(fx) or fx.headless or not is_instance_valid(f) or not is_instance_valid(f.head):
		return
	for n in fx.get_children():
		if n is Stars and n.f == f:
			n.age = 0.0      # (struck again: they go round anew)
			return
	var stars := Stars.new()
	stars.f = f
	fx.add_child(stars)


## Four little yellow five-pointed stars go round over his head, each a handful of voxels, turned to whoever looks, in the
## light of the room like all else. They follow his head wherever he flies or lies, and never block the wand.
class Stars extends Node3D:
	const N := 4
	const LIFE := 0.85
	static var _mesh: ArrayMesh
	var f: Fighter
	var age := 0.0

	static func mesh() -> ArrayMesh:
		if _mesh != null:
			return _mesh
		var ring := PackedVector2Array()
		for i in 10:
			ring.append(Vector2.UP.rotated(TAU * i / 10.0) * (6.4 if i % 2 == 0 else 2.9) * Vector2(1, -1))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var block := BoxMesh.new()
		block.size = Vector3(1.0, 1.0, 2.2) * 0.022
		for x in range(-6, 7):
			for y in range(-6, 7):
				if Geometry2D.is_point_in_polygon(Vector2(x, y), ring):
					st.append_from(block, 0, Transform3D(Basis(), Vector3(x, y, 0) * 0.022))
		_mesh = st.commit()
		var yellow := StandardMaterial3D.new()
		yellow.albedo_color = Color("ffd21f")
		yellow.roughness = 0.6
		yellow.emission_enabled = true      # (a little of its own, or a dark library swallows it)
		yellow.emission = Color("ffc414")
		yellow.emission_energy_multiplier = 0.45
		_mesh.surface_set_material(0, yellow)
		return _mesh

	func _ready() -> void:
		for i in N:
			var star := MeshInstance3D.new()
			star.mesh = mesh()
			star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(star)
		_process(0.0)

	func _process(dt: float) -> void:
		age += dt
		if age >= LIFE or not is_instance_valid(f) or not is_instance_valid(f.head) or not f.head.is_inside_tree():
			queue_free()
			return
		var size := clampf(f.grown, 0.8, 1.6)
		global_position = f.head.get_global_transform_interpolated().origin + Vector3.UP * 0.3 * size
		var lens := get_viewport().get_camera_3d()
		var out_ := smoothstep(0.0, 0.1, age) * (1.0 - smoothstep(LIFE - 0.15, LIFE, age))
		for i in N:
			var a := TAU * (float(i) / N + age * 1.25)
			var star := get_child(i) as Node3D
			star.position = Vector3(cos(a), 0.12 * sin(a * 2.0), sin(a)) * 0.36 * size * lerpf(0.5, 1.0, out_)
			var to_lens := lens.global_basis if is_instance_valid(lens) else Basis()
			star.global_basis = (to_lens * Basis(Vector3.BACK, sin(age * 9.0 + i) * 0.35)).scaled(Vector3.ONE * maxf(0.01, out_) * size)

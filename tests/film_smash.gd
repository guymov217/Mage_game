extends Node
## Films, stills and costs of things breaking (scripts/destruction/smash.gd). Not a suite: test_smash is.
##   -- --probe film_smash list                      the breakables of the seven social courts, by model
##   -- --probe film_smash reel table,crate weak,strong [close]   one after another in the real courtyard, as a duellist sees them
##   -- --probe film_smash sweep                     one of every breakable of the seven courts broken, and what of it is seen after (needs a display)
##   -- --probe film_smash lab table,crate [strong] [close]  the three strengths side by side on a bare floor (cheap: to look at)
##   -- --probe film_smash lie table|crate...   how each piece of it lies four seconds after a strong blow
##   -- --probe film_smash hang [courtyard,library]  (dry: with nothing drawn, for the times) one prop of each model in every two metres of the courts broken: does any bit come to rest in the air?
##   -- --probe film_smash cost 1|3|8                that many smashed within a second (frame times of the step and of the script)
const Kit := preload("res://tests/duel_c_kit.gd")
const Arenas := preload("res://scripts/duel/duel_arenas.gd")
## model, kind, solid, its middle, hit points (the map's own), turn, topples, where the blow lands (height)
const THINGS := {
	"table": ["lib_table", "wood", Vector3(1.0, 1.0, 2.8), "lib.cover_hp_mul", 0.25, false, 0.8],
	"bookcase": ["lib_bookcase", "wood", Vector3(2.4, 2.7, 0.6), "lib.cover_hp_mul", 0.45, false, 1.4],
	"column": ["ac_column", "marble", Vector3(0.64, 4.5, 0.64), "cover.column_hp_mul", 0.0, true, 1.2],
	"wall": ["ac_low_wall", "stone", Vector3(3.1, 0.92, 0.6), "cover.wall_hp_mul", 0.4, false, 0.6],
	"pot": ["env_urn", "clay", Vector3(0.6, 0.62, 0.6), "", 0.0, false, 0.45],
	"glass": ["ms_pane_glass_v0", "glass", Vector3(1.0, 1.0, 0.06), "", 0.4, false, 0.1],   # (drawn about its middle)
	"crate": ["hub_crate", "wood", Vector3(0.62, 0.62, 0.62), "", 0.5, false, 0.35],
	"barrel": ["hub_barrel", "wood", Vector3(0.68, 0.9, 0.68), "", 0.0, false, 0.5],
	"screen": ["ac_wood_screen", "wood", Vector3(2.4, 1.82, 0.16), "", 0.4, false, 1.1],
	"tea": ["", "wood", Vector3(1.45, 0.92, 0.86), "", 0.35, false, 0.8],         # (the social courts' own: PartyFurniture)
	"study": ["", "wood", Vector3(1.45, 2.0, 0.55), "", 0.35, false, 1.2],
	"brazier": ["hub_brazier", "stone", Vector3(0.7, 0.9, 0.7), "", 0.0, false, 0.5],
}
const FORCE := {"weak": 0.42, "middle": 1.02, "strong": 1.9}   # of the blow that just breaks it whole
const SPOT := Vector3(-4.8, 0, 3.7)
var lens: Camera3D
var _stand := Vector2(1.7, 6.4)
var match_: DuelMatch
var floor_: Node3D   # the lab's
var rate := 24.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if OS.has_environment("ORDAN_FILM_FPS"):
		rate = float(OS.get_environment("ORDAN_FILM_FPS"))
	var i := args.find("film_smash") + 1
	match args[i]:
		"list": _list.call_deferred()
		"reel": _reel.call_deferred(args[i + 1].split(","), args[i + 2].split(","), args.has("close"))
		"sweep": _sweep_maps.call_deferred()
		"lab": _lab.call_deferred(args[i + 1].split(","), args[i + 2] if args.size() > i + 2 and FORCE.has(args[i + 2]) else "", args.has("close"))
		"lie": _lie.call_deferred(args[i + 1] if args.size() > i + 1 else "table")
		"hang": _hang.call_deferred(args[i + 1].split(",") if args.size() > i + 1 else PackedStringArray(Arenas.SOCIAL))
		"cost": _cost.call_deferred(int(args[i + 1]))
		_: get_tree().quit(2)


func _list() -> void:
	for id: String in Arenas.SOCIAL:
		var c := Arenas.make(id)
		add_child(c)
		c.build(true)
		await get_tree().physics_frame
		var by := {}
		for b: Breakable in Breakable.all:
			var key := "%s %s%s%s" % ["masonry " + b.family if b.masonry else b.model, b.kind, "" if b.solid_rubble or b.masonry else " LOOKS-ONLY", " topples" if b.topples else ""]
			if not by.has(key):
				var t := Breakable.template(b.model) if b.model != "" else {}
				var lit: Array = t.get("litres", [])
				var box: AABB = b.whole_shape.shape.get_debug_mesh().get_aabb() if is_instance_valid(b.whole_shape) else AABB()
				by[key] = [0, b.hp_max, lit.size(), lit.reduce(func(a, x): return a + x, 0.0) if not lit.is_empty() else b.litres_total, box.size]
			by[key][0] += 1
		print("== ", id, " ", Breakable.all.size())
		for key: String in by:
			var r: Array = by[key]
			print("   %-44s n %4d  hp %6.0f  pieces %2d  litres %6.0f  solid %s" % [key, r[0], r[1], r[2], r[3], r[4]])
		c.queue_free()
		for k in 4:
			await get_tree().physics_frame
	get_tree().quit()


func _seen(c: Node3D) -> int:
	var m := c.get_node_or_null(^"SmashMatter")
	return m.made if m != null else 0


## Nothing may only vanish: every kind of prop leaves bodies or matter when it goes.
func _sweep_maps() -> void:
	get_viewport().disable_3d = true
	var bad := 0
	for id: String in Arenas.SOCIAL:
		var c := Arenas.make(id)
		add_child(c)
		c.build(false)
		for k in 8:
			await get_tree().physics_frame
		var done := {}
		for b: Breakable in Breakable.all.duplicate():
			var key := "%s %s" % ["masonry " + b.family if b.masonry else b.model if b.model != "" else String(b.name).rstrip("0123456789"), b.kind]
			if done.has(key) or b.broken or not is_instance_valid(b):
				continue
			done[key] = true
			var bodies := Breakable.pieces.size()
			var fallen := c.find_children("*", "RigidBody3D", true, false).size()
			var bits := _seen(c)
			b.struck(b.global_position + Vector3(0, 0.4, -0.2), maxf(60.0, sqrt(b.hp / Breakable.DAMAGE_K) * 1.3), Vector3(0.3, 0.0, 1.0).normalized())
			var was_broken := b.broken
			for k in 3:
				await get_tree().physics_frame
			var made := [Breakable.pieces.size() - bodies, c.find_children("*", "RigidBody3D", true, false).size() - fallen, _seen(c) - bits]
			var ok: bool = made.max() > 0
			bad += int(not ok)
			print("%s %-12s %-34s broken %s  bodies %d (%d)  matter %d" % ["ok  " if ok else "GONE", id, key, was_broken, made[0], made[1], made[2]])
		for n: Node in c.find_children("*", "Node3D", true, false):
			var script: Script = n.get_script()
			var path := script.resource_path if script != null else ""
			if path.ends_with("relic_view.gd"):
				var bits := _seen(c)
				n.change(1, 0)
				n.change(2, 1)
				var made := _seen(c) - bits
				bad += int(made <= 0)
				print("%s %-12s relic %-28s matter %d" % ["ok  " if made > 0 else "GONE", id, n.kind, made])
			elif path.ends_with("hanging_sign_art.gd"):
				var bits := _seen(c)
				n.show_pose(Transform3D(Basis(), Vector3(0, 1, 0)), false, false, true, Vector3.ZERO, 0.1, -1.0)
				var made := _seen(c) - bits
				bad += int(made <= 0)
				print("%s %-12s hanging sign %-21s matter %d" % ["ok  " if made > 0 else "GONE", id, "", made])
		c.queue_free()
		for k in 6:
			await get_tree().physics_frame
	print("SWEEP: %d only vanished" % bad)
	get_tree().quit()


func _lie(n: String) -> void:
	await _court(false)
	var from: Vector3 = match_.wizard(0).f.torso.global_position
	for k in 4:
		Breakable.Smash._went.clear()
		var b := thing(n, SPOT)
		b.pid = 700 + k
		await get_tree().physics_frame
		var d := (SPOT - from).slide(Vector3.UP).normalized()
		b.struck(b.global_position + Vector3.UP * float(THINGS[n][6]) - d * 0.3 + d.cross(Vector3.UP) * 0.15 * k, sqrt(b.hp_max / Breakable.DAMAGE_K) * 2.0, d)
		var got := Breakable.pieces.duplicate()
		var was := got.map(func(p): return [p.get_meta(&"smash_role", ""), p.global_basis, Breakable.Smash._reach(p), p.mass, p.linear_velocity, p.angular_velocity])
		for s in 480:
			await get_tree().physics_frame
		print("LIE %s %d" % [n, k])
		for i in got.size():
			if is_instance_valid(got[i]):
				var turned: Basis = got[i].global_basis * (was[i][1] as Basis).inverse()
				print("   %-8s %5.1f kg size %s  v %s w %s  up now %.2f  middle %.2f m" % [was[i][0], was[i][3], (was[i][2] as Vector3).snappedf(0.01), (was[i][4] as Vector3).snappedf(0.1), (was[i][5] as Vector3).snappedf(0.1), turned.y.y, got[i].global_position.y])
				got[i].queue_free()
		await get_tree().physics_frame
	get_tree().quit()


## Every bit of every break followed to its rest: how far under it is something to lie on?
func _hang(courts: PackedStringArray) -> void:
	var worst := 0
	for id: String in courts:
		var c := Arenas.make(id)
		add_child(c)
		c.build(true)
		Breakable.quiet = false
		for k in 6:
			await get_tree().physics_frame
		var done := {}
		var m: Node3D = null
		var bits := 0
		var air := 0
		var by := {}
		var slow := 0.0
		var slowest := ""
		var within := 0
		for one: Variant in Breakable.all.duplicate():
			if not is_instance_valid(one) or one.broken or not one.is_inside_tree():
				continue
			var b: Breakable = one
			var key := "%s %s" % ["masonry " + b.family if b.masonry else b.model if b.model != "" else String(b.name).rstrip("0123456789"), b.kind]
			var cell := "%s %d %d %d" % [key, floori(b.global_position.x * 0.5), floori(b.global_position.y * 0.5), floori(b.global_position.z * 0.5)]
			if done.has(cell) or b.family == "tile":
				continue
			done[cell] = true
			if not "dry" in OS.get_cmdline_user_args():
				b.set_meta(&"smash_look", true)
			var in_ := Vector3(-b.global_position.x, 0, -b.global_position.z)
			var d := -in_.normalized() if in_.length() > 0.5 else Vector3.BACK
			var box: AABB = Breakable.Smash._box_of(b)
			var mid := b.to_global(box.get_center())
			var t0 := Time.get_ticks_usec()
			b.struck(mid - d * 0.5 * absf((b.global_basis.inverse() * d).dot(box.size)), maxf(60.0, sqrt(b.hp / Breakable.DAMAGE_K) * 1.9), d)
			var took := (Time.get_ticks_usec() - t0) / 1000.0
			if took > 20.0:
				print("      a blow of %.1f ms: %s (%s), number %d of its kind" % [took, key, b.model, by.get(key, [0])[0] + 1])
			if took > slow:
				slow = took
				slowest = key
			for k in 3:
				await get_tree().physics_frame
			if m == null:
				m = c.get_node_or_null(^"SmashMatter")
				if m == null:
					for k in 40:
						await get_tree().physics_frame
					continue
			# (What a block held comes down after it: the bits that lay on that fall again.)
			for k in 4:
				for step in 10:
					await get_tree().physics_frame
				m.clock += 6.0
				m._process(0.0)
			var q := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.DOWN, VoxelPart.LAYER_WORLD)
			var n := 0
			var up := 0
			var high := 0.0
			for shape: String in m.pools:
				for row: Array in m.pools[shape].sent:
					var p: Vector3 = row[6]
					q.from = p + Vector3.UP * 0.05
					q.to = p + Vector3.DOWN * 20.0
					var hit := c.get_world_3d().direct_space_state.intersect_ray(q)
					var gap: float = p.y - hit.position.y if not hit.is_empty() else (0.0 if p.y < -2.0 else 20.0)
					n += 1
					if gap > 0.15:
						# (Come to rest within a block that stands: not to be seen.)
						q.from = p + Vector3.UP * 0.6
						q.to = p + Vector3.DOWN * 0.02
						var over := c.get_world_3d().direct_space_state.intersect_ray(q)
						if not over.is_empty() and over.position.y > p.y + 0.02:
							gap = 0.0
							within += 1
					up += int(gap > 0.15)
					high = maxf(high, gap)
				(m.pools[shape].sent as Array).clear()
				m.pools[shape].head = 0
			bits += n
			air += up
			if not by.has(key):
				by[key] = [0, 0, 0, 0.0]
			by[key] = [by[key][0] + 1, by[key][1] + n, by[key][2] + up, maxf(by[key][3], high)]
		print("HANG %-12s %d of %d bits over nothing (%d more within what stands); slowest blow %.1f ms (%s)" % [id, air, bits, within, slow, slowest])
		for key: String in by:
			if by[key][2] > 0:
				print("   %-32s broke %d, %d of %d up to %.2f m" % [key, by[key][0], by[key][2], by[key][1], by[key][3]])
		worst += air
		c.queue_free()
		for k in 6:
			await get_tree().physics_frame
	print("HANG: %d in all" % worst)
	get_tree().quit()


func _court(drawn := true) -> void:
	get_viewport().disable_3d = true
	match_ = Kit.start(self, {"mode": "net", "dedicated": true, "headless": not drawn, "probe": true, "arena": "courtyard", "round_s": 600.0, "final_test_at_s": 590.0})
	await Kit.fight(self, match_)
	# (The court's own tea table and cabinet stand in the way of these shots: they have shots of their own.)
	for own: Node in get_tree().get_nodes_in_group(&"party_furniture"):
		own.queue_free()
	for overlay: CanvasLayer in match_.find_children("*", "CanvasLayer", true, false):
		overlay.visible = false
	if OS.has_environment("ORDAN_FILM_SCALE"):
		get_viewport().scaling_3d_scale = float(OS.get_environment("ORDAN_FILM_SCALE"))
	lens = Camera3D.new()
	lens.near = 0.04
	add_child(lens)
	lens.current = true
	get_viewport().disable_3d = false


func thing(name_: String, at: Vector3) -> Breakable:
	var t: Array = THINGS[name_]
	var size: Vector3 = t[2]
	if t[0] == "":
		return load("res://scripts/ordan/maps/party_furniture.gd").build(floor_ if floor_ != null else match_.court, name_, at, t[4] + PI, DisplayServer.get_name() != "headless")
	var mid := Vector3.UP * size.y * 0.5
	if name_ == "glass":
		at.y += 0.52
		mid = Vector3.ZERO
	var solid := BoxShape3D.new()
	solid.size = size
	var b := Breakable.make(floor_ if floor_ != null else match_.court, t[0], t[1], at, t[4], solid, mid, [], {}, DisplayServer.get_name() != "headless", Tuning.f(t[3]) if t[3] != "" else 1.0)
	b.solid_rubble = true
	b.topples = t[5]
	Breakable.warm(b.model, true)
	return b


## The blow a bolt from `from` gives it: the true point on its solid.
func blow(b: Breakable, name_: String, from: Vector3, force: String, side := 0.0) -> void:
	var aim := b.global_position + Vector3.UP * float(THINGS[name_][6])
	var dir := (aim - from).normalized()
	aim += Vector3.UP.cross(dir) * side
	dir = (aim - from).normalized()
	var hit := b.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, aim + dir * 2.0, VoxelPart.LAYER_WORLD))
	var at: Vector3 = hit.position if hit.get("collider") == b else aim
	b.struck(at, sqrt(b.hp_max / Breakable.DAMAGE_K) * float(FORCE[force]), dir)


func _lab(names: PackedStringArray, only: String, close: bool) -> void:
	floor_ = Node3D.new()
	add_child(floor_)
	Debris.attach(floor_)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.06, 0.1)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.58, 0.8)
	env.environment.ambient_light_energy = 0.5
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	floor_.add_child(env)
	for spec: Array in [[Vector3(-52, 38, 0), Color(0.75, 0.82, 1.0), 0.9, true], [Vector3(-18, -120, 0), Color(1.0, 0.72, 0.42), 0.7, false]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = spec[0]
		sun.light_color = spec[1]
		sun.light_energy = spec[2]
		sun.shadow_enabled = spec[3]
		floor_.add_child(sun)
	var ground := StaticBody3D.new()
	ground.collision_layer = VoxelPart.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	cs.shape = box
	ground.add_child(cs)
	var mi := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = box.size
	mi.mesh = slab
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.21, 0.25)
	mat.roughness = 1.0
	mi.material_override = mat
	ground.add_child(mi)
	ground.position.y = -0.5
	floor_.add_child(ground)
	lens = Camera3D.new()
	lens.near = 0.04
	floor_.add_child(lens)
	lens.current = true
	var forces: Array = [only] if only != "" else ["weak", "middle", "strong"]
	for n: String in names:
		var wide: float = 4.6 if n in ["bookcase", "column", "wall", "table"] else 2.4
		if close:
			wide *= 0.7
		var made := []
		for k in forces.size():
			made.append(thing(n, Vector3((k - (forces.size() - 1) * 0.5) * wide, 0, 0)))
		var tall := 1.6 if n in ["bookcase", "column"] else 0.6
		lens.fov = 42.0
		lens.global_position = Vector3(-wide * 0.1, tall + wide * 0.25, -wide * (1.3 if forces.size() > 1 else 0.6) - 1.0)
		lens.look_at(Vector3(0, tall * 0.8, 0.5))
		await get_tree().physics_frame
		print("CUT ", n, " frame ", Engine.get_process_frames())
		await _frames(0.25)
		for k in forces.size():
			blow(made[k], n, made[k].global_position + Vector3(-1.6, 1.3, -3.2), forces[k], 0.12)
		await _frames(2.5)
		print("  pieces ", Breakable.pieces.size())
		for b in made:
			if is_instance_valid(b):
				b.queue_free()
		for p in Breakable.pieces.duplicate():
			if is_instance_valid(p):
				p.queue_free()
		for m in floor_.find_children("SmashMatter*", "", true, false):
			m.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _frames(s: float) -> void:
	for i in int(round(s * rate)):
		await get_tree().process_frame


## How long each is watched after the blow (s): till the last of it lies.
const WATCH := {"table": 2.7, "bookcase": 3.4, "crate": 2.7, "wall": 3.4, "pot": 2.3, "glass": 2.3, "column": 5.4}


## The camera beside a fall, across the way the blow goes: its whole length to be seen, then nearer, to where it lands.
func _beside(at: Vector3, from: Vector3, k: float, pick := false) -> void:
	var way := (at - from).slide(Vector3.UP).normalized()
	var side := way.cross(Vector3.UP)
	if (at + side).length() > (at - side).length():
		side = -side
	k = smoothstep(0.0, 1.0, k)
	lens.fov = 52.0
	# (From where no pillar stands before it, nor before him.)
	if pick:
		var least := INF
		for a in 14:
			for s in 6:
				var o := Vector2(-0.6 + a * 0.35, 4.4 + s * 0.4)
				var p := at + way * o.x + side * o.y + Vector3.UP * 1.7
				var cost := absf(o.x - 1.7) * 0.3 + absf(o.y - 6.0) * 0.5
				for to: Vector3 in [at + Vector3.UP * 1.0, at + Vector3.UP * 3.8, at + way * 4.0 + Vector3.UP * 0.6, from]:
					to = to.move_toward(p, 0.7)
					for off: float in [-0.35, 0.0, 0.35]:
						cost += 2.0 * float(not lens.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, to + way * off, VoxelPart.LAYER_WORLD)).is_empty())
				if cost < least:
					least = cost
					_stand = o
		print("  the lens %s, in the way %.1f" % [_stand, least])
	lens.global_position = at + way * lerpf(_stand.x, _stand.x + 0.7, k) + side * lerpf(_stand.y, _stand.y - 0.9, k) + Vector3.UP * lerpf(1.7, 1.45, k)
	lens.look_at(at + way * lerpf(1.6, 3.1, k) + Vector3.UP * lerpf(1.95, 0.75, k))


func _reel(names: PackedStringArray, forces: PackedStringArray, close: bool) -> void:
	await _court()
	var f := match_.wizard(0).f
	var home: Vector3 = f.torso.global_position
	home.y = 0.0
	# (Nothing small of the court's own between him and it.)
	for near: Breakable in Breakable.all.duplicate():
		if not near.masonry and near.reach() < 0.9 and Vector2(near.global_position.x + 5.4, near.global_position.z - 2.2).length() < 2.6:
			near.away()
	for n: String in names:
		for force: String in forces:
			# (Small things nearer, to be seen; none where the last one's dust is.)
			var at := SPOT if n in ["table", "bookcase", "column", "wall", "screen", "study"] else SPOT.lerp(Vector3(-7.2, 0, 0.6), 0.36)
			var b := thing(n, at)
			var there := match_.court.find_children("*", "RigidBody3D", true, false)
			await get_tree().physics_frame
			var from: Vector3 = f.torso.global_position + Vector3.UP * 0.3
			var look := at + Vector3.UP * minf(float(THINGS[n][6]), 1.2)
			lens.global_position = at + Vector3(-2.7, 1.2, -0.9) * (1.6 if n in ["bookcase", "column", "wall"] else 1.0) if close else Vector3(-8.3, 2.05, -0.9)
			lens.fov = 50.0 if close else 52.0
			if n == "column":
				look.y = 2.0
				lens.fov = 64.0
			if n == "glass":
				look.y = 0.6
			lens.look_at(look if close else look.lerp(from, 0.22))
			if n == "column":
				_beside(at, from, 0.0, true)
			print("CUT ", n, " ", force, " frame ", Engine.get_process_frames(), "  the wizard is %.2f m from his place" % Vector2(f.torso.global_position.x - home.x, f.torso.global_position.z - home.z).length())
			f.teleport(home)
			await _frames(0.4)
			if close:
				Engine.time_scale = 0.35
			b.hit.connect(func(_b: Breakable, _at: Vector3, J: float, _d: Vector3): print("  J %.1f of %.1f, breaks: %s" % [J, sqrt(b.hp_max / Breakable.DAMAGE_K), b.hp <= 0.0]))
			# A true stone of the earth school, from the wizard, with the momentum asked for.
			var hand: Vector3 = f.torso.global_position + Vector3.UP * 0.25 + (at - f.torso.global_position).normalized() * 0.7
			var aim := b.global_position + Vector3.UP * float(THINGS[n][6]) + Vector3.UP.cross((at - hand).normalized()) * 0.12
			SpellPhysics.bolt({"school": "earth", "caster": f, "from": hand, "to": aim, "size": [0, 1, 2][FORCE.keys().find(force)], "charge": 1.0,
				"J": sqrt(b.hp_max / Breakable.DAMAGE_K) * float(FORCE[force]), "speed": 17.0, "cast": 800100 + Engine.get_process_frames()})
			var watch: float = WATCH.get(n, 2.4)
			if close:
				# (Slow through the break; then the rest of it as fast as it falls, till the last of it lies.)
				await _frames(2.7)
				for i in 16:
					Engine.time_scale = lerpf(0.35, 1.0, i / 15.0)
					await get_tree().process_frame
				await _frames(watch - 1.0)
			elif n == "column":
				for i in int(watch * rate):
					_beside(at, from, (i / rate - 0.9) / 1.6)
					await get_tree().process_frame
			else:
				await _frames(watch)
			Engine.time_scale = 1.0
			print("  pieces ", Breakable.pieces.size())
			if is_instance_valid(b):
				b.away()
			for p in Breakable.pieces.duplicate():
				if is_instance_valid(p):
					p.queue_free()
			for stone: Node in match_.court.find_children("*", "RigidBody3D", true, false):
				if not stone in there and stone.get_parent() == match_.court:
					stone.queue_free()
			for all: Node in match_.find_children("*", "SolidPieces", true, false):
				all.clear()
			_sweep()
			await get_tree().process_frame
	get_tree().quit()


func _sweep() -> void:
	for n in match_.court.find_children("SmashMatter*", "", true, false):
		n.queue_free()


func _cost(n: int) -> void:
	await _court(DisplayServer.get_name() != "headless")
	var order := ["table", "crate", "wall", "barrel", "bookcase", "pot", "screen", "brazier"]
	var made := []
	for i in n:
		made.append(thing(order[i], Vector3(-4.2 + (i % 4) * 2.7, 0, 3.4 if i < 4 else -3.4)))
		made[-1].set_meta(&"smash_look", true)   # (its small matter too, where nothing is drawn)
	for i in 60:
		await get_tree().physics_frame
	var rest := []
	for i in 60:
		var t0 := Time.get_ticks_usec()
		await get_tree().physics_frame
		rest.append(Time.get_ticks_usec() - t0)
	var steps := []
	var strikes := []
	for i in 240:
		if i % maxi(1, 120 / n) == 0 and not made.is_empty():
			var t := Time.get_ticks_usec()
			blow(made.pop_front(), order[n - made.size() - 1], Vector3(-6, 1.4, 0), "strong")
			strikes.append((Time.get_ticks_usec() - t) / 1000.0)
		var t1 := Time.get_ticks_usec()
		await get_tree().physics_frame
		steps.append((Time.get_ticks_usec() - t1) / 1000.0)
	print("COST the first blow's next steps (what is made for the first time is made there): ", steps.slice(0, 8).map(func(x): return snappedf(x, 0.1)))
	steps.sort()
	rest.sort()
	print("COST n %d: blow ms worst %.2f mean %.2f | step ms worst %.2f p99 %.2f median %.2f (at rest %.2f) | bodies %d live peak %d" % [n, strikes.max(), strikes.reduce(func(a, x): return a + x) / strikes.size(),
		steps[-1], steps[237], steps[120], rest[30] / 1000.0, Breakable.pieces.size(), Debris.current.live_peak if Debris.current != null else -1])
	get_tree().quit()

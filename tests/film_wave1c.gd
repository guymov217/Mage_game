extends "res://tests/pair_kit.gd"
## Eight rebuilt pairs in front of a camera (main.gd -- --probe film_wave1c). Not a suite: it judges nothing.
##   SCENE=time_crown|frozen_dead|disc_saw|pure_edge|even_current|material_swap|fish|poppet
##   OUT=folder            where the pictures go
##   STILLS=1              no film: only the moments a scene names, drawn whole (`snap`)
## The spell is drawn with the hand, paid for and fired by the game's own input. What is staged is only who stands where, and
## what flies through the air when it arrives. A scene prints CUT in / CUT out frame numbers for ffmpeg.
const Furniture := preload("res://scripts/ordan/maps/party_furniture.gd")
var scene := OS.get_environment("SCENE")
var out := OS.get_environment("OUT")
var stills := OS.get_environment("STILLS") == "1"
var lens: Camera3D
var frame := 0
var m: DuelMatch
var slow := 1.0                        # held against the game's own hit stop
var pan := Callable()                  # () -> [at, to, fov]: where the lens is this frame


func _ready() -> void:
	t = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if not stills else Viewport.MSAA_2X
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	Engine.max_physics_steps_per_frame = 8
	get_viewport().disable_3d = true
	_run.call_deferred()


func check(ok: bool, what: String) -> bool:
	if not ok:
		print("FILM note ", what)
	return ok


func _process(_dt: float) -> void:
	frame += 1
	if is_instance_valid(lens):
		if pan.is_valid():
			var v: Array = pan.call()
			lens.global_position = v[0]
			lens.look_at(v[1])
			lens.fov = v[2]
		lens.current = true
	if slow < 1.0:
		Engine.time_scale = slow


func roll(on: bool) -> void:
	get_viewport().disable_3d = stills or not on
	print("CUT ", "in " if on else "out ", frame)
	slow = 1.0


func snap(what: String) -> void:
	if not stills:
		print("MOMENT ", what, " ", frame)
		return
	get_viewport().disable_3d = false
	m.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, scene, what])
	m.process_mode = Node.PROCESS_MODE_INHERIT
	get_viewport().disable_3d = true
	print("SNAP ", what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func secs(s: float) -> void:
	await frames(roundi(s * HZ))


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	for id: String in scene.split(",", false):
		scene = id
		if has_method("scene_" + id):
			await call("scene_" + id)
		pan = Callable()
		get_viewport().disable_3d = true
		if is_instance_valid(m):
			await Kit.close(self, m)
	print("FILM done")
	get_tree().quit()


## An ordinary duel with these two glyphs in the book. `a`, `b`: where the two stand.
func stage(symbols: Array, a: Vector3, b: Vector3, o := {}) -> void:
	var opts := {"school_lab": false, "party": false, "foe": "still", "book": symbols, "headless": false, "probe": true, "clear_lane": true, "drive_time_scale": false}
	opts.merge(o, true)
	m = await lab_match([], opts)
	for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	m.wizard(0).f.teleport(a, true)
	m.wizard(1).f.teleport(b, true)
	if lens == null:
		lens = Camera3D.new()
		lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		lens.near = 0.04
		add_child(lens)
	await frames(50)
	aim_at(m, b + UP * 1.2)
	aim_at(m, a + UP * 1.2, 1)
	await frames(10)


func look(at: Vector3, to: Vector3, fov := 46.0) -> void:
	pan = func() -> Array: return [at, to, fov]


## Drawn and charged, not yet let go.
func load_spell(symbols: Array, form := "bolt") -> void:
	m.casters[0].pool.mana = Tuning.f("mana.max")
	await draw_until(m.court, m.casters[0], symbols, form, func(first: int) -> Stroke: return pair_stroke(m, symbols, form, 0.23, first))


func fire(at: Vector3) -> Node:
	aim_at(m, at)
	await tap(m.court, m.court.caster.wand_hand())
	for i in 8:
		if is_instance_valid(pairs_of(m).last):
			return pairs_of(m).last
		await frames(1)
	print("FILM note no cast")
	return null


static func glyphs(a: String, b: String) -> Array:
	return [Grammar.school(a).symbol, Grammar.school(b).symbol]


## A man who was thrown by something before the scene begins: the game's own flight (Knockback.flights).
func toss(f: Fighter, v: Vector3, down_s := 1.6) -> void:
	f.fall(down_s, true)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze:
			p.linear_velocity = v
	f.push_t = maxf(f.push_t, Tuning.f("knockback.push_hold_s"))
	Knockback.current._note(f, {"P": Knockback.body_mass(f) * v.length(), "dv": v.length(), "tier": Knockback.FLY, "dir": v.normalized(),
		"at": f.torso.global_position, "blast": false, "tk": false, "school": "air", "v": v}, true)
	var fl: Dictionary = Knockback.current.flights[f.get_instance_id()]
	fl.v = v
	fl.launch = v


func shot(school: String, from: Vector3, to: Vector3, mps: float, J := 14.0, slot := 1) -> SolidPieces.Piece:
	return SpellPhysics.bolt({"cast": 700000 + frame, "school": school, "size": 2, "charge": 1.0, "from": from, "to": to, "speed": mps, "J": J, "draw": true, "caster": m.wizard(slot).f})


func prop(kind: String, foot: Vector3, yaw := 0.0) -> Node3D:
	return Furniture.build(m.court, kind, foot, yaw, true)


# ------------------------------------------------------------------------------------------------ the scenes

const X := 6.2

func scene_time_crown() -> void:
	var g := glyphs("water", "time")
	await stage(g, Vector3(X, 0, 2.6), Vector3(X, 0, -3.6))
	var foe := m.wizard(1).f
	prop("tea", Vector3(X + 0.1, 0, -2.5), 0.4)
	await load_spell(g)
	await frames(30)
	look(Vector3(X + 4.3, 1.55, -0.2), Vector3(X, 1.05, -0.75), 50.0)
	roll(true)
	await secs(0.35)
	# something has gone off behind him: he, the table and his own fireball come this way together
	for b: Variant in Breakable.all.duplicate():
		if is_instance_valid(b) and b.is_inside_tree() and (b.global_position - Vector3(X, 0, -2.5)).slide(UP).length() < 1.3 and not b.masonry:
			b.struck(b.global_position + Vector3(0, 0.6, -0.3), 160.0, Vector3(0, 0.55, 1.0).normalized())
	toss(foe, Vector3(0.0, 4.6, 5.2))
	shot("fire", Vector3(X - 0.45, 1.5, -3.2), Vector3(X, 1.35, 2.6), 11.0)
	await secs(0.12)
	var c := await fire(Vector3(X, 1.6, -1.2))
	await until_(func() -> bool: return c == null or not c.pockets.is_empty(), 1.2)
	await secs(0.14)
	await snap("open")
	await secs(0.5)
	await snap("still")
	if c != null:
		print("HELD ", c.air.held.map(func(e): return e.kind))
	await secs(0.42)
	await snap("goes")
	await secs(0.25)
	await snap("after")
	await secs(1.3)
	roll(false)


## Low, from the side: he is hit, looks round, and there he stands in ice.
func scene_frozen_dead() -> void:
	var g := glyphs("ice", "necromancy")
	await stage(g, Vector3(X, 0, 3.4), Vector3(X, 0, -0.2))
	var foe := m.wizard(1).f
	await load_spell(g)
	await frames(30)
	look(Vector3(X + 3.5, 0.8, -0.7), Vector3(X, 1.3, -1.35), 58.0)
	roll(true)
	await secs(0.4)
	var c := await fire(foe.torso.global_position)
	await until_(func() -> bool: return c == null or not c.statues.is_empty(), 1.5)
	await secs(0.12)
	aim_at(m, Vector3(X, 1.6, -4.0), 1)        # (he turns to what is behind him)
	await secs(0.5)
	await snap("stands")
	await until_(func() -> bool: return c == null or c.told.has("tipping"), 2.5)
	await secs(0.25)
	await snap("leans")
	await until_(func() -> bool: return c == null or c.told.has("pin") or c.told.has("dodged"), 1.0)
	await secs(0.14)
	await snap("falls")
	await secs(0.4)
	await snap("pinned")
	await until_(func() -> bool: return not is_instance_valid(c) or c.statues.is_empty(), 1.5)
	await secs(0.3)
	await snap("shards")
	if is_instance_valid(c):
		print("TOLD ", c.told.keys())
	await secs(1.2)
	roll(false)


## At floor height along the table: the disc goes under the lens, through it, and on to his shins.
func scene_disc_saw() -> void:
	var g := glyphs("metal", "blades")
	await stage(g, Vector3(X, 0, 4.4), Vector3(X, 0, -3.4))
	var foe := m.wizard(1).f
	prop("tea", Vector3(X, 0, 0.9), PI * 0.5)
	prop("pots", Vector3(X, 0, -1.2), PI * 0.5)
	await load_spell(g)
	await frames(30)
	look(Vector3(X + 2.5, 0.42, 1.9), Vector3(X, 0.55, 0.3), 58.0)
	roll(true)
	await secs(0.3)
	var c := await fire(Vector3(X, 0.3, -3.4))
	var eye := [Vector3(X + 2.5, 0.42, 1.9), Vector3(X, 0.5, 0.6)]
	pan = func() -> Array:
		if is_instance_valid(c) and not c.rolls.is_empty() and c.rolls[0].p.pos.z > -4.5:
			var z := clampf(c.rolls[0].p.pos.z, -3.3, 3.0)
			eye[0] = (eye[0] as Vector3).lerp(Vector3(X + 2.5, 0.42, z + 0.9), 0.12)
			eye[1] = (eye[1] as Vector3).lerp(Vector3(X, 0.55, z - 0.5), 0.12)
		return [eye[0], eye[1], 58.0]
	await until_(func() -> bool: return c == null or not c.rolls.is_empty(), 1.0)
	await until_(func() -> bool: return c == null or c.told.has("sawn"), 1.5)
	await secs(0.05)
	await snap("table")
	await secs(0.25)
	await snap("halves")
	await until_(func() -> bool: return c == null or c.told.has("cut"), 1.5)
	await secs(0.05)
	await snap("shins")
	await secs(0.6)
	await snap("down")
	if is_instance_valid(c):
		print("TOLD ", c.told)
	await secs(1.0)
	roll(false)


## Square to the plane: table, cabinet and man, one line at one height; a second of nothing; then all of it slides.
func scene_pure_edge() -> void:
	var g := glyphs("blades", "arcane")
	await stage(g, Vector3(X, 0, 4.2), Vector3(X + 0.3, 0, -2.5))
	prop("casket", Vector3(X - 0.1, 0, 0.9), PI * 0.5)
	prop("study", Vector3(X + 0.1, 0, -0.7), PI * 0.5)
	await load_spell(g)
	await frames(30)
	look(Vector3(X + 4.3, 1.3, -1.1), Vector3(X, 1.05, -1.25), 57.0)
	roll(true)
	await secs(0.4)
	# (a level line: it is aimed at the front of the first thing, at the height of his own wand)
	var high := 1.3
	for i in 2:
		aim_at(m, Vector3(X + 0.2, high, 1.15))
		await frames(14)
		high = m.wizard(0).tip().y + 0.02
	var c := await fire(Vector3(X + 0.2, high, 1.15))
	var facts: Dictionary = c.told if c != null else {}
	await until_(func() -> bool: return c == null or c.told.has("standing"), 1.5)
	await secs(0.5)
	await snap("whole")
	await until_(func() -> bool: return c == null or c.told.has("slides"), 1.5)
	await secs(0.35)
	await snap("slides")
	await secs(0.35)
	await snap("off")
	await secs(1.0)
	await snap("lies")
	print("TOLD ", high, facts)
	await secs(0.6)
	roll(false)


## From high in a corner: the whole figure in one picture.
func scene_even_current() -> void:
	const Bank := preload("res://scripts/duel/pairs/bank_lines.gd")
	var g := glyphs("lightning", "arcane")
	await stage(g, Vector3(X, 0, 4.4), Vector3(X, 0, -3.4))
	var foe := m.wizard(1).f
	# two square marble pillars, one on each side: the line goes from the one to the other and then through him
	_pillar(Vector3(X - 2.2, 0, 2.3))
	await frames(10)
	await load_spell(g)
	var probe: Node3D = (load("res://tests/film_wave1c_probe.gd") as GDScript).new()
	add_child(probe)
	probe.home = pairs_of(m)
	probe.source = m.wizard(0).f
	probe.set_process(false)
	# (his wand moves as he turns: the way is read from where it is when he aims at the corner)
	var corner := Vector3(X - 1.88, 1.2, 2.1)
	for i in 2:
		aim_at(m, corner)
		await frames(20)
		corner.y = m.wizard(0).tip().y
	var from := m.wizard(0).tip()
	var way: Array = Bank.route(probe, from, (corner - from).normalized(), 4, 26.0)
	if way.size() > 1:
		var d: Vector3 = ((way[1].b as Vector3) - way[1].a).normalized()
		var hit: Vector3 = way[1].a + d * ((X + 1.88 - way[1].a.x) / d.x)
		_pillar(Vector3(X + 2.2, 0, hit.z))
		await frames(10)
		way = Bank.route(probe, from, (corner - from).normalized(), 4, 26.0)
	if way.size() > 2:
		var d: Vector3 = ((way[2].b as Vector3) - way[2].a).normalized()
		var on_: Vector3 = way[2].a + d * ((X + 0.1 - way[2].a.x) / d.x)
		foe.teleport(Vector3(on_.x, 0, on_.z), true)
		await frames(20)
	print("LEGS ", way.map(func(l): return [l.a, l.b]), " he ", foe.torso.global_position)
	var him := foe.torso.global_position
	var to := Vector3(X - 0.1, 0.95, him.z + 2.6)
	look(free_eye([Vector3(X + 1.5, 2.3, him.z - 2.5), Vector3(X - 1.3, 2.3, him.z - 2.5), Vector3(X + 1.0, 2.4, him.z - 2.0), Vector3(X - 1.0, 2.4, him.z - 2.0)], [to, him, Vector3(X - 1.7, 1.2, 1.9), Vector3(X + 1.7, 1.2, him.z + 1.4)]), to, 64.0)
	roll(true)
	await secs(0.4)
	var c := await fire(corner)
	slow = 0.36           # (the whole spell is a third of a second: it is shown slowly)
	await secs(0.12)
	await snap("thread")
	await until_(func() -> bool: return c == null or c.told.has("burned_at"), 1.0)
	await frames(4)
	await snap("burns")
	await secs(0.3)
	slow = 1.0
	Engine.time_scale = 1.0
	await secs(0.3)
	await snap("after")
	if is_instance_valid(c):
		print("TOLD ", c.told)
	await secs(0.9)
	roll(false)


func _pillar(at: Vector3) -> void:
	var hull := BoxShape3D.new()
	hull.size = Vector3(0.64, 4.5, 0.9)
	Breakable.make(m.court, "ac_column", "marble", at, 0.0, hull, Vector3(0, 2.25, 0), [], {}, true, 1.0)


## Both in one picture: the pillar on the left, he on the right.
func scene_material_swap() -> void:
	var g := glyphs("space", "alchemy")
	await stage(g, Vector3(X, 0, 2.2), Vector3(X, 0, -1.6))
	var foe := m.wizard(1).f
	var hull := CylinderShape3D.new()
	hull.radius = 0.32
	hull.height = 4.5
	Breakable.make(m.court, "ac_column", "marble", Vector3(X - 1.15, 0, 1.5), 0.0, hull, Vector3(0, 2.25, 0), [], {}, true, 1.0)
	await load_spell(g)
	await frames(30)
	look(Vector3(X + 3.0, 1.5, 0.9), Vector3(X - 0.5, 1.15, -0.1), 60.0)
	roll(true)
	await secs(0.3)
	var c := await fire(foe.torso.global_position)
	await until_(func() -> bool: return c == null or c.told.has("rings"), 1.5)
	await secs(0.2)
	await snap("rings")
	await until_(func() -> bool: return c == null or c.told.has("traded"), 1.0)
	m.casters[1].input.move_axis = Vector2(0.6, 0.5)
	await secs(0.5)
	await snap("traded")
	shot("earth", Vector3(X + 1.2, 1.4, 2.8), foe.torso.global_position, 15.0, 14.0, 0)
	await secs(0.35)
	await snap("chips")
	await secs(1.4)
	m.casters[1].input.move_axis = Vector2.ZERO
	if is_instance_valid(c):
		print("TOLD ", c.told)
	await secs(1.0)
	roll(false)


## At arm's length: his hands, his face, and the thing between them.
func scene_fish() -> void:
	var g := glyphs("beasts", "alchemy")
	await stage(g, Vector3(X, 0, 3.0), Vector3(X, 0, -1.6))
	var foe := m.wizard(1).f
	await load_spell(g)
	await frames(30)
	look(Vector3(X - 1.9, 1.3, -0.2), Vector3(X + 0.05, 1.2, -1.6), 56.0)
	roll(true)
	await secs(0.3)
	var c := await fire(foe.torso.global_position)
	await until_(func() -> bool: return c == null or c.told.has("wand_fish"), 2.5)
	m.casters[1].input.move_axis = Vector2(0.35, 0.0)          # (he keeps walking: both his hands are busy)
	await secs(0.2)
	await snap("in_hand")
	await secs(0.3)
	await snap("leap")
	await secs(0.45)
	await snap("again")
	await until_(func() -> bool: return c == null or c.told.has("fell"), 2.0)
	var f0 := foe.torso.global_position
	look(Vector3(X - 2.1, 0.95, 0.1), Vector3(X - 0.1, 0.72, -1.3), 60.0)
	await secs(0.55)
	await snap("floor")
	await secs(0.3)
	await snap("away")
	if is_instance_valid(c):
		print("TOLD ", c.told)
	await secs(1.2)
	roll(false)


## Doll and man side by side; the shot takes one and the other flies through the table.
func scene_poppet() -> void:
	var g := glyphs("blood", "illusion")
	await stage(g, Vector3(X, 0, 3.6), Vector3(X, 0, -0.4))
	var foe := m.wizard(1).f
	prop("tea", Vector3(X - 0.1, 0, -3.3), 0.2)
	await load_spell(g)
	await frames(30)
	look(Vector3(X + 3.7, 1.3, -0.9), Vector3(X, 0.95, -1.5), 58.0)
	lens.near = 2.1                    # (the flagstone his feet tear up goes straight past the lens and would hide him)
	roll(true)
	await secs(0.3)
	var c := await fire(foe.torso.global_position)
	await until_(func() -> bool: return c == null or not c.echoes.is_empty(), 1.5)
	await secs(0.9)
	await snap("doll")
	if c != null and not c.echoes.is_empty():
		var q: Dictionary = c.echoes.values()[0]
		var chest: Vector3 = q.image.chest()
		shot("earth", chest + Vector3(0.05, 0.12, 2.4), chest, 16.0, 16.0, 0)
		await until_(func() -> bool: return c.told.has("shoved"), 0.6)
		var eye := [Vector3(X + 3.7, 1.3, -0.9), Vector3(X, 0.95, -1.5)]
		pan = func() -> Array:             # (it goes with him, and the doll stays in the picture)
			var z := clampf(foe.torso.global_position.z + 1.1, -3.3, -1.5)
			eye[0] = (eye[0] as Vector3).lerp(Vector3(X + 4.0, 1.35, z + 0.4), 0.09)
			eye[1] = (eye[1] as Vector3).lerp(Vector3(X, 0.9, z), 0.09)
			return [eye[0], eye[1], 62.0 if eye[1].z < -2.0 else 58.0 + 4.0 * clampf((-1.5 - eye[1].z) / 0.5, 0.0, 1.0)]
		await secs(0.12)
		await snap("hit")
		await secs(0.25)
		await snap("flies")
		await secs(0.4)
		await snap("table")
	if is_instance_valid(c):
		print("TOLD ", c.told)
	await secs(1.3)
	roll(false)


## The first of these places from which all of it is seen, with nothing in the way.
func free_eye(places: Array, to: Array) -> Vector3:
	for at: Vector3 in places:
		var open := true
		for p: Vector3 in to:
			var ray := PhysicsRayQueryParameters3D.create(p, at, VoxelPart.LAYER_WORLD)
			if not lens.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				open = false
		if open:
			print("EYE ", at)
			return at
	print("FILM note no free eye")
	return places[0]


func until_(done_fn: Callable, s: float) -> bool:
	for i in roundi(s * HZ):
		if done_fn.call():
			return true
		await frames(1)
	return false

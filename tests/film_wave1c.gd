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


func roll(on: bool) -> void:
	get_viewport().disable_3d = stills or not on
	print("CUT ", "in " if on else "out ", frame)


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


func until_(done_fn: Callable, s: float) -> bool:
	for i in roundi(s * HZ):
		if done_fn.call():
			return true
		await frames(1)
	return false

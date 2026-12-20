extends Node
## Group A's clips from the real trial rooms (the same Courtyard, director, Jolt bodies and brains as play), for --write-movie:
##   SA_ONLY=<cid> godot --path . --resolution 1600x900 --fixed-fps 30 --write-movie <f.avi> -- --probe bestiary_small_a_shots
## Per creature (on its hard tier so every attack shows): idle, movement, each attack with its tell in real time and again at half
## speed, a hurt, a knockdown and its get-up, a 12 m shot from the duel camera, a death. Captions name each beat.
## SA_ONLY takes one cid (one Courtyard per process keeps memory low); SA_SHEET=<dir> also saves a still of each beat there.

const LIST := ["ink_drops", "foldling_crane", "root_lurker", "mirror_shard", "rune_snake", "star_grain"]
const NAMES := {"ink_drops": "Ink drop", "foldling_crane": "Foldling", "root_lurker": "Root lurker", "mirror_shard": "Mirror shard",
	"rune_snake": "Rune snake", "star_grain": "Star grain"}

var d: CreatureDirector
var cam: Camera3D
var caption: Label
var sheet := ""
var beat := 0
var who := ""


func _ready() -> void:
	sheet = OS.get_environment("SA_SHEET")
	# The courtyard's dressing (props, plants, ambient life) is left out unless SA_DRESS=1: these clips are about the creature, and
	# a shared machine's memory cannot always hold the dressed courtyard and a software renderer at once.
	CourtyardDressing.off = OS.get_environment("SA_DRESS") != "1"
	var steps := OS.get_environment("SHOT_STEPS")
	if steps.is_valid_int():
		Engine.max_physics_steps_per_frame = maxi(Engine.max_physics_steps_per_frame, steps.to_int())
	var scale3d := OS.get_environment("SHOT_SCALE3D")
	if scale3d.is_valid_float():
		get_viewport().scaling_3d_scale = scale3d.to_float()
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	caption = Label.new()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.position = Vector2(300, 18)
	caption.size = Vector2(1000, 120)
	caption.add_theme_font_override("font", OrdanFonts.name_font())
	caption.add_theme_font_size_override("font_size", 30)
	caption.add_theme_color_override("font_color", Color("fff3d6"))
	caption.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.1))
	caption.add_theme_constant_override("outline_size", 10)
	layer.add_child(caption)
	var only := OS.get_environment("SA_ONLY").split(",", false)
	for cid: String in LIST:
		if only.is_empty() or cid in only:
			await _creature(cid)
	get_tree().quit()


func wait(s: float) -> void:
	for i in ceili(s * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func say(text: String) -> void:
	caption.text = "%s - %s" % [NAMES.get(who, who), text]
	print("beat ", who, " ", text)


func still(tag: String) -> void:
	if sheet == "":
		return
	await RenderingServer.frame_post_draw
	beat += 1
	get_viewport().get_texture().get_image().save_png(sheet.path_join("%s_%02d_%s.png" % [who, beat, tag]))


## A free camera on a 3/4 front view of the creature's drawn bounds (with the wizard's when not `close`), between it and him.
func frame(a: Creature, close := false) -> void:
	if cam == null:
		cam = Camera3D.new()
		cam.fov = 45.0
		d.yard.add_child(cam)
	cam.current = true
	for layer in d.yard.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	if not is_instance_valid(a):
		return
	var box := AABB(a.pos() - Vector3.ONE * 0.2, Vector3.ONE * 0.4)
	for p in a.parts:
		if is_instance_valid(p) and not (p as VoxelPart).severed:
			var h: Vector3 = (p as VoxelPart).half_ext
			box = box.merge(AABB((p as VoxelPart).global_position - h, h * 2.0))
	if not close:
		var p := d.player()
		box = box.merge(AABB(p - Vector3(0.4, 1.1, 0.4), Vector3(0.8, 2.0, 0.8)))
	var center := box.get_center()
	var toward := d.player() - a.pos()
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.01 else Vector3.BACK
	var dir := toward.rotated(Vector3.UP, deg_to_rad(-60.0 if not close else 35.0))
	dir = (dir * cos(deg_to_rad(18.0)) + Vector3.UP * sin(deg_to_rad(18.0))).normalized()
	var r := maxf(box.size.length() * 0.5, 0.35) * 1.15
	var dist := r / sin(deg_to_rad(cam.fov * 0.5))
	cam.near = 0.05
	cam.global_position = center + dir * dist
	cam.look_at(center, Vector3.UP)


func place(a: Creature, m: float, y := -1.0) -> void:
	var p := d.player()
	var off := a.pos() - p
	off.y = 0.0
	off = off.normalized() if off.length() > 0.01 else Vector3.FORWARD
	var at := p + off * m
	at.y = a.pos().y if y < 0.0 else y
	a.set_pose(Transform3D(a.torso.global_basis, at))
	a.torso.linear_velocity = Vector3.ZERO


func hold(a: Creature) -> void:
	a.moves.cur = {}
	a.telegraph = 0.0
	for id: String in a.moves.list:
		a.moves.ready_at[id] = INF


func run(a: Creature, id: String, slow := false) -> void:
	if not is_instance_valid(a) or not a.alive:
		return
	var b: SmallABrain = a.brain
	a.moves.cur = {}
	a.moves.ready_at.clear()
	a.telegraph = 0.0
	b.target = b.wiz()
	Engine.time_scale = 0.5 if slow else 1.0
	say("%s: tell, strike, recover%s" % [id.replace("_", " "), " (x0.5)" if slow else ""])
	if not b.start(id):
		Engine.time_scale = 1.0
		return
	var n := 0
	while is_instance_valid(a) and a.moves.busy() and n < 600:
		await get_tree().physics_frame
		n += 1
		if n == 20:
			await still(id + ("_slow" if slow else ""))
	await wait(0.35)
	Engine.time_scale = 1.0
	if is_instance_valid(a):
		hold(a)


func hit(a: Creature, school: String, J: float, kind := "blunt") -> void:
	if not is_instance_valid(a) or not a.alive:
		return
	var shot := a.pos() - d.player()
	shot.y = 0.0
	shot = shot.normalized() if shot.length() > 0.01 else Vector3.FORWARD
	var ev := HitEvent.new()
	ev.school = school
	ev.kind = kind
	ev.mass_kg = J / 30.0
	ev.velocity = shot * 30.0
	ev.normal = -shot
	ev.point = a.pos() - shot * a.extent.z * 0.4
	d.yard.hits.push(ev, a, a.torso, J)


## The distance each move is shown from.
func dist_for(a: Creature, id: String) -> float:
	var r: Array = a.moves.list[id].range_m
	return clampf(lerpf(float(r[0]), float(r[1]), 0.6), 0.7, 7.0)


func _creature(cid: String) -> void:
	who = cid
	beat = 0
	d = CreatureDirector.open(self, CreatureDirector.index_of(cid), false)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	cam = null
	await wait(0.4)
	var a: Creature = d.active[0]
	for b: Creature in d.active.duplicate():
		if b != a:
			d.defeat(b, false)
	var brain: SmallABrain = SmallABrain.wire(a, "hard")
	if cid == "ink_drops":
		a.memory.state = "seek"
	place(a, 3.5, a.pos().y)
	hold(a)
	frame(a, true)
	say("idle")
	await wait(1.2)
	await still("idle")
	say("moving")
	frame(a)
	await wait(1.8)
	await still("move")
	var forms := [""]
	if cid == "foldling_crane":
		forms = ["foldling_crane", "foldling_frog", "foldling_box"]
	for form: String in forms:
		if form != "" and a.model_id != form:
			CreatureDirector.Chapter._fold(a, form, true)
			say("folds to a " + form.trim_prefix("foldling_"))
			await wait(1.0)
		for id: String in brain.allowed():
			if form != "" and not id.begins_with(String(FoldlingBrain.FORMS.get(form, ""))):
				continue
			if not is_instance_valid(a) or not a.alive:
				break
			if cid == "ink_drops":
				CreatureDirector.Chapter._ink_size(a, 4 if id == "ink_wave" else 1)
				a.memory.state = "seek"
			for slow in [false, true]:
				place(a, dist_for(a, id), a.pos().y if cid != "star_grain" else 1.65)
				frame(a)
				await wait(0.2)
				await run(a, id, slow)
				if not is_instance_valid(a) or not a.alive:
					break
	if not is_instance_valid(a) or not a.alive:
		await _close()
		return
	place(a, 3.0, a.pos().y)
	frame(a, true)
	say("hurt: a fire Bolt")
	hit(a, "fire", a.react_mass() * 0.6)
	await wait(0.2)
	await still("hurt")
	await wait(1.2)
	if is_instance_valid(a) and a.alive:
		say("knockdown and get-up: a great earth Bolt")
		hold(a)
		hit(a, "earth", a.react_mass() * 6.0)
		await wait(0.4)
		await still("down")
		await wait(CreatureReactData.f("down_s") + CreatureReactData.f("getup_s") + 0.4)
		await still("getup")
	if is_instance_valid(a) and a.alive:
		say("12 m: the duel camera")
		cam.current = false
		for layer in d.yard.find_children("*", "CanvasLayer", true, false):
			layer.visible = true
		caption.get_parent().visible = true
		place(a, 12.0, a.pos().y if cid != "star_grain" else 1.65)
		var ids := brain.allowed()
		await wait(0.3)
		await still("12m")
		if not ids.is_empty():
			await run(a, ids[0])
		await wait(0.5)
	if is_instance_valid(a) and a.alive:
		place(a, 3.0, a.pos().y)
		frame(a, true)
		say("death")
		d.defeat(a)
		await wait(0.3)
		await still("death")
		await wait(1.8)
	await _close()


func _close() -> void:
	if d != null and is_instance_valid(d.yard):
		d.yard.queue_free()
		await get_tree().process_frame
		await get_tree().physics_frame
	d = null
	cam = null

extends Node
## The check reel of the built group "small B" (Mana Leech, Lantern Eater, Glyph Moth, Wandering Echo, Alchemy Toad, Living Bell) from the
## real trial room (the Courtyard, the director, Jolt bodies, the creatures' own brains, spells through the director's impact path).
## Graphical runs only, one creature per process (memory):
##   SHOT_ONLY=<cid> godot --path . --resolution 1600x900 --fixed-fps 30 --write-movie <file.avi> -- --probe beast_shots_small_b
## Per creature: idle, move, every attack with its tell in real time and again slowed x2, a hurt, a knockdown and its get-up, one 12 m
## duel-view shot, then a death by its own counter. Captions are for the reviewer (not game text). Each segment prints
## "SEG <cid> <label> <frame>" so the contact sheet can pick its frames. The room plays the "normal" tier so every attack is in the reel.

const NAMES := {"mana_leech": "Mana Leech", "lantern_eater": "Lantern Eater", "glyph_moth": "Glyph Moth",
	"wandering_echo": "Wandering Echo", "alchemy_toad": "Alchemy Toad", "living_bell": "Living Bell"}
## Attacks filmed apart from the loop (they change the body for good): the bell's fall and roll come after its knockdown.
const LATE := {"living_bell": ["fall", "roll_over"]}

var d: CreatureDirector
var cid := ""
var cam: Camera3D
var caption: Label
var frame := 0
var pen_moving := false


func _ready() -> void:
	cid = OS.get_environment("SHOT_ONLY")
	if DisplayServer.get_name() == "headless" or not NAMES.has(cid):
		push_error("beast_shots_small_b needs a window and SHOT_ONLY=<cid>")
		get_tree().quit(1)
		return
	Engine.max_physics_steps_per_frame = maxi(Engine.max_physics_steps_per_frame, 8)
	var scale3d := OS.get_environment("SHOT_SCALE3D")
	if scale3d.is_valid_float():
		get_viewport().scaling_3d_scale = scale3d.to_float()
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	caption = Label.new()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(200, 18)
	caption.size = Vector2(1200, 90)
	caption.add_theme_font_override("font", OrdanFonts.name_font())
	caption.add_theme_font_size_override("font_size", 34)
	caption.add_theme_color_override("font_color", Color("fff3d6"))
	caption.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.1))
	caption.add_theme_constant_override("outline_size", 10)
	layer.add_child(caption)
	await _reel()
	Engine.time_scale = 1.0
	if d != null and is_instance_valid(d.yard):
		d.yard.queue_free()
	await get_tree().process_frame
	get_tree().quit()


func _process(_dt: float) -> void:
	frame += 1


func _physics_process(_dt: float) -> void:
	if pen_moving and d != null and is_instance_valid(d.yard) and d.yard.caster.drawing:
		var ci = d.yard.caster
		ci.pen_to(ci.pen + Vector2(1.2, 0.9 * sin(float(Engine.get_physics_frames()) * 0.15)))


# ------------------------------------------------------------------------------------------------ helpers

func _wait(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _seg(label: String, text: String) -> void:
	caption.text = "%s  -  %s" % [NAMES[cid], text]
	print("SEG %s %s %d" % [cid, label, frame])


func _hud(on: bool) -> void:
	for layer in d.yard.find_children("*", "CanvasLayer", true, false):
		layer.visible = on


func _bounds(list: Array) -> AABB:
	var box := AABB()
	var first := true
	for a in list:
		if not is_instance_valid(a):
			continue
		for v: VisualInstance3D in a.find_children("*", "VisualInstance3D", true, false):
			if not v.is_visible_in_tree() or v is Light3D:
				continue
			var b := v.global_transform * v.get_aabb()
			if b.size.length() <= 0.0 or b.size.length() > 12.0:
				continue
			box = b if first else box.merge(b)
			first = false
	return box


## A 3/4 view on the creatures (and the wizard when it is close to him), eased toward its goal each frame when `ease` > 0.
func _frame(with_wizard := false, ease := 0.0) -> void:
	if cam == null:
		cam = Camera3D.new()
		cam.fov = 44.0
		d.yard.add_child(cam)
	cam.current = true
	var list: Array = d.active.duplicate() + d.fallen.duplicate()
	var box := _bounds(list)
	if with_wizard:
		var w := d.wizard.f.torso.global_position
		box = box.expand(w + Vector3.UP * 0.9).expand(w + Vector3.DOWN * 0.9)
	var center := box.get_center()
	var toward := d.player() - center
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.01 else Vector3.BACK
	var dir := toward.rotated(Vector3.UP, deg_to_rad(58.0))
	dir = (dir * cos(deg_to_rad(15.0)) + Vector3.UP * sin(deg_to_rad(15.0))).normalized()
	var r := maxf(box.size.length() * 0.5, 0.35)
	var dist := r / sin(deg_to_rad(cam.fov * 0.5)) * 1.05
	var goal := Transform3D(Basis.IDENTITY, center + dir * dist).looking_at(center, Vector3.UP)
	cam.near = 0.03
	cam.global_transform = goal if ease <= 0.0 else cam.global_transform.interpolate_with(goal, ease)


func _follow(seconds: float, with_wizard := false) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		if i % 2 == 0 and not d.active.is_empty():
			_frame(with_wizard, 0.08)


func _a() -> Creature:
	return d.active[0] if not d.active.is_empty() else null


func _block_all(a: Creature, except := "") -> void:
	for id: String in a.moves.list:
		if id != except:
			a.moves.ready_at[id] = 1e9


func _free_all(a: Creature) -> void:
	for id: String in a.moves.list:
		a.moves.ready_at[id] = a.moves.clock + 0.5


func _release_bolt(glyph := "M") -> void:
	var stroke := StrokeSynth.new(112).draw({"symbol": glyph, "ending": "bolt", "noise": 0.2, "size": 0.25,
			"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	d.caster._on_released(stroke, _a().pos() + Vector3(0.0, 0.4, 0.0) + (d.player() - _a().pos()).normalized().cross(Vector3.UP) * 1.5)


# ------------------------------------------------------------------------------------------------ the reel

func _reel() -> void:
	d = CreatureDirector.open(self, CreatureDirector.index_of(cid), false)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	await _wait(0.1)
	# the "normal" tier: respawn the room's creatures where they stood
	d.difficulty = "normal"
	var spots := []
	for a: Creature in d.active.duplicate():
		spots.append(a.home)
		d.defeat(a, false)
	for p: Vector3 in spots:
		d.spawn(cid, p)
	_hud(false)
	await _wait(0.2)
	_frame()
	var a := _a()
	# idle
	_seg("idle", "idle")
	a.stagger = 2.6
	await _follow(2.4)
	# move
	_seg("move", "moving (its own brain)")
	a.stagger = 0.0
	await _follow(3.0, true)
	# every attack, real time then slowed x2
	var ids: Array = a.moves.list.keys()
	for id: String in ids:
		if id in LATE.get(cid, []):
			continue
		for slow in [false, true]:
			await _attack(id, slow)
	_free_all(_a())
	Engine.time_scale = 1.0
	# hurt
	a = _a()
	if a == null:
		return
	if a.moves.busy():
		a.moves.interrupt("reel")
	_block_all(a)
	_seg("hurt", "hurt: a light stone bolt")
	var from := (a.pos() - d.player()).normalized()
	d.impact(a, "earth", "bolt", 0.35, a.pos() + Vector3.UP * a.extent.y * 0.2, from, "", "", 901)
	await _follow(1.6)
	# knockdown and get-up
	_seg("knockdown", "knockdown and get-up: an air burst")
	for k in [1.0, 1.8, 2.6]:
		if not is_instance_valid(a) or not a.alive:
			break
		d.impact(a, "air", "burst", k, a.pos() - from * 0.6, from, "", "", 902)
		if int(a.last_knock.get("tier", 0)) >= 2:
			break
		await _wait(0.2)
	var t := 0.0
	while t < 5.0 and is_instance_valid(a) and a.alive and (a.rx == null or a.rx.lying() or t < 1.5):
		await _follow(0.25)
		t += 0.25
	await _follow(0.8)
	if a == null or not is_instance_valid(a) or not a.alive:
		return
	for id: String in LATE.get(cid, []):
		await _attack(id, false)
	# the 12 m duel view (the HUD on, his eye height, an attack in real time)
	await _duel_view()
	# death
	await _death()


## Films `id` from a clean start: the others are held back, its setup made (a stroke, an orb, a swallowed spell, a release), its
## whole tell, strike and follow-through; `slow` plays it at half speed.
func _attack(id: String, slow: bool) -> void:
	var a := _a()
	if a == null or not a.alive:
		return
	Engine.time_scale = 1.0
	if a.moves.busy():
		a.moves.interrupt("reel")
	await _wait(0.4)
	_block_all(a, id)
	a.moves.ready_at[id] = 1e9
	var tell := a.moves.telegraph_of(id)
	_seg("%s%s" % [id, "_slow" if slow else ""], "%s  -  tell %.2f s  -  %s" % [id.replace("_", " "), tell, "slowed x2" if slow else "real time"])
	_frame(true)
	Engine.time_scale = 0.5 if slow else 1.0
	var started := false
	match [cid, id]:
		["glyph_moth", "line_bite"]:
			d.yard.caster.begin(d.yard.caster.wand_hand())
			d.yard.caster.pen_to(Vector2(800, 450))
			pen_moving = true
			a.moves.ready_at[id] = 0.0   # (the moth commits itself on the line clock)
		["glyph_moth", "orb_perch"], ["lantern_eater", "orb_gulp"]:
			d.set_meta("held_orb", {"school": "fire", "charge": 2.0, "size": "medium"})
		["wandering_echo", "echo"]:
			a.moves.ready_at[id] = 0.0
			_release_bolt()   # (it hears the release and re-draws it)
			started = true
		["alchemy_toad", "swallow_spit"]:
			d.impact(a, "water", "bolt", 0.3, a.part_target("head"), (a.pos() - d.player()).normalized(), "", "head", 777)
	if not started and not (cid == "glyph_moth" and id == "line_bite"):
		for i in 60:
			if a.moves.start(id, d.wizard.f):
				break
			await get_tree().physics_frame
	# the tell, the strike, the follow-through
	var limit := tell + 3.2
	var t := 0.0
	var seen := false
	while t < limit and is_instance_valid(a) and a.alive:
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		if Engine.get_physics_frames() % 2 == 0:
			_frame(true, 0.1)
		var cur := String(a.moves.cur.get("id", "")) if not a.moves.cur.is_empty() else ""
		if cur == id:
			seen = true
		elif seen and t > tell + 0.5:
			break
	await _follow(0.6, true)
	pen_moving = false
	if d.yard.caster.drawing:
		d.yard.caster.release()
	d.set_meta("held_orb", {})
	Engine.time_scale = 1.0


func _duel_view() -> void:
	var a := _a()
	_free_all(a)
	_hud(true)
	_seg("duel12", "duel view at 12 m (an attack in real time)")
	var toward := d.player() - a.pos()
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.01 else Vector3.BACK
	cam.fov = float(Tuning.f("camera.fov_deg"))
	var eye := a.pos() + toward * 12.0
	eye.y = d.wizard.f.torso.global_position.y + 0.9
	cam.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(a.pos() + Vector3.UP * 0.3, Vector3.UP)
	var first: String = a.moves.list.keys()[0]
	a.moves.ready_at[first] = 0.0
	a.moves.start(first, d.wizard.f)
	await _wait(3.2)
	_hud(false)
	cam.fov = 44.0


## Its own death: the counter its design names (the leech bursts on lightning, the moth burns, the echo shatters on a sound Nova,
## the toad's jar overloads, the bell's frozen clapper shatters, the eater is worn down while exposed); plain blows if it lives on.
func _death() -> void:
	_seg("death", "death: its counter")
	var list: Array = d.active.duplicate()
	for a: Creature in list:
		if not is_instance_valid(a) or not a.alive:
			continue
		if a.moves.busy():
			a.moves.interrupt("reel")
		var from := (a.pos() - d.player()).normalized()
		match cid:
			"mana_leech":
				d.impact(a, "lightning", "bolt", 0.6, a.pos(), from, "", "", 990)
			"glyph_moth":
				d.impact(a, "fire", "bolt", 0.4, a.pos(), from, "", "", 991 + list.find(a))
			"wandering_echo":
				d.impact(a, "sound", "nova", 0.8, a.pos(), from, "", "", 990)
			"alchemy_toad":
				for i in 3:
					d.impact(a, ["earth", "fire", "water"][i], "bolt", 0.4, a.part_target("head"), from, "", "head", 980 + i)
			"living_bell":
				d.impact(a, "ice", "bolt", 0.3, a.brain.call("striker"), Vector3.UP, "", "clapper", 990)
				await _follow(0.8)
				if a.alive:
					d.impact(a, "earth", "bolt", 0.8, a.brain.call("striker"), Vector3.UP, "", "clapper", 991)
			"lantern_eater":
				d.impact(a, "light", "bolt", 0.6, a.pos(), from, "", "", 990)
				for i in 30:
					if not a.alive:
						break
					d.impact(a, "fire", "bolt", 0.8, a.part_target("heart"), from, "", "heart", 1000 + i)
					await get_tree().physics_frame
		for i in 12:
			if not is_instance_valid(a) or not a.alive:
				break
			await _wait(0.1)
			if a.alive and i >= 5:
				d.impact(a, "earth", "bolt", 1.0, a.pos(), from, "", "", 1100 + i)
	await _follow(3.2)

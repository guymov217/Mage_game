extends Node
## Drawings of a special thing for each social map, for Guy to choose from BEFORE anything is built (Guy, 31 Dec). Not a suite
## and not a mechanic: the real court, the real wizards and a voxel model of the thing, all of them set where a drawing puts
## them (tools/map_things: python, which writes one .json and one .bin per picture) and photographed standing still.
##   THINGS_DIR=dir   the pictures' files (<name>.json, <name>.bin)     SHOT_DIR=dir  where the PNGs go
##   ONLY=lake,library_2   some maps or pictures only                   PLATES=1      each empty court from round its middle
##   DUMP=file        the two wizards' cells, for the drawing board's own quick preview
## Run: -- --probe map_things   (rendered; --fixed-fps 24)
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const LAYERS := 3        # the scenery's light and the wizards' key both fall on the thing

var out := OS.get_environment("SHOT_DIR")
var from := OS.get_environment("THINGS_DIR")
var only := OS.get_environment("ONLY").split(",", false)
var lens: Camera3D
var m: DuelMatch
var held := {}           # slot -> what the drawing says of him, kept every frame until the picture is taken
var grip := {}           # slot -> the wand in the frame of the forearm that holds it
var made: Array = []
var cube: ShaderMaterial
var clear: ShaderMaterial


func _ready() -> void:
	process_priority = 1000
	_run.call_deferred()


func _process(_dt: float) -> void:
	_hold()


func _run() -> void:
	get_viewport().disable_3d = true
	get_viewport().msaa_3d = Viewport.MSAA_4X
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	Engine.max_physics_steps_per_frame = 8
	var maps := {}
	for file in DirAccess.get_files_at(from):
		if not file.ends_with(".json"):
			continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from.path_join(file)))
		if not only.is_empty() and not String(d.map) in only and not String(d.name) in only:
			continue
		if not maps.has(d.map):
			maps[d.map] = []
		maps[d.map].append(d)
	for id: String in maps:
		var t0 := Time.get_ticks_msec()
		var list: Array = maps[id]
		list.sort_custom(func(a, b): return String(a.name) < String(b.name))
		await _open(id, int(list[0].get("players", 2)))
		print("THINGS %s open in %.1f s" % [id, (Time.get_ticks_msec() - t0) / 1000.0])
		if OS.get_environment("DUMP") != "" and m.court.wizards.size() > 1 and not FileAccess.file_exists(OS.get_environment("DUMP")):
			_dump(OS.get_environment("DUMP"))
		if OS.get_environment("PLATES") == "1":
			await _plates(id)
		_clear_bowl()
		for d: Dictionary in list:
			t0 = Time.get_ticks_msec()
			_stage(d)
			await _take(String(d.name), int(d.get("frames", 6)))
			_strike()
			print("THINGS %s in %.1f s" % [d.name, (Time.get_ticks_msec() - t0) / 1000.0])
		await Kit.close(self, m)
		held.clear()
		grip.clear()
	get_tree().quit()


## The court as a social room has it, stopped: nobody moves unless a drawing moves him.
func _open(id: String, players: int) -> void:
	get_viewport().disable_3d = true
	var looks := []
	for q in players:
		var look := LookData.random(90 + q)
		look.robe = ["wine", "deep_teal", "oat", "forest"][q]
		look.trim = LookData.nearest_trim(look.robe, look.trim)
		looks.append(look)
	looks[0] = LookData.preset("apprentice", "Dan")
	looks[0].merge({"robe": "wine", "trim": "old_gold", "lining": "ochre_grey", "band": "old_gold", "hair_c": "brown"}, true)
	looks[1] = LookData.preset("witch", "Maya")
	looks[1].merge({"face": "fair_long", "robe": "deep_teal", "trim": "parchment", "hat": "cone", "hair_c": "black", "lining": "green_grey", "band": "parchment", "sash": "night"}, true)
	m = Kit.start(self, {"mode": "net", "party": true, "dedicated": true, "headless": false, "probe": true, "arena": id, "players": players,
		"seed": 12, "round_s": 60.0, "final_test_at_s": 58.0, "room_looks": looks})
	await Kit.wait_phase(self, m, "bow", 900)
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	await Kit.wait_phase(self, m, "fight", 60)
	m.court.get_node("PartyRules").set_physics_process(false)
	for overlay: CanvasLayer in m.find_children("*", "CanvasLayer", true, false):
		overlay.visible = false
	await Kit.steps(self, 60)
	Pose.new().freeze(m, 0)
	for w: Wizard in m.court.wizards:
		w.f.make_puppet()
		var side := w.wand_side()
		grip[w.slot] = {"side": side, "rel": w.f.arm[side].fore.global_transform.affine_inverse() * w._wand.global_transform}
	if not is_instance_valid(lens):
		lens = Camera3D.new()
		lens.near = 0.05
		lens.far = 220.0
		lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(lens)
	lens.current = true
	print("THINGS wizards ", m.court.wizards.map(func(w: Wizard): return [w.slot, w.look.get("face"), w.wand_side(), w.f.torso.global_position]))


## The courtyard's own bowl and pedestal give their place to the drawing's (the basin stays).
func _clear_bowl() -> void:
	if m.court.structure == null or m.opts.arena != "courtyard":
		return
	for n: int in m.court.ids("fountain"):
		var b := m.court.block(n)
		if b == null:
			continue
		var box: AABB = b.global_transform * b.local_box
		print("FOUNTAIN ", n, " ", b.model, " ", box.position, " ", box.size)
		if box.get_center().y > 0.62 or box.size.y > 0.9:
			m.court.structure.draw.hide_block(n)
			b.visible = false
	if m.court.fountain.get_child_count() > 1:
		m.court.fountain.get_child(1).visible = false


func _xf(a: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(a[0], a[4], a[8]), Vector3(a[1], a[5], a[9]), Vector3(a[2], a[6], a[10])), Vector3(a[3], a[7], a[11]))


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _stage(d: Dictionary) -> void:
	held.clear()
	for w: Wizard in m.court.wizards:
		var who: Variant = d.wiz[w.slot] if w.slot < (d.wiz as Array).size() else null
		if not who is Dictionary:
			who = {"away": true}
		held[w.slot] = who
		if who.has("away"):
			for p: VoxelPart in w.f.parts:
				p.global_transform = Transform3D(Basis(), Vector3(200.0 + 3.0 * w.slot, -30.0, 200.0))
				p.reset_physics_interpolation()
			w._wand.global_transform = Transform3D(Basis(), Vector3(200.0, -30.0, 200.0))
			continue
		for part: String in who.parts:
			var p: VoxelPart = w.f.by_name[part]
			p.global_transform = _xf(who.parts[part])
			p.reset_physics_interpolation()
		w.f.state = "down"          # (no foot of his is levelled, no arm steadied)
		w.f.ground_level = float(who.get("ground", -50.0))
		if who.get("stands", false):
			w.f.state = "stand"
			w.f.ground_level = 0.0
		if who.get("wand") is Array:
			w._wand.global_transform = _xf(who.wand)
		else:
			w._wand.global_transform = w.f.arm[grip[w.slot].side].fore.global_transform * grip[w.slot].rel
		w._wand.reset_physics_interpolation()
		var look: Dictionary = w.f.head.fine.get("look", {})
		if not look.is_empty():
			look.ids = who.get("face", [])
			w.f.head.fine.erase("paints")
	_hold()
	# The things themselves.
	if cube == null:
		cube = ShaderMaterial.new()
		cube.shader = load("res://tests/map_things.gdshader")
		clear = ShaderMaterial.new()
		clear.shader = load("res://tests/map_things_clear.gdshader")
	var bytes := FileAccess.get_file_as_bytes(from.path_join(String(d.name) + ".bin"))
	var at := 0
	for g: Dictionary in d.groups:
		var n := int(g.n)
		if n == 0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		var box := BoxMesh.new()
		box.material = clear if g.get("clear", false) else cube
		mm.mesh = box
		mm.instance_count = n
		mm.buffer = bytes.slice(at, at + n * 80).to_float32_array()
		at += n * 80
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.layers = LAYERS
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		if g.get("clear", false) or not g.get("shadow", true):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		made.append(mi)
	for l: Dictionary in d.get("lights", []):
		var node: Light3D
		if l.type == "spot":
			var s := SpotLight3D.new()
			s.spot_range = float(l.range)
			s.spot_angle = float(l.get("angle", 35.0))
			s.spot_attenuation = 0.6
			s.spot_angle_attenuation = 0.7
			node = s
		elif l.type == "sun":
			node = DirectionalLight3D.new()
		else:
			var o := OmniLight3D.new()
			o.omni_range = float(l.range)
			node = o
		add_child(node)
		node.position = _v(l.at)
		if l.has("to"):
			node.look_at(_v(l.to), Vector3.UP if absf((_v(l.to) - _v(l.at)).normalized().y) < 0.98 else Vector3.RIGHT)
		node.light_color = Color(String(l.color))
		node.light_energy = float(l.energy)
		node.light_specular = float(l.get("specular", 0.4))
		node.shadow_enabled = bool(l.get("shadow", false))
		node.shadow_blur = 1.2
		if l.has("mask"):
			node.light_cull_mask = int(l.mask)
		made.append(node)
	for key: Array in d.get("hide", []):          # [x, z, r]: what stands there steps out of the picture
		for b in Breakable.all:
			if is_instance_valid(b) and m.court.is_ancestor_of(b) and Vector2(b.global_position.x - key[0], b.global_position.z - key[1]).length() < float(key[2]) \
					and not b in m.court.structure.blocks:
				b.visible = false
				made.append([b, true])
	for nm: String in d.get("hide_named", []):
		for n in m.court.find_children(nm, "Node3D", true, false):
			if n.visible:
				n.visible = false
				made.append([n, true])
	lens.global_position = _v(d.cam.at)
	lens.look_at(_v(d.cam.to), Vector3.UP.rotated(Vector3.BACK, deg_to_rad(float(d.cam.get("roll", 0.0)))))
	lens.fov = float(d.cam.fov)
	var a := CameraAttributesPractical.new()
	if d.cam.has("far_blur"):
		var fb: Array = d.cam.far_blur
		a.dof_blur_far_enabled = true
		a.dof_blur_far_distance = float(fb[0])
		a.dof_blur_far_transition = float(fb[1])
		a.dof_blur_amount = float(fb[2])
	a.exposure_multiplier = float(d.cam.get("exposure", 1.0))
	lens.attributes = a
	lens.current = true


func _strike() -> void:
	for x: Variant in made:
		if x is Array:
			if is_instance_valid(x[0]):
				x[0].visible = true
		else:
			(x as Node).queue_free()
	made.clear()


## What the game's own frame would put back: the hat on its head, the wand drawn, his face at rest.
func _hold() -> void:
	if not is_instance_valid(m) or not is_instance_valid(m.court):
		return
	for slot: int in held:
		var w: Wizard = m.court.wizards[slot]
		var who: Dictionary = held[slot]
		if not is_instance_valid(w) or not is_instance_valid(w.f):
			continue
		var gone: bool = who.has("away")
		if is_instance_valid(w._wand_draw):
			w._wand_draw.visible = not gone and String(who.get("wand", "hand") if not who.get("wand") is Array else "") != "none"
		for glow: Variant in [w._tip_light, w._tip_orb]:
			if is_instance_valid(glow):
				glow.visible = not gone and who.get("glow", false)
		if gone:
			continue
		if is_instance_valid(w.hat) and is_instance_valid(w.hat.mi):
			var h := w.hat
			var where: Variant = who.get("hat", "on")
			h.mi.visible = not (where is String and where == "none")
			if where is Array:
				h.flown = true
				h.head.draw_with.erase(h.mi)
				h.mi.global_transform = _xf(where)
			else:
				h.flown = false
				if not h.head.draw_with.has(h.mi):
					h.head.draw_with.append(h.mi)
		var mood := int(who.get("mood", 0))
		FineHead.mood(w.f.head, (mood & 1) != 0, (mood & 2) != 0, int(who.get("talk", 0)), (mood & 4) != 0)


func _take(label: String, frames: int) -> void:
	for i in 3:
		await get_tree().process_frame
	get_viewport().disable_3d = false
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(label + ".png"))
	get_viewport().disable_3d = true


## The empty court from round its middle, to choose the drawing's side of it.
func _plates(id: String) -> void:
	lens.attributes = null
	for i in 6:
		var a := TAU * i / 6.0
		lens.fov = 50.0
		lens.global_position = Vector3(sin(a) * 5.6, 1.5, cos(a) * 5.6)
		lens.look_at(Vector3(0, 1.25, 0))
		await _take("plate_%s_%d" % [id, i], 3)
	lens.global_position = Vector3(0.01, 14.0, 0)
	lens.look_at(Vector3.ZERO, Vector3.FORWARD)
	await _take("plate_%s_top" % id, 3)
	var list := []
	for b in Breakable.all:
		if is_instance_valid(b) and m.court.is_ancestor_of(b):
			var box: AABB = b.global_transform * b.local_box
			if box.end.y > 0.12 and Vector2(box.get_center().x, box.get_center().z).length() < 9.0:
				list.append([b.model, [box.position.x, box.position.y, box.position.z], [box.size.x, box.size.y, box.size.z]])
	var f := FileAccess.open(out.path_join("blocks_%s.json" % id), FileAccess.WRITE)
	f.store_string(JSON.stringify(list))


## Every wizard's drawn cells and meshes, in the frame of the part that carries them.
func _dump(path: String) -> void:
	var heads := []
	var body := PackedByteArray()
	for w: Wizard in m.court.wizards.slice(0, 2):
		for p: VoxelPart in w.f.parts:
			var nodes := []
			for x: Variant in [p.mmi, p.skin] + p.draw_with:
				if x is GeometryInstance3D and is_instance_valid(x) and not nodes.has(x):
					nodes.append(x)
			for x: GeometryInstance3D in nodes:
				if not x.visible or x.layers == 0:
					continue
				if x is MultiMeshInstance3D:
					var mm: MultiMesh = x.multimesh
					var n := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
					var rows := PackedFloat32Array()
					var size: Vector3 = mm.mesh.get_aabb().size
					for i in n:
						var t := mm.get_instance_transform(i)
						var c := mm.get_instance_color(i) if mm.use_colors else Color.WHITE
						rows.append_array([t.origin.x, t.origin.y, t.origin.z, t.basis.x.length() * size.x, t.basis.y.length() * size.y, t.basis.z.length() * size.z, c.r, c.g, c.b])
					heads.append({"slot": w.slot, "part": p.part_name, "node": String(x.name), "kind": "cells", "n": n, "hat": is_instance_valid(w.hat) and x == w.hat.mi, "at": body.size()})
					body.append_array(rows.to_byte_array())
				elif x is MeshInstance3D and x.mesh != null:
					for s in x.mesh.get_surface_count():
						var arr: Array = x.mesh.surface_get_arrays(s)
						var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
						var ix: Variant = arr[Mesh.ARRAY_INDEX]
						var tri := PackedVector3Array()
						if ix is PackedInt32Array and ix.size() > 0:
							for i in ix:
								tri.append(v[i])
						else:
							tri = v
						var mat: Material = x.material_override if x.material_override != null else x.mesh.surface_get_material(s)
						var col := (mat as StandardMaterial3D).albedo_color if mat is StandardMaterial3D else Color(0.6, 0.4, 0.3)
						heads.append({"slot": w.slot, "part": p.part_name, "node": String(x.name), "kind": "mesh", "n": tri.size(), "color": [col.r, col.g, col.b], "at": body.size()})
						body.append_array(tri.to_byte_array())
	var info := {"items": heads, "parts": {}}
	for w: Wizard in m.court.wizards.slice(0, 2):
		var rows := {}
		for p: VoxelPart in w.f.parts:
			rows[p.part_name] = {"pa": [p.pa.x, p.pa.y, p.pa.z], "ca": [p.ca.x, p.ca.y, p.ca.z], "parent": "" if p.parent_part == null else p.parent_part.part_name,
				"half": [p.half_ext.x, p.half_ext.y, p.half_ext.z], "rest": _row(p.global_transform)}
		info.parts[str(w.slot)] = rows
		info["wand%d" % w.slot] = {"side": grip[w.slot].side, "rel": _row(grip[w.slot].rel), "top": w._wand.to_local(w._wand.tip_world()).y}
	var f := FileAccess.open(path, FileAccess.WRITE)
	var text := JSON.stringify(info).to_utf8_buffer()
	f.store_32(text.size())
	f.store_buffer(text)
	f.store_buffer(body)
	print("THINGS dump ", path, " ", body.size())


func _row(t: Transform3D) -> Array:
	return [t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z]

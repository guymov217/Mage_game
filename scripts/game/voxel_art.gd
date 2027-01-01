class_name VoxelArt
extends RefCounted
## The arena's voxel art: models made by tools/gen_voxel_art.py (art/voxel/*.glb). Each surface
## of a model is named after its material and voxel size ("stone@10"); here every surface gets
## the voxel shader with that material's settings. Models are loaded once and copied after
## (the copies share their meshes).

const DIR := "res://art/voxel/"

## Shading per material: grain (per-voxel colour noise), roughness, metallic, specular,
## emission, flicker.
const KINDS := {
	"stone": [0.07, 0.92, 0.0, 0.35, 0.0, 0.0],
	"marble": [0.04, 0.5, 0.0, 0.55, 0.0, 0.0],
	"plaster": [0.05, 0.88, 0.0, 0.3, 0.0, 0.0],
	"wood": [0.1, 0.82, 0.0, 0.3, 0.0, 0.0],
	"iron": [0.1, 0.45, 0.75, 0.5, 0.0, 0.0],
	"bronze": [0.08, 0.36, 0.85, 0.5, 0.0, 0.0],
	"gold": [0.05, 0.26, 1.0, 0.5, 0.0, 0.0],
	"cloth": [0.06, 1.0, 0.0, 0.2, 0.0, 0.0],
	"terracotta": [0.08, 0.78, 0.0, 0.35, 0.0, 0.0],
	"straw": [0.16, 1.0, 0.0, 0.2, 0.0, 0.0],
	"ember": [0.25, 0.9, 0.0, 0.2, 4.0, 1.0],
	"glow": [0.02, 0.08, 0.0, 0.8, 0.0, 0.0],
	"rust": [0.14, 0.96, 0.1, 0.22, 0.0, 0.0],   # iron gone to rust, bronze gone green: dull, rough
	"ice": [0.03, 0.1, 0.0, 0.9, 0.22, 0.0],     # (Ordan) a spell's ice: glassy, a faint cold light of its own at night
}

static var _templates := {}
static var _materials := {}
## (Ordan) A sliced map asset's files (tools/slice_map_art.py), read once: file -> {node name: node}, and for its pieces
## file -> {block: [piece nodes]}. A model "ac_court_e03:b0042" is node b0042 of ac_court_e03_blocks.glb; "...:b0042_chunks"
## its pieces in ac_court_e03_chunks.glb (named without the block's prefix); "...:cell0007" a draw cell of _cells.glb.
static var _files := {}

## Templates are parentless Nodes, unlike their in-world copies. Keep them
## between rooms, then free them before the renderer shuts down.
static func _release_templates() -> void:
	for template: Node3D in _templates.values():
		template.free()
	_templates.clear()
	# Sliced maps also keep the original scenes from which the templates were copied.
	for file: Dictionary in _files.values():
		if is_instance_valid(file.root):
			file.root.free()
	_files.clear()
	_materials.clear()

## A material by its surface name ("stone@10": stone, 10 cm voxels).
static func material(tag: String) -> ShaderMaterial:
	if _materials.has(tag):
		return _materials[tag]
	var kind := tag.get_slice("@", 0)
	if not KINDS.has(kind) and CourtyardDressing.ENV_KINDS.has(kind):
		# (Ordan) the environment's own surfaces (slate, brass, glass, puddle, leaf, lamp...) wherever they are drawn: a
		# sliced wall block, its pieces, a prop.
		var em := CourtyardDressing.env_material(tag)
		_materials[tag] = em
		return em
	var cm := float(tag.get_slice("@", 1)) if tag.contains("@") else 10.0
	var k: Array = KINDS.get(kind, KINDS.stone)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/voxel_ice.gdshader" if kind == "ice" else "res://shaders/voxel.gdshader")   # (Ordan: ice is seen through)
	m.set_shader_parameter("voxel_size", cm / 100.0)
	m.set_shader_parameter("grain", k[0])
	m.set_shader_parameter("roughness", k[1])
	if kind != "ice":
		m.set_shader_parameter("metallic", k[2])
	m.set_shader_parameter("specular", k[3])
	m.set_shader_parameter("emission", k[4])
	if kind != "ice":
		m.set_shader_parameter("flicker", k[5])
	_materials[tag] = m
	return m

## A fresh copy of a model, or null when its file is missing.
static func make(name_: String) -> Node3D:
	var t: Node3D = _templates.get(name_)
	if t == null:
		t = _load(name_)
		if _templates.is_empty():
			var tree := Engine.get_main_loop() as SceneTree
			if tree != null and not tree.root.tree_exiting.is_connected(_release_templates):
				tree.root.tree_exiting.connect(_release_templates, Object.CONNECT_ONE_SHOT)
		if t == null:
			return null  # A missing part may still have cached its source scene.
		_templates[name_] = t
	return t.duplicate()

## A model's meshes, by node name (for the bowl, cut into sectors).
static func meshes(name_: String) -> Array:
	var out := []
	var n := make(name_)
	if n == null:
		return out
	for mi in _mesh_instances(n):
		out.append(mi.mesh)
	n.free()
	return out

static func _load(name_: String) -> Node3D:
	if name_.contains(":"):
		return _load_part(name_)
	var path := DIR + name_ + ".glb"
	var root: Node3D = null
	if ResourceLoader.exists(path):
		var ps: PackedScene = load(path)
		if ps:
			root = ps.instantiate() as Node3D
	if root == null:
		# A checkout never opened in the editor: read the file itself.
		var abs_path := ProjectSettings.globalize_path(path)
		if not FileAccess.file_exists(abs_path):
			push_warning("voxel art missing: " + path)
			return null
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(abs_path, st) != OK:
			return null
		root = doc.generate_scene(st) as Node3D
	for mi in _mesh_instances(root):
		var mesh: Mesh = mi.mesh
		for i in mesh.get_surface_count():
			var sm := mesh.surface_get_material(i)
			mi.set_surface_override_material(i, material(sm.resource_name if sm else "stone@10"))
		# Voxel silhouettes do not survive mesh simplification; keep the full model.
		mi.lod_bias = 128.0
	return root

## The file model `name_` is read from, and whether it has been read already (PartySmash.warm reads what is about to break ahead).
static func path_of(name_: String) -> String:
	if not name_.contains(":"):
		return DIR + name_ + ".glb"
	var node := name_.get_slice(":", 1)
	return DIR + name_.get_slice(":", 0) + ("_chunks" if node.ends_with("_chunks") else ("_cells" if node.begins_with("cell") else "_blocks")) + ".glb"


static func has_read(name_: String) -> bool:
	return _templates.has(name_) or _files.has(path_of(name_).get_file().get_basename())


## (Ordan) A part of a sliced asset (see _files): a Node3D holding copies of the part's nodes.
static func _load_part(name_: String) -> Node3D:
	var asset := name_.get_slice(":", 0)
	var node := name_.get_slice(":", 1)
	var pieces := node.ends_with("_chunks")
	var file := asset + ("_chunks" if pieces else ("_cells" if node.begins_with("cell") else "_blocks"))
	if not _files.has(file):
		var whole := _load(file)
		var idx := {}
		var by_block := {}
		if whole != null:
			for ch in whole.get_children():
				var nm := String(ch.name)
				idx[nm] = ch
				if file.ends_with("_chunks"):
					var b := nm.get_slice("_", 0)
					if not by_block.has(b):
						by_block[b] = []
					(by_block[b] as Array).append(ch)
		_files[file] = {"root": whole, "idx": idx, "by": by_block}
	var f: Dictionary = _files[file]
	var root := Node3D.new()
	root.name = name_.replace(":", "_")
	if pieces:
		for ch in (f.by as Dictionary).get(node.trim_suffix("_chunks"), []):
			var d := (ch as Node).duplicate()
			d.name = String(ch.name).substr(String(ch.name).find("_") + 1)
			root.add_child(d)
	elif (f.idx as Dictionary).has(node):
		root.add_child(((f.idx as Dictionary)[node] as Node).duplicate())
	if root.get_child_count() == 0:
		root.free()
		return null
	return root


static func _mesh_instances(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_mesh_instances(c))
	return out

## Puts a copy of a model under `parent` at `pos`, turned `yaw` about the vertical. Its front
## (+z in the model) faces the way yaw points it. Returns the copy (or null).
static func place(parent: Node, name_: String, pos: Vector3, yaw := 0.0) -> Node3D:
	var n := make(name_)
	if n == null:
		return null
	parent.add_child(n)
	n.position = pos
	n.rotation.y = yaw
	return n

## Makes a placed model solid: a static box the size of its meshes, on the world layer, so a
## man walks into the smithy and the market stall instead of through them. `shrink` trims the
## box all round (a hearth's overhanging roof should not stop him a yard out).
static func solid(n: Node3D, shrink := 0.1) -> StaticBody3D:
	if n == null:
		return null
	var box := AABB()
	var first := true
	for mi in _mesh_instances(n):
		if mi.mesh == null:
			continue
		var local: Transform3D = n.global_transform.affine_inverse() * mi.global_transform if n.is_inside_tree() else mi.transform
		var ab: AABB = local * mi.mesh.get_aabb()
		box = ab if first else box.merge(ab)
		first = false
	if first:
		return null
	box = box.grow(-shrink)
	if box.size.x <= 0.05 or box.size.z <= 0.05 or box.size.y <= 0.05:
		return null
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box.size
	cs.shape = bs
	cs.position = box.get_center()
	body.add_child(cs)
	n.add_child(body)
	return body

## The yaw that turns a model's front (+z) toward the arena's middle from `pos`.
static func facing_centre(pos: Vector3) -> float:
	return atan2(-pos.x, -pos.z)

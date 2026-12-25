extends SceneTree
## The people tools/gen_academy_people.py sculpted, as the meshes the game loads:
##   godot --headless --path . --script res://tools/bake_academy_people.gd -- IN_DIR [id ...]   -> art/people/<id>.res
## One surface a person. Its coarser levels are index lists over the same vertices: Godot draws the one whose voxels are too
## small to see from there (data/academy_people.json "level_edge_m").
const OUT := "res://art/people/"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/academy_people.json"))
	var edges: Array = data.level_edge_m
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for file in DirAccess.get_files_at(args[0]):
		var id := file.get_basename()
		if file.get_extension() != "bin" or (args.size() > 1 and not args.slice(1).has(id)):
			continue
		var mesh := bake(FileAccess.open(args[0].path_join(file), FileAccess.READ), edges, int(data.shade_level))
		var err := ResourceSaver.save(mesh, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS)
		print("%s: %d verts, %d tris, error %d" % [id, mesh.surface_get_array_len(0), mesh.surface_get_array_index_len(0) / 3, err])
	quit()


func bake(f: FileAccess, edges: Array, shade: int) -> ArrayMesh:
	var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var lat := PackedByteArray()
	var bone := PackedByteArray()
	var col := PackedColorArray()
	var index := PackedInt32Array()
	var lods := {}
	for i in (head.levels as Array).size():
		var n := int(head.levels[i][0])
		var from := pos.size()
		pos.append_array(_vec(f.get_buffer(n * 12)))
		nrm.append_array(_vec(f.get_buffer(n * 12)))
		lat.append_array(f.get_buffer(n * 4))
		var c := f.get_buffer(n * 4)
		for j in n:
			col.append(Color8(c[j * 4], c[j * 4 + 1], c[j * 4 + 2], 255))
		bone.append_array(f.get_buffer(n * 4))
		var tri := f.get_buffer(int(head.levels[i][1]) * 4).to_int32_array()
		for j in tri.size():
			tri[j] += from
		if i == 0:
			index = tri
		else:
			lods[float(edges[i - 1])] = tri
	var grow := float(head.tall) * 0.22                 # (room for a raised arm: the box is what is culled)
	var mesh := _mesh([pos, nrm, col, lat, bone, index], lods, grow)
	# The shadow's own mesh: one coarse level, nothing else.
	var a := 0
	for i in shade:
		a += int(head.levels[i][0])
	var b := a + int(head.levels[shade][0])
	var only := PackedInt32Array()
	for i: int in lods[float(edges[shade - 1])]:
		only.append(i - a)
	mesh.set_meta("shade", _mesh([pos.slice(a, b), nrm.slice(a, b), col.slice(a, b), lat.slice(a * 4, b * 4), bone.slice(a * 4, b * 4), only], {}, grow))
	mesh.set_meta("arms", int(head.arms))
	for k: String in ["shoulder", "elbow", "wrist", "shoulder2", "elbow2", "wrist2", "neck", "eye", "tip", "hold", "lamp"]:
		if not head.has(k):
			continue
		mesh.set_meta(k, Vector3(head[k][0], head[k][1], head[k][2]))
	mesh.set_meta("tall", float(head.tall))
	return mesh


static func _mesh(from: Array, lods: Dictionary, grow: float) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var kinds := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_INDEX]
	for i in kinds.size():
		arrays[kinds[i]] = from[i]
	var mesh := ArrayMesh.new()
	var flags := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
		| Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, flags)
	mesh.custom_aabb = mesh.get_aabb().grow(grow)
	return mesh


static func _vec(b: PackedByteArray) -> PackedVector3Array:
	var a := b.to_float32_array()
	var out := PackedVector3Array()
	out.resize(a.size() / 3)
	for i in out.size():
		out[i] = Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2])
	return out

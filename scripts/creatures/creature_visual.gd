extends Node3D
## Physical cells and animated rigid sections share one rest-space coordinate system.
## All offsets below are cosmetic. Only the director advances time.

const ART := "res://art/creatures/"
const NEIGHBORS := [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]
const SURFACE := """
shader_type spatial;
uniform sampler2D removed_map : filter_nearest, repeat_disable;
uniform ivec3 dims;
uniform vec3 origin;
uniform float unit_m;
uniform float metal;
uniform float gloss;
uniform float luminous;
instance uniform vec4 effects;
varying vec3 cell;
void vertex() {
    cell = (VERTEX + origin) / unit_m - NORMAL * 0.125;
}
void fragment() {
    ivec3 p = clamp(ivec3(floor(cell)),ivec3(0),dims-ivec3(1));
    int i = p.x + dims.x*(p.y + dims.y*p.z);
    if (texelFetch(removed_map,ivec2(i%1024,i/1024),0).r > 0.5) { discard; }
    vec3 base = COLOR.rgb;
    if (effects.z > 0.0) {
        base = mix(base, vec3(0.036,0.072,0.16), effects.z * 0.8);
    } else if (effects.z < 0.0) {
        base = mix(base, vec3(0.024,0.019,0.016), -effects.z * 0.88);
    }
    ALBEDO = base;
    METALLIC = metal;
    ROUGHNESS = effects.z < 0.0 ? 0.94 : gloss;
    float edge = pow(1.0-max(0.0,dot(VIEW,NORMAL)),2.5);
    EMISSION = base * luminous * effects.w
        + vec3(1.0,0.24,0.035) * (0.14+edge*1.15) * effects.x
        + vec3(0.64,0.81,1.0) * (effects.y+max(0.0,effects.z)*edge*0.7);
}
"""
static var _shader: Shader
static var _catalog: Dictionary
static var _indices: Dictionary

var cells: Dictionary[Vector3i, Color] = {}
var removed: Array[Vector3i] = []
var voxel_m: float
var _model: String
var _extent: Vector3
var _dims: Vector3i
var _ids := PackedByteArray()
var _parts: Array[MeshInstance3D] = []
var _rest: Array[Vector3] = []
var _names: Array[String] = []
var _slots: Dictionary[Vector3i,int] = {}
var _holes: Dictionary[int,bool] = {}
var _rim: Dictionary[Vector3i,bool] = {}
var _caps: Dictionary = {}
var _image: Image
var _texture: ImageTexture
var _flash := 0.0
var _release := 0.0
var _warning := false
var _fold_time := 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_unbind_surfaces()

func _unbind_surfaces() -> void:
	# Unbind overrides while the mesh still owns its shader materials.
	# The dummy renderer otherwise reads stale material RIDs on disposal.
	for old in _parts:
		if is_instance_valid(old):
			for surface in old.mesh.get_surface_count():
				old.set_surface_override_material(surface, null)

func load_art(key: String, extent: Vector3) -> void:
	var folding := _model.begins_with("foldling_") and key.begins_with("foldling_")
	if not folding:
		_holes.clear()
	_fold_time = 0.22 if folding else 0.0
	_unbind_surfaces()
	for old in _parts:
		remove_child(old)
		old.queue_free()
	_parts.clear()
	_rest.clear()
	_names.clear()
	_slots.clear()
	_caps.clear()
	_rim.clear()
	cells.clear()
	removed.clear()
	_model = key
	_extent = extent
	if _catalog.is_empty():
		for row in JSON.parse_string(FileAccess.get_file_as_string(ART + "catalog.json")):
			_catalog[row.id] = row
		_indices = JSON.parse_string(FileAccess.get_file_as_string(ART + "cell_parts.json"))
		_shader = Shader.new()
		_shader.code = SURFACE
	var info: Dictionary = _catalog[key]
	_names.assign(info.parts)
	voxel_m = float(info.voxel_m)
	var raw := FileAccess.get_file_as_bytes(ART + "voxels/" + key + ".vox")
	# export_models.py emits a single SIZE, XYZI and RGBA, in that order.
	_dims = Vector3i(raw.decode_u32(32), raw.decode_u32(40), raw.decode_u32(36))
	var n := raw.decode_u32(56)
	_ids = Marshalls.base64_to_raw(_indices[key]).decompress(n, FileAccess.COMPRESSION_DEFLATE)
	assert(n == _ids.size() and n == int(info.cell_count))
	_image = Image.create(1024, ceili(_dims.x*_dims.y*_dims.z / 1024.0), false, Image.FORMAT_R8)
	var palette: Array[Color] = []
	for i in 256:
		var off := 72 + n * 4 + i * 4
		palette.append(Color8(raw[off], raw[off+1], raw[off+2]))
	for i in n:
		var b := 60 + 4*i
		var grid := Vector3i(raw[b], raw[b+2], _dims.z-1-raw[b+1])
		_slots[grid] = i
		if _holes.has(i):
			_mark(grid)
		else:
			cells[grid] = palette[raw[b+3]-1]
	_texture = ImageTexture.create_from_image(_image)
	var scene: PackedScene = load(ART + "models/" + key + ".glb")
	var root := scene.instantiate()
	for part_id in _names:
		var mesh := root.find_child(part_id, true, false) as MeshInstance3D
		assert(mesh != null, key + "/" + part_id)
		mesh.owner = null
		mesh.get_parent().remove_child(mesh)
		add_child(mesh)
		mesh.position.y -= extent.y * 0.5
		_parts.append(mesh)
		_rest.append(mesh.position)
		for surface in mesh.mesh.get_surface_count():
			var src := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			var mat := ShaderMaterial.new()
			mat.shader = _shader
			mat.set_shader_parameter("unit_m", voxel_m)
			mat.set_shader_parameter("dims", _dims)
			mat.set_shader_parameter("origin", mesh.position + extent*0.5)
			mat.set_shader_parameter("removed_map", _texture)
			mat.set_shader_parameter("metal", src.metallic if src else 0.0)
			mat.set_shader_parameter("gloss", src.roughness if src else 0.7)
			mat.set_shader_parameter("luminous", 1.0 if src and src.emission_enabled else 0.0)
			mesh.set_surface_override_material(surface,mat)
	root.free()
	if not _holes.is_empty():
		_close_faces()
	transform = Transform3D.IDENTITY
	_flash = 0.0

func cell_count() -> int:
	return cells.size()

func _mark(p: Vector3i) -> void:
	var index := p.x + _dims.x * (p.y + _dims.y * p.z)
	_image.set_pixel(index % 1024, index / 1024, Color.WHITE)
	for side: Vector3i in NEIGHBORS:
		_rim[p + side] = true

func _center(p: Vector3i) -> Vector3:
	return (Vector3(p) + Vector3.ONE*0.5)*voxel_m - _extent*0.5

func carve(local_at: Vector3, radius: float) -> int:
	removed.clear()
	if cells.is_empty():
		return 0
	# Invert each wing/segment's pose once. Distances are tested with the actual
	# animated transforms so a blow to an orbiting mote follows the mote.
	var posed: Array[Transform3D] = []
	for i in _parts.size():
		posed.append(transform * _parts[i].transform.translated_local(-_rest[i]))
	var nearest := Vector3i.ZERO
	var best := INF
	var limit := radius * radius
	for p: Vector3i in cells:
		var i := _ids[_slots[p]]
		var d := local_at.distance_squared_to(posed[i] * _center(p))
		if d < best:
			nearest = p
			best = d
		if d <= limit:
			removed.append(p)
	# A hit on the rigid proxy can land in the gap between two actual fragments.
	if removed.is_empty():
		var center := posed[_ids[_slots[nearest]]] * _center(nearest)
		for p: Vector3i in cells:
			if center.distance_squared_to(posed[_ids[_slots[p]]] * _center(p)) <= limit:
				removed.append(p)
	for p in removed:
		_holes[_slots[p]] = true
		cells.erase(p)
		_mark(p)
	_texture.update(_image)
	_close_faces()
	_flash = 0.32
	return removed.size()

func _close_faces() -> void:
	# The GLB contains exterior faces only. Inset real, surviving neighbor
	# voxels just below those faces, in batches bound to the correct rigid part.
	var groups: Dictionary = {}
	for p: Vector3i in _rim:
		if cells.has(p):
			var id := _ids[_slots[p]]
			if not groups.has(id):
				groups[id] = []
			groups[id].append(p)
	for cap: MultiMeshInstance3D in _caps.values():
		cap.visible = false
	for id: int in groups:
		if not _caps.has(id):
			var material := StandardMaterial3D.new()
			material.vertex_color_use_as_albedo = true
			var cube := BoxMesh.new()
			cube.size = Vector3.ONE * voxel_m * 0.998
			cube.material = material
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.use_colors = true
			batch.mesh = cube
			var node := MultiMeshInstance3D.new()
			node.multimesh = batch
			_parts[id].add_child(node)
			_caps[id] = node
		var cap: MultiMeshInstance3D = _caps[id]
		cap.visible = true
		cap.multimesh.instance_count = groups[id].size()
		for j in groups[id].size():
			var p: Vector3i = groups[id][j]
			cap.multimesh.set_instance_transform(j, Transform3D(Basis.IDENTITY, _center(p)-_rest[id]))
			cap.multimesh.set_instance_color(j,cells[p].srgb_to_linear().darkened(0.18))

func _pivot(id: String) -> Vector3:
	var i := _names.find(id)
	return _rest[i] if i >= 0 else Vector3.ZERO


func animate(a, dt: float) -> void:
	var age: float = a.age
	var t: float = age + float(a.serial)*1.7
	var mem: Dictionary = a.memory
	var state: String = mem.get("state","")
	var charging: bool = a.telegraph > 0.0
	var wind := 0.0
	if charging:
		wind = 0.28 + 0.72 * clampf(1.0 - float(a.telegraph)/maxf(0.3,a.cfg.windup),0.0,1.0)
	elif _warning and a.stagger <= 0.0:
		_release = 1.0
	_warning = charging
	_release = move_toward(_release,0.0,dt*4.5)
	_flash = move_toward(_flash,0.0,dt*2.6)
	_fold_time = maxf(0.0,_fold_time-dt)
	var fire := _release*_release
	var frozen := 1.0 if state == "frozen" else (-1.0 if state == "dried" else 0.0)
	var breath := 1.0 + 0.13*sin(t*3.0)
	var rot := Vector3(-wind*0.09+fire*0.2,0.0,0.0)
	var stretch := Vector3.ONE
	var rise := 0.0
	var fold := 0.0
	var h := _extent.y
	if a.stagger > 0.0:
		rot.z += 0.06*sin(t*24.0)
	if _model.begins_with("foldling_"):
		if mem.get("fold_target","") != "":
			fold = clampf(1.0-(float(mem.fold_at)-age)/0.4,0.0,1.0)
		fold = maxf(fold,_fold_time/0.22)
		rot.y += fold*1.18
		stretch.x *= 1.0-0.55*fold
		stretch.z *= 1.0-0.25*fold
		if float(mem.get("burn_until",0.0))>age:
			wind = maxf(wind,0.35 + 0.14*sin(t*19.0))
	match _model:
		"ink_drop", "great_ink_drop", "ink_drops":
			# Compress before springing and ripple for 0.4 s upon landing.
			breath = 0.6 + 0.04 * roundf(3.5*sin(t*TAU/2.4))
			var hop := float(mem.get("hop",0.0))-age
			var landed := age-float(mem.get("flying_until",-2.0))
			var squash := 0.025*sin(8.0*t)
			if state == "coil":
				squash = 0.25
			elif state == "leap" or landed<0:
				squash = -0.15
			elif hop>0 and hop<0.12:
				squash = 0.25*(1.0-hop/0.12)
			elif landed<0.4:
				squash = 0.13*sin(3.0*TAU*landed)*(1.0-landed/0.4)
			if frozen != 0.0:
				squash = 0.0
			stretch = Vector3(1.0+0.56*squash,1.0-squash,1.0+0.56*squash)
			if state == "gather":
				stretch.z *= 1.26
			if _model == "great_ink_drop":
				stretch *= pow(float(mem.get("units",6))/6.0, 1.0/3.0)
			rot.x = 0.0
			rise = (stretch.y-1.0)*h*0.5
		"foldling_crane", "glyph_moth":
			rot.z = 0.13*sin(t*4.0)
			rot.x += 0.065*cos(t*7.0)
			rise = h*0.055*sin(t*7.0)
		"foldling_frog", "alchemy_toad":
			stretch.y += 0.035*cos(5*t)-0.22*wind+fire*0.16
			stretch.x += wind*0.12
			rise = (stretch.y-1.0)*h*0.5
		"foldling_box":
			stretch.y *= 1.0-0.12*wind
			rot.y += 0.1*sin(3*t)
		"foldling_sheet":
			rot.y += sin(t*3.0)*0.35
			rot.z = cos(t*4.0)*0.20
		"mana_leech":
			rot.x += 0.09*cos(t*6.2)
			if mem.get("attached",false):
				stretch *= 1.0+0.09*sin(t*10.0)
		"wandering_echo":
			rot.z += 0.2*sin(t*2.5)-0.36*wind
			stretch *= 1.0 - 0.15*wind + 0.16*fire
		"mirror_shard", "star_grain":
			rot.y += t*0.54
		"lantern_eater":
			rot.z += 0.05*sin(t*2.0)
		"open_tome":
			rot.y += 0.13*sin(t*1.7)
			rise = h*0.022*cos(t*2.0)
		"moth_mother":
			rot.z = 0.065*sin(t*1.4)
		"devouring_cloud":
			rot.z = sin(t*1.4)*0.1
			stretch *= (0.88 if mem.get("hungry",false) else 1.0+float(mem.get("charges",0))*0.07)
	transform = Transform3D(Basis.from_euler(rot).scaled_local(stretch), Vector3.UP*rise)

	for i in _parts.size():
		var node := _parts[i]
		var id := _names[i]
		var p := _rest[i]
		var pivot := p
		var offset := Vector3.ZERO
		var axis := Vector3.ZERO
		var size := Vector3.ONE
		var side := signf(p.x)
		var phase := float(i)*1.87
		var glint := breath
		match _model:
			"ink_drops":
				if id.begins_with("droplet"):
					offset.y += voxel_m * 0.35 * sin(t*5+phase)
			"glyph_moth":
				if id.contains("wing"):
					pivot = _pivot("ruff")
					var delay := 0.45 if id.begins_with("hind") else 0.0
					axis.y = side * (0.73*sin(38*t-delay)-0.25-0.45*wind)
				elif id.begins_with("feelers"):
					axis.z += 0.13*sin(10*t)*side
			"foldling_crane":
				if id.begins_with("wing"):
					pivot = _pivot("body")
					axis.z = side*(0.57*sin(t*8.3) - 0.19 + 0.44*wind - 0.65*fire + 0.65*fold)
				elif id == "neck_head":
					pivot = _pivot("body")
					axis.x = 0.08*cos(t*8.3) + fire*0.28
				elif id == "tail":
					axis.x = -0.13*cos(t*8.3)
			"foldling_sheet":
				pivot = Vector3.ZERO
				axis.y = side*(0.24*sin(t*6) + fold*1.15)
				axis.x = signf(p.y)*fold*0.9
			"foldling_frog":
				if id.begins_with("hind"):
					axis.x = -wind*0.35+0.5*fire
				elif id == "head":
					axis.x -= 0.06*cos(6*t)
			"wandering_echo":
				if id in ["rebound","afterimage","suspended_light"]:
					offset.x += h*0.055*cos(t*4+phase)
					offset.y += h*0.045*sin(t*3+phase)
					glint *= 1.0+0.45*sin(t*7)
				else:
					axis.z = 0.04*sin(t*3+phase)
			"mana_leech":
				if id.begins_with("ring"):
					var wave := t*9.0-float(id.right(2))*0.42
					offset.y += h*0.05*sin(wave)
					offset.x += h*0.05*cos(wave)
					size *= 1.0+0.065*sin(wave)
				elif id == "sucker":
					size *= 1.0+0.19*wind+0.09*sin(t*10)
			"rune_snake":
				var along := p.y/h + 0.5
				offset.x = h*along*0.067*sin(t*3.4-along*4.0)
				offset.z = h*along*0.055*(cos(t*3-along*4)-wind+fire*2)
				if id=="jaw":
					axis.x = wind*0.5
				elif id=="tongue":
					offset.z += 0.08*sin(t*20)
				elif id.begins_with("stone"):
					var link := int(mem.get("link",0))
					glint *= 2.7 if i==(1 if link==0 else 2+2*link) else 0.65
			"alchemy_toad":
				if id.begins_with("eye"):
					size.y = 1.0-0.9*pow(maxf(0.0,cos(t*2.8)),150.0)
				elif id=="jar":
					size *= 1.0+0.04*sin(6*t)+0.055*float(mem.get("meals",[]).size())
				elif id=="charm":
					axis.z = 0.19*sin(5*t)
			"mirror_shard":
				offset = p*(0.055*sin(t*4+phase)+0.25*wind-0.11*fire)
				axis.y = sin(t*2+phase)*0.3
			"root_lurker":
				if id != "root_fan":
					pivot = _pivot("root_fan")
					axis.z = 0.08*sin(t*2.5)
					axis.x = 0.11*cos(t*2.5)-0.26*wind+0.52*fire
			"living_bell":
				if id in ["shell","clapper","sound"]:
					pivot = _pivot("yoke")
					axis.z = 0.06*sin(t*2)+(wind+fire)*0.45*sin(age*11)
					if id == "clapper":
						axis.z -= 0.12*sin(t*3)+(wind+fire)*0.6*sin(age*11-0.4)
					if id == "sound":
						size *= 0.005 + wind*0.92 + fire
				elif id == "pennant":
					axis.x = 0.12*sin(t*3)
			"lantern_eater":
				if id == "snuffed_lantern":
					axis.z = 0.14*sin(t*3)
					offset.y = 0.04*cos(t*3)
				elif id not in ["cowl","hood_tip"]:
					pivot = _pivot("cowl")
					axis.x = 0.075*cos(t*3+phase)
					axis.z = 0.07*sin(t*3+phase)
			"star_grain":
				if id=="sun":
					size *= 1.0+0.12*sin(t*6)+wind*0.4
				else:
					pivot = _pivot("sun")
					var orbit := i/4
					axis.y = t*(0.35+orbit*0.24)
					axis.x = sin(t*1.6+orbit)*0.22
					size *= 1.0-wind*0.24+fire*0.23
			"open_tome":
				if id.ends_with("turning_leaf") and int(mem.get("stage",0))==0:
					pivot = _pivot("spine")
					var angle := side*(0.17*sin(t*2.1+phase)+wind*0.36)
					axis = Vector3(0.0,-0.73,0.68)*angle
				elif id=="bookmark":
					axis.z = 0.09*sin(4*t)
				elif id=="cast_sparks":
					offset.y = 0.15*sin(t*4)
			"forgotten_lecturer":
				if id in ["pointer","sleeve_right"]:
					pivot = _pivot("sleeve_right")
					axis.z = 0.2*sin(4*t)+wind*0.55-fire*0.35
				if id not in ["slate","proof","desk","easel"]:
					offset.y = 0.065*cos(t*2.2)
			"ink_whale":
				if id not in ["ink_pool","splash","drips"]:
					pivot = _pivot("ink_pool")
					axis.z = 0.08*sin(t*2.2)-wind*0.13
					axis.x = 0.14*sin(t*1.7)+fire*0.18
				else:
					glint *= 0.8+0.2*cos(t*5)
					if id!="ink_pool":
						offset.y = 0.18*sin(t*4+phase)
			"moth_mother":
				if id.begins_with("moth_") or id == "mote_trail":
					pivot = _pivot("lantern")
					axis.y = t*0.85
					offset.y = 0.17*sin(t*5+phase)
					size *= 1.0 - 0.16*wind + 0.18*fire
			"mirror_double":
				if id.begins_with("echo"):
					offset.y = 0.085*sin(t*3+phase)
					axis.y = 0.38*sin(t*2+phase)
				elif id in ["staff","staff_gem","arm_r"]:
					pivot = _pivot("arm_r")
					axis.z = 0.055*sin(t*2.4)+wind*0.45-fire*0.4
			"pot_heart":
				if id in ["heart","glass_pot","hanging_chain"]:
					pivot = _pivot("hanging_chain")
					axis.z = 0.13*sin(t*1.8)
					if id=="heart":
						size *= 1.0+0.11*pow(maxf(0.0,sin(t*6)),4)
						glint *= 1.4+0.6*sin(t*6)+float(mem.get("stage",0))*0.42
				elif id=="canopy":
					axis.z = sin(t*2)*0.022
			"devouring_cloud":
				if id=="vortex":
					axis.z = -t*1.5
					if mem.get("hungry",false):
						glint = 0.28
				elif id=="bolt":
					size *= 0.01+wind+fire+pow(maxf(0.0,cos(t*8)),20.0)*0.44
				else:
					size *= 1.0+0.035*sin(t*2.6)
					glint *= 1.05+sin(t*13)*0.32
		var basis_delta := Basis.from_euler(axis).scaled_local(size)
		node.transform = Transform3D(basis_delta, pivot + basis_delta*(p-pivot) + offset)
		node.set_instance_shader_parameter("effects",Vector4(wind+fire,_flash,frozen,glint))

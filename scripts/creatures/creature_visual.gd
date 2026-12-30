extends Node3D
## Physical cells and animated rigid sections share one rest-space coordinate system.
## All offsets below are cosmetic. Only the director advances time.

const InkSurface := preload("res://scripts/creatures/ink_surface.gd")
const FoldlingSurface := preload("res://scripts/creatures/foldling_surface.gd")
const ART := "res://art/creatures/"
const NEIGHBORS := [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]
const MIRROR_ROBE_TINT := 0.6  # how far the Mirror Double's glass leans to the player's robe colour (look, not gameplay)
const SURFACE := """
shader_type spatial;
uniform sampler2D removed_map : filter_nearest, repeat_disable;
uniform ivec3 dims;
uniform vec3 origin;
uniform float unit_m;
uniform float metal;
uniform float gloss;
uniform float luminous;
uniform vec4 torn_edge : source_color;
instance uniform vec4 effects;
instance uniform vec4 potion;
instance uniform vec4 ink;
instance uniform vec4 react;
instance uniform vec4 status;
instance uniform float rim;
varying vec3 cell;
varying flat vec3 facing;
//BONES
#ifdef PAPER_MARGIN
""" + FoldlingSurface.MARGIN + """
#endif
void vertex() {
#ifdef PAPER_MARGIN
    paper_face = abs(NORMAL);
#endif
    cell = (VERTEX + origin) / unit_m - NORMAL * 0.125;
    facing = abs(NORMAL);
    if (ink.w > 0.0) {
        vec3 centered = VERTEX + origin;
        centered.y *= 1.0 - 0.99*ink.w;
        centered.xz = mix(centered.xz, vec2(float(dims.x),float(dims.z))*unit_m*0.5, ink.w*ink.w);
        VERTEX = centered-origin;
    }
#ifdef BONES
    vec3 rest_at = VERTEX + origin - half_size;
    bone_bend((VERTEX + origin)/unit_m,int(UV.x*16.0),rest_at,NORMAL);
    VERTEX = rest_at + half_size - origin;
#endif
}
void fragment() {
    ivec3 p = clamp(ivec3(floor(cell)),ivec3(0),dims-ivec3(1));
    int i = p.x + dims.x*(p.y + dims.y*p.z);
#ifdef PAPER_MARGIN
    vec4 page = texelFetch(removed_map,ivec2(i%1024,i/1024),0);
    float mark = page.r;
    vec3 ruled = paper_margin(mark > 0.05 ? torn_edge.rgb : COLOR.rgb,cell,page.gba,paper_face);
#else
    float mark = texelFetch(removed_map,ivec2(i%1024,i/1024),0).r;
    if (mark > 0.0 && mark < 0.04) {
        // The rim of a face, and more of it the flatter it is seen, is asked for in the empty cells beside it: it belongs to the
        // nearest cell of that face, or a body that is gone leaves its outline in the air.
        ivec3 u = facing.x > 0.5 ? ivec3(0,1,0) : ivec3(1,0,0);
        ivec3 w = facing.z > 0.5 ? ivec3(0,1,0) : ivec3(0,0,1);
        float nearest = 1000.0;
        float found = 1.0;
        for (int a = -3; a <= 3; a++) {
            for (int b = -3; b <= 3; b++) {
                ivec3 q = p + u*a + w*b;
                if (any(lessThan(q,ivec3(0))) || any(greaterThanEqual(q,dims))) { continue; }
                vec3 gap = vec3(q) + 0.5 - cell;
                float far = dot(gap,gap);
                if (far >= nearest) { continue; }
                int j = q.x + dims.x*(q.y + dims.y*q.z);
                float there = texelFetch(removed_map,ivec2(j%1024,j/1024),0).r;
                if (there == 0.0 || there >= 0.04) { nearest = far; found = there; }
            }
        }
        mark = found;
    }
#endif
    if (mark > 0.9) { discard; }
    vec3 base = mix(COLOR.rgb, potion.rgb, potion.a * 0.75);
    float heat = 0.0;
    if (mark > 0.65) {
        base = vec3(0.023,0.018,0.014);
    } else if (mark > 0.48) {
        base = vec3(1.0,0.32,0.027);
        heat = 0.35;  // a glowing ember, still orange: at full heat it washed out to a pale yellow line
    } else if (mark > 0.36) {
        base = vec3(0.147,0.068,0.025);
    } else if (mark > 0.22) {
        base = vec3(0.337,0.287,0.195);
    } else if (mark > 0.05) {
        base = torn_edge.rgb;
    }
#ifdef PAPER_MARGIN
    if (mark < 0.22 && luminous < 0.5) { base = min(base,ruled); }
#endif
    if (effects.z > 0.0) {
        base = mix(base, vec3(0.036,0.072,0.16), effects.z * 0.8);
    } else if (effects.z < 0.0) {
        base = mix(base, vec3(0.024,0.019,0.016), -effects.z * 0.88);
    }
    if (effects.w < 0.0 && luminous > 0.0) {
        base = vec3(0.17,0.15,0.14);
    }
    base = mix(base, status.rgb, clamp(status.a, 0.0, 1.0));
    ALBEDO = base;
    METALLIC = metal;
    ROUGHNESS = effects.z < 0.0 ? 0.94 : gloss;
    float edge = pow(1.0-clamp(dot(VIEW,NORMAL),0.0,1.0),2.5);
    EMISSION = base * (mark > 0.0 ? heat : luminous * max(0.0, effects.w))
        + vec3(1.0,0.24,0.035) * (0.14+edge*1.15) * effects.x
        + vec3(0.64,0.81,1.0) * (effects.y+max(0.0,effects.z)*edge*0.7);
    // A spell's first frame in its school's colour, and telekinesis's violet rim (CreatureReact.accent_now)
    EMISSION += react.rgb * react.w * (0.6 + edge * 1.4) + vec3(0.54, 0.24, 1.0) * rim * (0.25 + edge * 2.0);
    if (ink.x > 0.0) {
        vec3 q = vec3(p);
        float grain = fract(sin(dot(q,vec3(2.1,1.4,3.9)))*491.7);
        if (effects.z > 0.5) {
            float rime = smoothstep(0.38,0.83,edge + grain*0.25 + 0.17*NORMAL.y);
            ALBEDO = mix(vec3(0.033,0.063,0.156),vec3(0.58,0.92,1.0),rime);
            EMISSION = vec3(0.52,0.9,1.0)*(0.5*rime+0.33*luminous);
            ROUGHNESS = 0.09;
        } else if (effects.z < -0.5) {
            // Matte crust and fractured seams, authored in sRGB (#2a2622 and #4a4038).
            vec3 crust = OUTPUT_IS_SRGB ? vec3(0.165,0.149,0.133) : vec3(0.023,0.019,0.016);
            vec3 fissure = OUTPUT_IS_SRGB ? vec3(0.29,0.251,0.22) : vec3(0.068,0.051,0.04);
            float seam = fract((cell.x+cell.z*0.73+sin(cell.y*1.5)+sin(cell.z))*0.36);
            float crack = smoothstep(0.77,0.88,seam);
            ALBEDO = mix(crust,fissure,crack+grain*0.10);
            EMISSION = vec3(0.0);
            ROUGHNESS = 0.98;
        } else {
            // The six-unit source has six strokes. Reveal one more per merge.
            float angle = atan(q.x + 0.50001 - float(dims.x)*0.5, q.z+0.5-float(dims.z)*0.5);
            float stroke = mod(floor(angle*0.95493+0.5),6.0);
            if (dims.x==11 && luminous>0.0 && stroke>=ink.x) {
                ALBEDO = vec3(0.007,0.010,0.037);
                EMISSION = vec3(0.0);
                ROUGHNESS = 0.18;
            }
            if (luminous < 0.5) {
                ALBEDO = mix(ALBEDO,vec3(0.025,0.050,0.188),ink.y);
            }
            EMISSION += vec3(0.49,0.08,0.97)*ink.z*edge;
        }
        EMISSION *= 1.0-ink.w;
    }
}
"""
## What fills the rim of a wound (cubes just inside it) bends with the same bones.
const CAP := """
shader_type spatial;
uniform float unit_m;
//BONES
void vertex() {
    vec3 middle = INSTANCE_CUSTOM.xyz;
    vec3 rest_at = middle + VERTEX;
    bone_bend((middle + half_size)/unit_m + sign(VERTEX)*0.5,int(INSTANCE_CUSTOM.w+0.5),rest_at,NORMAL);
    VERTEX = rest_at - middle;
}
void fragment() { ALBEDO = COLOR.rgb; ROUGHNESS = 0.8; }
"""
## The mark of a place in the grid where the model has no cell (of 255; below every real mark).
const NEVER := 5
static var _shader: Shader
static var _bent: Shader
static var _cap: Shader
static var _catalog: Dictionary
static var _indices: Dictionary
static var _glow: Dictionary

var cells: Dictionary[Vector3i, Color] = {}
var removed: Array[Vector3i] = []
var voxel_m: float
const Stem := preload("res://scripts/creatures/pot_stem.gd")
var _stem: Stem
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
var _paper: FoldlingSurface
var _ink: InkSurface
var bones: CreatureBones            # (null: its parts are rigid)
var _mats: Array[ShaderMaterial] = []
var motion: CreatureMotion          # (how it moves its bones)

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
	if _ink:
		_ink.release()
		_ink = null
	if key in ["ink_drop","great_ink_drop","ink_drops"]:
		_ink = InkSurface.new(self)
	if key.begins_with("foldling_"):
		if not _paper:
			_paper = FoldlingSurface.new()
			add_child(_paper)
	elif _paper:
		remove_child(_paper)
		_paper.queue_free()
		_paper = null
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
	if _stem:
		_stem.queue_free()
		_stem = null
	if key == "pot_heart":
		_stem = Stem.new()
		add_child(_stem)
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
	if _paper:
		_paper.bind_form(key, voxel_m)
	var raw := FileAccess.get_file_as_bytes(ART + "voxels/" + key + ".vox")
	# export_models.py emits a single SIZE, XYZI and RGBA, in that order.
	_dims = Vector3i(raw.decode_u32(32), raw.decode_u32(40), raw.decode_u32(36))
	var n := raw.decode_u32(56)
	_ids = Marshalls.base64_to_raw(_indices[key]).decompress(n, FileAccess.COMPRESSION_DEFLATE)
	assert(n == _ids.size() and n == int(info.cell_count))
	_image = Image.create(1024, ceili(_dims.x*_dims.y*_dims.z / 1024.0), false,
			Image.FORMAT_RGBA8 if _paper else Image.FORMAT_R8)
	if not _paper:
		_image.fill(Color8(NEVER,0,0))      # (where no cell ever was; those that are get theirs below)
	var palette: Array[Color] = []
	for i in 256:
		var off := 72 + n * 4 + i * 4
		palette.append(Color8(raw[off], raw[off+1], raw[off+2]))
	for i in n:
		var b := 60 + 4*i
		var grid := Vector3i(raw[b], raw[b+2], _dims.z-1-raw[b+1])
		_slots[grid] = i
		var id := _paper.ids[i] if _paper else i
		if _paper:
			_paper.keys[id] = grid
		if _holes.has(id):
			_mark(grid)
		else:
			cells[grid] = palette[raw[b+3]-1]
			if not _paper:
				var index := grid.x+_dims.x*(grid.y+_dims.y*grid.z)
				_image.set_pixel(index%1024,index/1024,Color.BLACK)
	_write_marks()
	_texture = ImageTexture.create_from_image(_image)
	bones = CreatureBones.of(key,voxel_m,extent)
	_mats.clear()
	if bones:
		bones.sort_cells(cells)
		if _bent == null:
			_bent = Shader.new()
			_bent.code = SURFACE.replace("shader_type spatial;","shader_type spatial;\n#define BONES").replace("//BONES",CreatureBones.SHADER)
			_cap = Shader.new()
			_cap.code = CAP.replace("//BONES",CreatureBones.SHADER)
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
			mat.shader = FoldlingSurface.ruled_shader(SURFACE) if _paper else _bent if bones else _shader
			if bones:
				bones.bind(mat)
				_mats.append(mat)
			mat.set_shader_parameter("unit_m", voxel_m)
			mat.set_shader_parameter("dims", _dims)
			mat.set_shader_parameter("origin", mesh.position + extent*0.5)
			mat.set_shader_parameter("removed_map", _texture)
			mat.set_shader_parameter("metal", src.metallic if src else 0.0)
			mat.set_shader_parameter("gloss", src.roughness if src else 0.7)
			mat.set_shader_parameter("luminous", 1.0 if src and src.emission_enabled else 0.0)
			if _paper:
				mat.set_shader_parameter("torn_edge", FoldlingSurface.INKS.tear)
			mesh.set_surface_override_material(surface,mat)
	root.free()
	if bones:
		for mesh in _parts:
			mesh.extra_cull_margin = extent.length()*0.5   # (bent, it leaves the box it was made in)
		motion = CreatureMotion.of(key,bones)
		show_bones()
	if not _holes.is_empty():
		_close_faces()
	transform = Transform3D.IDENTITY
	_flash = 0.0

func stain(world_point: Vector3, normal: Vector3, size: float) -> void:
	if _ink:
		_ink.stain(world_point,normal,size)


func spill(radius: float) -> void:
	if _ink:
		_ink.spill(radius)


func cell_count() -> int:
	return cells.size()

func _mark(p: Vector3i) -> void:
	var index := p.x + _dims.x * (p.y + _dims.y * p.z)
	_image.set_pixel(index % 1024, index / 1024, Color.WHITE)
	for side: Vector3i in NEIGHBORS:
		_rim[p + side] = true

func _center(p: Vector3i) -> Vector3:
	return (Vector3(p) + Vector3.ONE*0.5)*voxel_m - _extent*0.5

func part_name_at(p: Vector3i) -> String:
	return _names[_ids[_slots[p]]] if _slots.has(p) else ""


## The bend, handed to everything that draws it.
func show_bones() -> void:
	var rows := bones.rows()
	for mat in _mats:
		mat.set_shader_parameter("bones",rows)
	for r: Array in _riders:
		if is_instance_valid(r[0]):
			var f := bones.flesh(r[2])
			r[0].transform = Transform3D(f.basis,f*(r[1] as Vector3)-r[1])


## A place on the resting body (metres from its middle), where it is now in the body's own frame.
func bent(p: Vector3) -> Vector3:
	return bones.bend(p) if bones else p


## The same for a place that belongs to a part which may also turn on its joint: in the world. `p`: in the model.
func on_part(part: String, p: Vector3) -> Vector3:
	var i := _names.find(part)
	return _parts[i].to_global((bones.flesh(p)*p if bones else p)-_rest[i])


## Something hung on a part goes with its flesh round `spot` (in the model) instead of standing where the part once was.
var _riders := []
func carry(node: Node3D, part: String, spot: Vector3) -> void:
	var i := _names.find(part)
	_parts[i].add_child(node)
	if bones:
		_riders.append([node,_rest[i],spot])


func posed_point(p: Vector3i) -> Vector3:
	if not _slots.has(p):
		return transform * _center(p)
	if _paper and not _paper.positions.is_empty():
		return transform * _paper.positions[paper_id(p)]
	var i := _ids[_slots[p]]
	return transform * (_parts[i].transform * ((bones.cell(p) if bones else _center(p))-_rest[i]))


func paper_id(p: Vector3i) -> int:
	return _paper.ids[_slots[p]] if _paper and _slots.has(p) else -1


func paper_key(id: int) -> Vector3i:
	if _paper and id>=0 and id<_paper.keys.size():
		var p := _paper.keys[id]
		if cells.has(p):
			return p
	return FoldlingSurface.MISSING


func paper_holes() -> Dictionary:
	return _holes.duplicate() if _paper else {}


func _write_marks() -> void:
	if not _paper:
		return
	_paper.write_edges(_image,_dims,_holes)
	for id: int in _paper.damage:
		var p := paper_key(id)
		if p == FoldlingSurface.MISSING:
			continue
		var i := p.x + _dims.x * (p.y + _dims.y * p.z)
		_paper.write_mark(_image,i,FoldlingSurface.MARKS[_paper.damage[id]])


func mark_paper(ids, kind: String) -> void:
	if not _paper:
		return
	_paper.mark(ids,kind)
	if kind=="clear":
		for id: int in ids:
			var p := paper_key(id)
			if p != FoldlingSurface.MISSING:
				var i := p.x + _dims.x * (p.y + _dims.y * p.z)
				_paper.write_mark(_image,i,0.0)
	_write_marks()
	_texture.update(_image)
	if not _rim.is_empty():
		_close_faces()


func clear_embers() -> void:
	if _paper:
		_paper.clear_embers()
		_write_marks()
		_texture.update(_image)
		_close_faces()


func knot_center() -> Vector3:
	return transform * _paper.center() if _paper else Vector3.ZERO


func knot_remaining() -> int:
	return _paper.remaining() if _paper else 0


func knot_loss() -> float:
	return 1.0 - float(knot_remaining())/FoldlingSurface.KNOT_COUNT if _paper else 0.0


func damage_knot(local_at: Vector3, radius: float) -> int:
	return _paper.damage_knot(transform.affine_inverse()*local_at,radius) if _paper else 0


func fade_knot() -> void:
	if _paper:
		if _paper._crush<0:
			_paper.step(self,{},0.0)
		_paper.fade()
		for part in _parts:
			part.set_instance_shader_parameter("effects",Vector4(0.0,0.0,0.0,-1.0))


func carve(local_at: Vector3, radius: float) -> int:
	removed.clear()
	if cells.is_empty():
		return 0
	# Invert each wing/segment's pose once. Distances are tested with the actual
	# animated transforms so a blow to an orbiting mote follows the mote.
	var posed: Array[Transform3D] = []
	for i in _parts.size():
		posed.append(transform * _parts[i].transform.translated_local(-_rest[i]))
	var folding := _paper != null and not _paper.positions.is_empty()
	var nearest := Vector3i.ZERO
	var best := INF
	var limit := radius * radius
	for p: Vector3i in cells:
		var i := _ids[_slots[p]]
		var d := local_at.distance_squared_to(posed_point(p) if folding else posed[i] * _center(p))
		if d < best:
			nearest = p
			best = d
		if d <= limit:
			removed.append(p)
	# A hit on the rigid proxy can land in the gap between two actual fragments.
	if removed.is_empty():
		var center := posed_point(nearest)
		for p: Vector3i in cells:
			if center.distance_squared_to(posed_point(p) if folding else posed[_ids[_slots[p]]] * _center(p)) <= limit:
				removed.append(p)
	return remove_keys(removed)


func remove_keys(keys: Array) -> int:
	removed = []
	for p: Vector3i in keys:
		if not cells.has(p):
			continue
		var id := paper_id(p) if _paper else _slots[p]
		_holes[id] = true
		if _paper:
			_paper.tear(id)
		removed.append(p)
		cells.erase(p)
		_mark(p)
	if removed.is_empty():
		return 0
	_write_marks()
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
			if bones:
				var skin := ShaderMaterial.new()
				skin.shader = _cap
				skin.set_shader_parameter("unit_m",voxel_m)
				bones.bind(skin)
				skin.set_shader_parameter("bones",bones.rows())
				_mats.append(skin)
				cube.material = skin
			var batch := MultiMesh.new()
			batch.use_custom_data = bones != null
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
			if bones:
				var c := _center(p)
				cap.multimesh.set_instance_custom_data(j,Color(c.x,c.y,c.z,float(bones.layer_of(p))))
			var tint := cells[p]
			if _paper:
				tint = FoldlingSurface.INKS.get(_paper.damage.get(paper_id(p),""),tint)
			cap.multimesh.set_instance_color(j,tint.srgb_to_linear().darkened(0.18))

func _pivot(id: String) -> Vector3:
	var i := _names.find(id)
	return _rest[i] if i >= 0 else Vector3.ZERO


static func tell_glow(model: String) -> float:
	if _glow.is_empty():
		_glow = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/trial_view.json")).tell_glow.value
	return float(_glow.get(model,1.0))


func animate(a, dt: float) -> void:
	var age: float = a.age
	var t: float = age + (float(a.idle_s) if a is Creature else 0.0) + float(a.serial)*1.7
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
	if not mem.get("phase_move","").is_empty():
		wind = 0.28 + 0.72 * clampf(1.0 - float(a.telegraph)/float(mem.phase_wind), 0.0, 1.0)
	var fire := _release*_release
	# A small body far off or in a bright room needs more light than a big one for its warning to be seen.
	var warn := (wind+fire)*tell_glow(_model)
	var frozen := 1.0 if state == "frozen" else (-1.0 if state == "dried" else 0.0)
	var breath := 1.0 + 0.13*sin(t*3.0)
	var rot := Vector3(-wind*0.09+fire*0.2,0.0,0.0)
	var stretch := Vector3.ONE
	var rise := 0.0
	var h := _extent.y
	if a.stagger > 0.0:
		rot.z += 0.06*sin(t*24.0)
	if _model.begins_with("foldling_"):
		breath = 0.3
		if mem.get("fold_target","") != "":
			breath = 1.0
		if float(mem.get("wet",0.0))>age:
			frozen = -0.25
		if float(mem.get("burn_until",0.0))>age:
			wind = maxf(wind,0.35 + 0.14*sin(t*19.0))
	match _model:
		"ink_drop", "great_ink_drop", "ink_drops":
			_ink.step(a,dt,state)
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
			match state:
				"pooled":
					squash = 0.28
					breath *= 0.42
				"regather":
					var wave := _ink.gather_wave()
					squash = 0.21*wave
					breath = 0.65 + 0.75*wave
				"merge","gather":
					breath += 0.31+0.12*sin(t*14.0)
				"coil":
					breath += wind
				"held":
					squash = -0.27+0.06*sin(age*15)
			if frozen != 0.0:
				squash = 0.0
			stretch = Vector3(1.0+0.56*squash,1.0-squash,1.0+0.56*squash)
			if state in ["gather","merge"]:
				stretch.z *= 1.26
			var volume_scale := 1.0
			if _model == "great_ink_drop":
				volume_scale = pow(maxf(1.0,float(mem.get("units",6)))/6.0,1.0/3.0)
			rot.x = -0.18*wind if state=="coil" else 0.0
			# Shift only for the cosmetic compression, never for the physical size.
			if state not in ["held","leap"]:
				rise = (stretch.y-1.0)*h*volume_scale*0.5
			stretch *= volume_scale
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
			if mem.has("storm"):
				stretch *= float(mem.storm_scale)
				if age < mem.recover_until:
					var recovery := 1.0 - (float(mem.recover_until) - age) / float(mem.phase_s)
					stretch *= 1.0 - 0.65 * sin(PI * recovery)
				if age < mem.frozen_until:
					frozen = 1.0
				if mem.storm_move == "downdraft":
					stretch.y *= 1.0 + 0.15 * wind
			else:
				stretch *= (0.88 if mem.get("hungry",false) else 1.0+float(mem.get("charges",0))*0.07)
	# A brain's drawn deformation (SmallABrain.shape: a hop's squash keys, a bank's roll, a coil): memory.shape_k on top.
	var sk: Dictionary = mem.get("shape_k", {})
	if not sk.is_empty():
		stretch *= (sk.get("stretch", Vector3.ONE) as Vector3)
		rot += (sk.get("rot", Vector3.ZERO) as Vector3)
		rise += float(sk.get("rise", 0.0))
	# A spell's blow leans it away at once and it eases back (CreatureDirector.react: memory.recoil; CLAUDE.md "CREATURES REACT
	# TO EVERY SPELL": a hurt flinch from the hit's direction).
	var rc: Dictionary = mem.get("recoil", {})
	if not rc.is_empty() and a.torso != null and is_instance_valid(a.torso):
		var since := age - float(rc.at)
		var span := float(rc.span)
		if since >= 0.0 and since < span:
			var rise_k := float(rc.rise)
			var shape := since / (span * rise_k) if since < span * rise_k else pow(1.0 - (since - span * rise_k) / (span * (1.0 - rise_k)), 2.0)
			var amp := deg_to_rad(float(rc.deg)) * shape
			var local: Vector3 = a.torso.global_basis.orthonormalized().inverse() * (rc.dir as Vector3)
			rot.x += local.z * amp
			rot.z -= local.x * amp
	if a is Creature and (a as Creature).rx != null:
		# Its idle motion damped for a moment after a hit, so the hit's own motion reads (CreatureReact.idle_k; a tell is kept).
		var ik: float = (a as Creature).rx.idle_k()
		if ik < 1.0:
			rot = Vector3(rot.x * ik - wind * 0.09 * (1.0 - ik), rot.y * ik, rot.z * ik)
			rise *= ik
	transform = Transform3D(Basis.from_euler(rot).scaled_local(stretch), Vector3.UP*rise)
	var rx_acc: Array = (a as Creature).rx.accent_now() if a is Creature and (a as Creature).rx != null else []
	var rx_tint: Array = (a as Creature).rx.status_tint() if not rx_acc.is_empty() else []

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
					axis.z = side*(0.57*sin(t*TAU*3.0) - 0.19 + 0.44*wind - 0.65*fire)
				elif id == "neck_head":
					pivot = _pivot("body")
					axis.x = 0.08*cos(t*TAU*3.0) + fire*0.28
				elif id == "tail":
					axis.x = -0.13*cos(t*TAU*3.0)
			"foldling_sheet":
				pivot = Vector3.ZERO
				axis.y = side*0.24*sin(t*6)
				axis.x = signf(p.y)*0.09*sin(t*4)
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
				if id in ["head","jaw","tongue"]:
					# The head that is about to cast rears and swells: warm light alone is lost among the lit books.
					size *= 1.0+tell_glow("rune_snake_head")*wind
				if id=="tongue":
					offset.z += 0.08*sin(t*20)
				if id.begins_with("stone"):
					var link := int(mem.get("link",0))
					glint *= 2.7 if i==(1 if link==0 else 2+2*link) else 0.65
			"alchemy_toad":
				if id.begins_with("eye"):
					size.y = 1.0-0.9*pow(maxf(0.0,cos(t*2.8)),150.0)
				elif id=="jar":
					var tint: Color = mem.get("potion_tint", Color.TRANSPARENT)
					node.set_instance_shader_parameter("potion",Vector4(tint.r,tint.g,tint.b,tint.a))
					size *= 1.0+0.04*sin(6*t)+0.055*float(mem.get("meals",[]).size())
				elif id=="charm":
					axis.z = 0.19*sin(5*t)
			"mirror_shard":
				if age < float(mem.get("facet_frost_until", -1.0)):
					frozen = 1.0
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
				# (the cage on six wick-legs, docs/bestiary/lantern_eater.md: its soot breathes against the bars, the heart glows)
				if id == "heart":
					size *= 1.0+0.06*sin(t*2.6)+0.2*wind
				elif id == "mantle":
					offset.y = 0.01*sin(t*2.6)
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
				elif id.begins_with("left_") or id.begins_with("right_"):
					# Its boards swing on the spine (memory.clap_k: under 0 open past flat, over 0 closing on each other).
					pivot = _pivot("spine")
					axis = Vector3(0.0,-0.73,0.68)*(-1.0 if id.begins_with("left_") else 1.0)*float(mem.get("clap_k",0.0))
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
				# The glass takes the colour of the player's own robe: it is HIS reflection.
				if not (id in ["prism", "clasp", "glints", "staff_gem"] or id.begins_with("echo")):
					var player = a.director.get("wizard") if a.director else null
					if is_instance_valid(player):
						var robe: Color = player.robe
						node.set_instance_shader_parameter("potion", Vector4(robe.r, robe.g, robe.b, MIRROR_ROBE_TINT))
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
					if mem.has("anchors"):
						axis.z = 0.12 * sin(t * TAU / 2.5) # pot_heart.mechanic.jar_swing
						# (only what can be struck now glows: heart_acts.gd light)
						if id == "glass_pot":
							glint *= 1.9 if mem.get("lit","") == id else 0.35
							if age < mem.frost_until:
								frozen = 1.0
						elif id == "heart":
							glint *= 1.6 if mem.get("lit","") == id else 0.3
							size *= 1.08 if mem.get("lit","") == id else 1.0
					if id=="heart":
						size *= 1.0+0.11*pow(maxf(0.0,sin(t*6)),4)
						glint *= 1.4+0.6*sin(t*6)
				elif id=="canopy":
					axis.z = sin(t*2)*0.022
					if mem.get("heart_hits",0) > 0:
						axis.z += 0.025*sin(t*7.0)
						glint *= 1.5
				elif id == "mask" and mem.get("heart_hits",0) > 0:
					glint *= 2.0 + 0.5*sin(t*5)
				elif id == "trunk" and mem.get("phase_move","") == "thorn_volley":
					axis.x = -0.04 * wind # rig.anticipation.thorn_volley
			"devouring_cloud":
				if mem.has("storm"):
					var slate := Color("58627a" if mem.stage == 0 else "3e4656").srgb_to_linear()
					if id == "thunderheads":
						node.set_instance_shader_parameter("potion", Vector4(slate.r, slate.g, slate.b, 0.94))
					elif id == "vortex" and mem.hungry:
						var glow := Color("c8e0f0").srgb_to_linear()
						node.set_instance_shader_parameter("potion", Vector4(glow.r,glow.g,glow.b,1.0))
					else:
						node.set_instance_shader_parameter("potion",Vector4.ZERO)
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
		node.set_instance_shader_parameter("effects",Vector4(warn,_flash,frozen,glint))
		if not rx_acc.is_empty():
			var fc: Color = rx_acc[0]
			var tc: Color = rx_tint[0]
			node.set_instance_shader_parameter("react", Vector4(fc.r, fc.g, fc.b, float(rx_acc[1])))
			node.set_instance_shader_parameter("rim", float(rx_acc[2]))
			node.set_instance_shader_parameter("status", Vector4(tc.r, tc.g, tc.b, float(rx_tint[1])))
	if a is Object and a.has_method("drive_joints"):
		a.drive_joints(dt)
	if a is Creature:
		CreatureAnimator.post_visual(a as Creature, dt)   # (the flinch's drawn shove and squash, on top of the bodies: REACTIONS.md 2.5)
		if _model=="forgotten_lecturer" and mem.has("desk_shift") and a.alive:
			# CreatureTrace uses these same transforms for voxel contacts.
			# Leave the slate on its wheels while its teacher recoils.
			var frame: Transform3D = mem.get("slate_frame",a.torso.global_transform)
			for name_: String in ["desk","slate","proof","easel"]:
				var id := _names.find(name_)
				if id<0:
					continue
				var p: Vector3 = _rest[id]
				if name_=="desk":
					p += mem.desk_shift
				_parts[id].global_transform = frame.translated_local(p)
	if motion and a is Creature:
		motion.step(a,self,dt)
	if _stem:
		_stem.visible = int(mem.get("heart_hits",0)) < int(mem.get("heart_goal",99)) and _parts[_names.find("heart")].visible
		if _stem.visible:
			_stem.update_pose(self)
	if _paper:
		_paper.step(self,mem,age)
	# The animator and joint rig rebuild the root pose on every tick.
	if has_meta(&"measure_pose_scale"):
		scale *= float(get_meta(&"measure_pose_scale"))
	# This section has a fresh animated transform every step.
	if has_meta(&"ar_bigfoot_section"):
		var section: Dictionary = get_meta(&"ar_bigfoot_section")
		if is_instance_valid(section.skin):
			section.skin.scale *= float(section.factor)

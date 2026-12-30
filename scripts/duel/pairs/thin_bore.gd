extends RefCounted
## Cut a box in its own axes and keep the original collision owner.
## Its four strips are a real static triangle collider, so subsequent
## ordinary ray queries see the opening without any special exclusions.
const KEY := &"ord_pinhole"
const CLIP := """
shader_type spatial;
uniform mat4 plate;
uniform vec3 centers[4];
uniform vec3 radii[4];
uniform vec4 pigment : source_color = vec4(1.0);
uniform sampler2D tex : source_color, hint_default_white;
uniform bool use_colour = true;
varying vec3 local;
void vertex() { local = (plate * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	for (int i=0; i<4; ++i) {
		if (all(lessThan(abs(local-centers[i]),radii[i]))) { discard; }
	}
	vec3 paint = use_colour ? COLOR.rgb : vec3(1.0);
	ALBEDO = paint * texture(tex, UV).rgb * pigment.rgb;
	ROUGHNESS = 0.84;
}
"""


static func _surface(item: MeshInstance3D,s: int,box: CollisionShape3D,holes: Array) -> void:
	var old := item.get_active_material(s)
	var mat: ShaderMaterial
	if old is ShaderMaterial and old.has_meta(KEY):
		mat = old
	else:
		mat = ShaderMaterial.new()
		mat.set_meta(KEY,true)
		mat.shader = Shader.new()
		mat.shader.code = CLIP
		if old is BaseMaterial3D:
			mat.set_shader_parameter("pigment",old.albedo_color)
			mat.set_shader_parameter("use_colour",old.vertex_color_use_as_albedo)
			if old.albedo_texture:
				mat.set_shader_parameter("tex",old.albedo_texture)
		item.set_surface_override_material(s,mat)
	var centers := PackedVector3Array()
	var radii := PackedVector3Array()
	for i in 4:
		if i<holes.size():
			var hole: AABB = holes[i]
			centers.append(hole.get_center())
			radii.append(hole.size*0.5)
		else:
			centers.append(Vector3.ZERO)
			radii.append(Vector3.ZERO)
	mat.set_shader_parameter("plate",box.global_transform.affine_inverse())
	mat.set_shader_parameter("centers",centers)
	mat.set_shader_parameter("radii",radii)


static func _paint(b: Breakable,box: CollisionShape3D,holes: Array) -> void:
	if not is_instance_valid(b.visual):
		return
	var meshes := b.visual.find_children("*","MeshInstance3D",true,false)
	if b.visual is MeshInstance3D:
		meshes.append(b.visual)
	for item: MeshInstance3D in meshes:
		if item.mesh==null:
			continue
		for i: int in item.mesh.get_surface_count():
			_surface(item,i,box,holes)


static func _part(lo: Vector3,hi: Vector3,out: Array) -> void:
	var size := hi-lo
	if minf(size.x,minf(size.y,size.z))>0.0001:
		out.append(AABB(lo,size))


static func _split(block: AABB,hole: AABB,u: int,v: int,out: Array) -> void:
	if not block.intersects(hole):
		out.append(block)
		return
	var cut := block.intersection(hole)
	var a := block.position
	var b := block.end
	b[u] = cut.position[u]
	_part(a,b,out)
	a[u] = cut.end[u]
	b = block.end
	_part(a,b,out)
	a[u] = cut.position[u]
	b[u] = cut.end[u]
	b[v] = cut.position[v]
	_part(a,b,out)
	a[v] = cut.end[v]
	b[v] = block.end[v]
	_part(a,b,out)


static func cut(b: Breakable,at: Vector3,d: Vector3,radius: float) -> bool:
	if not is_instance_valid(b) or b.broken or not b.is_inside_tree() or not is_instance_valid(b.whole_shape) or b.whole_shape.disabled:
		return false
	var data: Dictionary = Breakable.KINDS.get(b.kind,{})
	if b.kind not in ["wood","straw","clay"] or float(data.get("density",INF))>Tuning.f("combo.coherent.max_toughness"):
		return false
	var cs := b.whole_shape
	# A second live collider would leave part of the same panel solid.
	# A visual aperture there would lie to the next shooter.
	var active := 0
	for owner_id: int in b.get_shape_owners():
		if b.is_shape_owner_disabled(owner_id):
			continue
		var count := b.shape_owner_get_shape_count(owner_id)
		if count>0 and b.shape_owner_get_owner(owner_id)!=cs:
			return false
		active += count
	if active!=1:
		return false
	var state: Dictionary = cs.get_meta(KEY,{})
	if state.is_empty():
		if not cs.shape is BoxShape3D:
			return false
		var initial := (cs.shape as BoxShape3D).size
		state = {"size":initial,"pieces":[AABB(-initial*0.5,initial)],"holes":[]}
	if state.holes.size()>=4:
		return false
	var size: Vector3 = state.size
	var a := size.min_axis_index()
	var u := (a+1)%3
	var v := (a+2)%3
	var entry := cs.to_local(at)
	var dir := cs.global_basis.inverse()*d.normalized()
	if absf(dir[a])<0.56 or entry[a]*dir[a]>=0.0 or absf(absf(entry[a])-size[a]*0.5)>0.047:
		return false
	var span := size[a]/absf(dir[a])
	if span>Tuning.f("combo.coherent.depth_m"):
		return false
	var mid := entry+dir*span*0.5
	var half := Vector3.ONE*radius+dir.abs()*span*0.5
	half[a] = size[a]*0.5+0.07
	mid[a] = 0.0
	if absf(mid[u])+half[u]>size[u]*0.5-0.015 or absf(mid[v])+half[v]>size[v]*0.5-0.015:
		return false
	var hole := AABB(mid-half,half*2.0)
	var kept := []
	for block: AABB in state.pieces:
		_split(block,hole,u,v,kept)
	if kept.is_empty() or kept.size()>40:
		return false
	var faces := PackedVector3Array()
	for block: AABB in kept:
		var mesh := BoxMesh.new()
		mesh.size = block.size
		for pt: Vector3 in mesh.get_faces():
			faces.append(block.get_center()+pt)
	if faces.size()<36:
		return false
	var collider := ConcavePolygonShape3D.new()
	collider.backface_collision = true
	collider.set_faces(faces)
	if b.local_box.size.length()<0.01:
		b.local_box = cs.transform*AABB(-size*0.5,size)
	state.pieces = kept
	state.holes.append(hole)
	cs.set_meta(KEY,state)
	cs.shape = collider
	_paint(b,cs,state.holes)
	return true

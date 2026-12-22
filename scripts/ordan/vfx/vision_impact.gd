extends Node3D
## A short, depth-tested signature above a visible Bolt contact.
## It has no collision or light and never follows the target. All geometry
## is in the 3D scene. Nothing is projected over a wall or onto the HUD.
const Vision := preload("res://scripts/ordan/vision.gd")
const Layers := preload("res://scripts/voxel/world_layers.gd")
const GROUP := &"ordan_contact_marks"
const LIMIT := 5
const LIFE := 0.48
const MERGE_M := 0.52
const PIXELS := 31.0
static var _mesh_cache := {}
static var _material: StandardMaterial3D
var schools: Array = []
var profile := "standard"
var point := Vector3.ZERO
var _time := 0.0
var _view: Camera3D


static func play(parent: Node3D, at: Vector3, normal: Vector3, primary: String, secondary := "", third := "") -> Node3D:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var preset := Vision.mode()
	if preset=="standard":
		return null
	var cam := parent.get_viewport().get_camera_3d()
	if not is_instance_valid(cam) or not cam.is_position_in_frustum(at):
		return null
	var chain := Vision.order_of(primary,secondary,third)
	if chain.is_empty():
		return null
	var count := 0
	for active in parent.get_tree().get_nodes_in_group(GROUP):
		if active.is_queued_for_deletion() or active.get_viewport()!=parent.get_viewport():
			continue
		if active.point.distance_to(at)<MERGE_M:
			return null
		count += 1
	if count>=LIMIT:
		return null
	var mark := new()
	mark.name = "SpellSignature"
	mark.profile = preset
	mark.schools = chain
	mark.point = at+normal.normalized()*0.032
	mark._view = cam
	mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mark.visible = false
	parent.add_child(mark)
	mark.add_to_group(GROUP)
	mark._build()
	return mark


func _build() -> void:
	for i in schools.size():
		var view := MeshInstance3D.new()
		view.name = "Mark%d"%i
		view.mesh = graphic(profile,schools[i])
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.position.x = (i-(schools.size()-1)*0.5)*1.49
		add_child(view)


## Late transparent pass keeps the rim visible against steam. Both strokes
## are solid and use the scene depth, including pillars and raised walls.
## Cache only individual marks, not every possible combination.
static func graphic(preset: String, id: String) -> Mesh:
	var key := id+"/"+preset
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var path := Vision.path(id)
	if path.size()<2:
		return null
	if _material==null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material.no_depth_test = false
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.render_priority = 92
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_material)
	for layer in 2:
		mesh.surface_set_color(Vision.RIM if layer==0 else Vision.school_ink(preset,id))
		var radius := 0.123 if layer==0 else 0.055
		var z := -0.025 if layer==0 else 0.0
		for i in range(1,path.size()):
			var a := Vector3(path[i-1].x,-path[i-1].y,z)
			var b := Vector3(path[i].x,-path[i].y,z)
			if a.is_equal_approx(b):
				continue
			var along := a.direction_to(b)
			var side := along.cross(Vector3.BACK)*radius
			a -= along*radius*0.53
			b += along*radius*0.53
			for v: Vector3 in [a-side,a+side,b+side,a-side,b+side,b-side]:
				mesh.surface_add_vertex(v)
	mesh.surface_end()
	_mesh_cache[key] = mesh
	return mesh


## A mark must not reveal a hit behind cover just because its upper edge
## projects above that cover. Check the original point too, not the actor.
func _physics_process(_dt: float) -> void:
	if not is_instance_valid(_view) or not _view.current:
		queue_free()
		return
	var start := _view.global_position
	var ray := PhysicsRayQueryParameters3D.create(start,point,Layers.COVER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and point.distance_to(hit.position)>0.06:
		visible = false
		queue_free()
		return
	visible = true
	_place()


func _process(dt: float) -> void:
	_time += dt
	if _time>=LIFE or not is_instance_valid(_view) or not _view.current or Vision.mode()!=profile:
		visible = false
		queue_free()
		return
	if visible:
		_place()


func _place() -> void:
	var depth := -_view.to_local(point).z
	if depth<0.8:
		visible = false
		queue_free()
		return
	var scale_k := minf(0.57,2.0*depth*tan(deg_to_rad(_view.fov*0.5))*PIXELS/900.0)
	var axes := _view.global_basis.orthonormalized()
	var finish := 1.0-smoothstep(LIFE-0.075,LIFE,_time)
	var lift := (axes.y*1.68+axes.z*0.33)*scale_k
	# Leave the sight unobstructed when the bolt hits below the crosshair.
	var view := _view.get_viewport().get_visible_rect()
	var gap := (_view.unproject_position(point+lift)-view.get_center())/maxf(1.0,view.size.y)
	if absf(gap.x)<schools.size()*0.034 and absf(gap.y)<0.047:
		lift += axes.y*scale_k*(1.83+gap.y*900.0/PIXELS)
	global_transform = Transform3D(axes.scaled_local(Vector3.ONE*scale_k*maxf(0.01,finish)),point+lift)

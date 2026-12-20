class_name HubWard
extends Node3D
## The academy ward round the hub (CLAUDE.md "EVERYTHING IN A MAP BREAKS": the bound is the academy's ward, a
## transparent barrier that shimmers when approached or hit, never an invisible wall). Four solid planes on the world
## layer, drawn with shaders/hub_ward.gdshader: seen only where a wizard comes within hub.ward_shimmer_m, or where
## something struck it (flash). Conversion: AcademyWard (maps/everything-breaks) when it lands.

var walls: Array = []            # StaticBody3D
var _mats: Array = []
var _flash := 0.0
var watch: Node3D                # the wizard whose nearness lights it


## A ward round the plan rectangle x0..x1, y0..y1.
static func make(parent: Node3D, x0: float, x1: float, y0: float, y1: float, visuals: bool) -> HubWard:
	var w := HubWard.new()
	w.name = "AcademyWard"
	parent.add_child(w)
	var h := Tuning.f("hub.ward_h_m")
	var cx := (x0 + x1) * 0.5
	var cy := (y0 + y1) * 0.5
	for spec in [[HubKit.at(cx, y0), Vector3(x1 - x0, h, 0.4)], [HubKit.at(cx, y1), Vector3(x1 - x0, h, 0.4)],
			[HubKit.at(x0, cy), Vector3(0.4, h, y1 - y0)], [HubKit.at(x1, cy), Vector3(0.4, h, y1 - y0)]]:
		var body := StaticBody3D.new()
		body.name = "WardPlane"
		body.collision_layer = VoxelPart.LAYER_WORLD
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = HubKit.box(spec[1])
		cs.position = Vector3(0, h * 0.5, 0)
		body.add_child(cs)
		w.add_child(body)
		body.position = spec[0]
		w.walls.append(body)
		if visuals:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(maxf((spec[1] as Vector3).x, 0.02), h, maxf((spec[1] as Vector3).z, 0.02))
			if (spec[1] as Vector3).x < 1.0:
				bm.size.x = 0.02
			else:
				bm.size.z = 0.02
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/hub_ward.gdshader")
			m.set_shader_parameter("near_r", Tuning.f("hub.ward_shimmer_m"))
			bm.material = m
			mi.mesh = bm
			mi.position = Vector3(0, h * 0.5, 0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(mi)
			w._mats.append(m)
	return w


## Something struck the ward at `at` (a spell, a piece): it flashes there.
func struck(at: Vector3) -> void:
	_flash = 1.0
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("flash_pos", at)


func _process(dt: float) -> void:
	if _mats.is_empty():
		return
	_flash = maxf(0.0, _flash - dt * 1.5)
	var p := Vector3(0, -1000, 0)
	if watch != null and is_instance_valid(watch):
		p = watch.global_position
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("near_pos", p)
		m.set_shader_parameter("flash", _flash)

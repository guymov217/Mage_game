extends MeshInstance3D
## One short, depth-tested trail. Route around the intact architecture so a
## repairing doorway, a fallen chair or a passing pupil can't move the goal.
const Life = preload("res://scripts/ordan/hub/academy_life.gd")
const CELL := 0.5
var grid: AStarGrid2D
var _mesh := ImmediateMesh.new()
var _origin := Vector2.INF
var _goal := Vector2.INF


func _ready() -> void:
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color("ffce74")
	material_override = mat


func _block(box: AABB) -> void:
	var centre := box.get_center()
	var ground := Life._floor_height(centre.x,-centre.z)
	if box.end.y < ground+0.28 or box.position.y > ground+1.85:
		return
	var a := Vector2(box.position.x,-box.end.z) - Vector2.ONE*0.43
	var b := Vector2(box.end.x,-box.position.z) + Vector2.ONE*0.43
	var first := Vector2i((a/CELL).ceil())
	var last := Vector2i((b/CELL).floor())
	var region := Rect2i(first,last-first+Vector2i.ONE).intersection(grid.region)
	if region.has_area():
		grid.fill_solid_region(region)


func _build(hub: AcademyHub) -> void:
	grid = AStarGrid2D.new()
	grid.region = Rect2i(-90,-68,181,241)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for r: HubRepair.Rec in hub.repair.recs:
		var xf := r.xform.translated_local(r.shape_at)
		if r.shape is BoxShape3D:
			var sz := (r.shape as BoxShape3D).size
			_block(xf * AABB(-sz*0.5,sz))
		elif r.shape is CylinderShape3D:
			var cyl := r.shape as CylinderShape3D
			var sz := Vector3(cyl.radius*2,cyl.height,cyl.radius*2)
			_block(xf * AABB(-sz*0.5,sz))
		elif r.shape is ConcavePolygonShape3D:
			# HubKit.boxes emits twelve triangles per box. Keep the empty
			# centre of a door passable rather than blocking the whole arch.
			var faces := (r.shape as ConcavePolygonShape3D).get_faces()
			for i in range(0,faces.size()-35,36):
				var bounds := AABB(faces[i],Vector3.ZERO)
				for j in range(i+1,i+36):
					bounds = bounds.expand(faces[j])
				_block(xf*bounds)
		elif r.model == "hub_stair_cheek":
			var points := (r.shape as ConvexPolygonShape3D).points
			var bounds := AABB(points[0],Vector3.ZERO)
			for p in points:
				bounds = bounds.expand(p)
			_block(xf*bounds)
	# Crossing a queue circle would start an unrelated duel.
	for d: Dictionary in hub.daises.values():
		var radius := Tuning.f("hub.dais_r_m")
		var p: Vector3 = d.pos
		_block(AABB(p-Vector3(radius,0,radius),Vector3(2*radius,1,2*radius)))


func _nearest(plan: Vector2) -> Vector2i:
	var cell := Vector2i((plan/CELL).round())
	if grid.is_in_boundsv(cell) and not grid.is_point_solid(cell):
		return cell
	# A player may start on a dais or stand closer to a wall than the
	# route's clearance. Prefer the nearest free cell on the same side.
	var best := INF
	var result := cell
	for x in range(cell.x-6,cell.x+7):
		for y in range(cell.y-6,cell.y+7):
			var candidate := Vector2i(x,y)
			var d := plan.distance_squared_to(Vector2(candidate)*CELL)
			if d < best and grid.is_in_boundsv(candidate) and not grid.is_point_solid(candidate):
				best = d
				result = candidate
	return result


func route(hub: AcademyHub, start: Vector2, goal: Vector2) -> Array[Vector2i]:
	if grid == null:
		_build(hub)
	var a := _nearest(start)
	var b := _nearest(goal)
	if not grid.is_in_boundsv(a) or not grid.is_in_boundsv(b):
		return []
	return grid.get_id_path(a,b)


func _vertex(p: Vector2) -> void:
	var lift := 0.13 if absf(p.x) <= 6.0 and p.y >= 19.0 and p.y <= 25.0 else 0.048
	_mesh.surface_add_vertex(HubKit.at(p.x,p.y,Life._floor_height(p.x,p.y)+lift))


func refresh(hub: AcademyHub, spot: HubSpot) -> void:
	var start := hub.player_plan()
	var goal := Vector2(spot.global_position.x,-spot.global_position.z)
	if start.distance_squared_to(_origin)<0.49 and goal == _goal:
		return
	_origin = start
	_goal = goal
	_mesh.clear_surfaces()
	var path := route(hub,start,goal)
	if path.size()<6:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(3,mini(path.size()-2,20),3):
		var centre := Vector2(path[i])*CELL
		var along := Vector2(path[i+1]-path[i-1]).normalized()
		var across := along.orthogonal()
		for side in [-1.0,1.0]:
			var wing := centre + across*float(side)*0.23 - along*0.1
			_vertex(centre + along*0.14)
			_vertex(wing)
			_vertex(centre + along*0.018)
	_mesh.surface_end()

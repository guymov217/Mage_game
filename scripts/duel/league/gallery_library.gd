extends Node3D
## A drawing of the nave, never an instance of GreatLibrary. Only the
## architecture is fixed. Each piece of cover needs a current public row.
const Maps := preload("res://scripts/duel/duel_arenas.gd")
const Frame := preload("res://scripts/duel/league/gallery_frame.gd")
const AREA := Rect2(-12.6,-10.6,25.2,21.2) # lib_hall_blocks.json: ward
const CASE := GreatLibrary.CASE_SIZE
const RACK := Vector3(8.4,2.9,0.45)
const DESK := Vector3(1.0,1.0,2.8)
const END := Vector3(2.9,3.2,0.45)
const RAIL := Vector3(8.5,1.0,0.2)
var unknown := Node3D.new()
var edges := {}
var pieces := {}
var _holder: Node3D
var _cases := {}
var _gold := StandardMaterial3D.new()


static func supports(area: Rect2, seats: int, teams: bool) -> bool:
	# Four seats share the same hall and case layout in open and short games.
	return area==AREA and seats>=3 and Maps.valid_room(seats,teams,seats>4 and not teams)


func build(holder: Node3D, seats: int, teams: bool) -> void:
	_holder = holder
	add_child(unknown)
	_gold.albedo_color = Color("ffbb4f")
	_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_register_cases(seats,teams)
	VoxelArt.place(self,"lib_floor",Vector3.ZERO)
	VoxelArt.place(self,"lib_cistern",Vector3.ZERO)
	var water := MeshInstance3D.new()
	water.name = "CisternWater"
	var disc := CylinderMesh.new()
	disc.top_radius = Tuning.f("lib.water_r_m")
	disc.bottom_radius = disc.top_radius
	disc.height = 0.01
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://scripts/ordan/maps/lib_water.gdshader")
	disc.material = surface
	water.mesh = disc
	water.position.y = Tuning.f("lib.water_y_m")
	add_child(water)
	for side: float in [-1.0,1.0]:
		var flank := Node3D.new()
		var end := Node3D.new()
		add_child(flank)
		add_child(end)
		edges[Vector3.BACK*side] = flank
		edges[Vector3.RIGHT*side] = end
		var yaw := 0.0 if side<0 else PI
		VoxelArt.place(flank,"lib_wall_side",Vector3.ZERO,yaw)
		VoxelArt.place(flank,"lib_arcade",Vector3.ZERO,yaw)
		VoxelArt.place(end,"lib_wall_end",Vector3.ZERO,PI-yaw)
		for x in [-9.0,-3.0,3.0,9.0]:
			VoxelArt.place(flank,"lib_sconce",Vector3(x,2.25,side*Tuning.f("lib.nave_half_z_m")),yaw)
		for x in [-4.5,4.5]:
			VoxelArt.place(flank,"lib_lantern",Vector3(x,3.2,side*7.9))


## Only match exact wire coordinates. The lean tips the collider about
## its foot, shifting its reported centre by 14 cm. Decode all three
## possible transforms in advance, including both split dividers. Never
## infer a hit from list indices, missing data or the gallery clock.
static func _key(at: Vector3, yaw: float) -> Vector3i:
	return Vector3i(Frame._cm(at.x),Frame._angle(yaw),Frame._cm(at.z))


func _register_cases(seats: int, teams: bool) -> void:
	var cx := Tuning.f("lib.case_x_m")
	var cz := Tuning.f("lib.party_case_z_m")
	var end := Tuning.f("lib.party_spawn_x_m")
	for sx: float in [-1.0,1.0]:
		if seats==3 and sx<0:
			_case(Vector3(-cx,0,0),-PI*0.5)
			for sign_z: float in [-1.0,1.0]:
				_case(Vector3(-end,0,sign_z*Tuning.f("lib.party_table_z_m")),0.0 if sign_z<0 else PI)
			continue
		for z in [-cz,cz]:
			_case(Vector3(sx*cx,0,z),sx*PI*0.5)
		if seats>=7 or (seats==6 and teams):
			for sign_z: float in [-1.0,1.0]:
				var z := sign_z*Tuning.f("lib.party_spawn_z_m")*0.5
				_case(Vector3(sx*(end+CASE.x*0.5),0,z),0.0 if sign_z>0 else PI)
		else:
			_case(Vector3(sx*end,0,0),0.0 if sx<0 else PI)


func _case(at: Vector3, yaw: float) -> void:
	var base := Transform3D(Basis(Vector3.UP,yaw),at)
	for sign_k: int in [0,-1,1]:
		var pivot := Vector3.BACK*(CASE.z*0.5*sign_k)
		var tilt := Basis(Vector3.RIGHT,deg_to_rad(Tuning.f("lib.case_lean_deg"))*sign_k)
		var pose := base*Transform3D(tilt,pivot-tilt*pivot)
		var centre := pose*(Vector3.UP*CASE.y*0.5)
		_cases[_key(centre,yaw)] = {"home":_key(at,yaw),"pose":pose,"lean":sign_k}


static func _model(size_m: Vector3) -> String:
	if size_m.is_equal_approx(DESK):
		return "lib_table"
	if size_m.is_equal_approx(END):
		return "lib_shelf_end"
	if size_m.is_equal_approx(RAIL):
		return "lib_balustrade"
	for spec: Array in GreatLibrary.AISLE:
		if size_m.is_equal_approx(spec[2]):
			return spec[0]
	return ""


## Two equal rows mean both the ground and balcony rack still exist.
## A lone row has no elevation. Leave it out rather than inventing a
## second shelf or showing one on the wrong floor after a collapse.
func present(rows: Array) -> Array:
	var racks := {}
	var plain := []
	var next := {}
	for row: Array in rows:
		var at: Vector3 = row[0]
		var yaw: float = row[1]
		var dims: Vector3 = row[2]
		var key := _key(at,yaw)
		var pose := Transform3D(Basis(Vector3.UP,yaw),at)
		if dims.is_equal_approx(CASE) and _cases.has(key):
			var state: Dictionary = _cases[key]
			_place(next,"lib_bookcase",state.home,state.pose,state.lean)
		elif dims.is_equal_approx(RACK):
			var n := int(racks.get(key,0))+1
			racks[key] = n
			if n==2:
				_place(next,"lib_shelf_wall",key,pose)
				pose.origin.y = Tuning.f("lib.gallery_y_m")
				_place(next,"lib_shelf_gallery",key,pose)
		else:
			var asset := _model(dims)
			if asset.is_empty():
				plain.append(row)
				continue
			if asset=="lib_balustrade":
				pose.origin.y = Tuning.f("lib.gallery_y_m")
			_place(next,asset,key,pose)
	for id: String in pieces:
		if not next.has(id):
			pieces[id].node.free()
	pieces = next
	return plain


func _place(next: Dictionary, asset: String, home: Vector3i, pose: Transform3D, lean := 0) -> void:
	var id := asset+str(home)
	if next.has(id):
		return
	var item: Dictionary = pieces.get(id,{})
	var fresh := item.is_empty()
	if fresh:
		var model := VoxelArt.make(asset)
		if model==null:
			return
		model.name = asset+"_%d_%d"%[home.x,home.z]
		_holder.add_child(model)
		var edge := Vector3.ZERO
		if asset=="lib_shelf_end":
			edge = Vector3.RIGHT*signf(pose.origin.x)
		elif asset in ["lib_shelf_wall","lib_shelf_gallery","lib_balustrade"]:
			edge = Vector3.BACK*signf(pose.origin.z)
		item = {"node":model,"asset":asset,"edge":edge,"lean":0}
	next[id] = item
	var body: Node3D = item.node
	body.transform = pose
	if item.lean==lean:
		return
	var mark := body.get_node_or_null("Leaning")
	if mark!=null:
		mark.free()
	if lean!=0:
		# A gold chevron points to the side that tipped, including when
		# joining late. Only a witnessed change sheds a few visual books.
		var warning := Node3D.new()
		warning.name = "Leaning"
		body.add_child(warning)
		for half: int in [-1,1]:
			var strip := MeshInstance3D.new()
			strip.mesh = BoxMesh.new()
			strip.material_override = _gold
			strip.position = Vector3(half*0.37,CASE.y+0.04,0)
			strip.rotation.y = half*lean*0.47
			strip.scale = Vector3(0.94,0.065,0.13)
			warning.add_child(strip)
		if not fresh and item.lean==0:
			for i in mini(3,Tuning.i("lib.hazard_books")):
				var book := FallingBook.new()
				warning.add_child(book)
				book.drop(i,lean)
	item.lean = lean


## Local flourishes attached to the case. No colliders, debris registry
## or book identities. Removing the shelf also stops its falling books.
class FallingBook extends Node3D:
	var origin := Vector3.ZERO
	var velocity := Vector3.ZERO
	var spin := Vector3.ZERO
	var age := 0.0

	func drop(i: int, lean: int) -> void:
		VoxelArt.place(self,"lib_book_"+"abc"[i],Vector3.ZERO)
		position = Vector3(0.7*(i-1),2.45,lean*0.30)
		origin = global_position
		velocity = global_basis.z*lean*(0.9+0.25*i)+Vector3.UP*0.4
		spin = Vector3(1.5*lean,0.6*(i-1),0)

	func _process(dt: float) -> void:
		age += dt
		var point := origin + velocity*age + Vector3.DOWN*4.905*age*age
		if point.y<=0.05 or age>=1.0:
			queue_free()
			return
		global_position = point
		rotation = spin*age


func sightline(camera: Vector3) -> void:
	for normal: Vector3 in edges:
		var inset := Tuning.f("lib.size_x_m")*0.5-0.5 if normal.x!=0 else Tuning.f("lib.nave_half_z_m")-0.25
		edges[normal].visible = camera.dot(normal)<inset
	for item: Dictionary in pieces.values():
		if item.edge!=Vector3.ZERO:
			item.node.visible = edges.has(item.edge) and edges[item.edge].visible


func obstructed(camera: Vector3, target: Vector3) -> bool:
	var box := AABB(Vector3(-CASE.x*0.5,0,-CASE.z*0.5),CASE)
	for item: Dictionary in pieces.values():
		if item.asset=="lib_bookcase":
			var shelf: Node3D = item.node
			if box.intersects_segment(shelf.to_local(camera),shelf.to_local(target))!=null:
				return true
	return false

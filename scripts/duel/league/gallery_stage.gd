extends SubViewport
## A read-only model in its own World3D. No court, colliders, wizard
## controllers, projectiles or physics are created on a spectator's machine.
const Feed := preload("res://scripts/duel/league/gallery_feed.gd")
const Market := preload("res://scripts/ordan/maps/market_views.gd")
const Library := preload("res://scripts/duel/league/gallery_library.gd")
const RIM := Color("dea965")
const INK := Color("102437")
const FLOORS := {"lake":"244860","library":"423642","alchemy_lab":"234252",
	"greenhouse":"173e3c","graveyard":"35334b","bell_market":"462d42"}
var eye := Camera3D.new()
var actors := []
var cover := Node3D.new()
var market: Market
var library: Library
var pedestals := PackedVector2Array()
var bells: Array[Node3D] = []
var warnings: Array[MeshInstance3D] = []
var shots := []
var selected := -1
var _layout := []
var _centre := Vector3.ZERO
var _wide := 0.0
var _elapsed := 0.0
var _materials := {}


func install(board: Control, area: Rect2, arena: String, friends := 0, teams := false) -> void:
	size = Vector2i(960,600)
	own_world_3d = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	board.add_child(self)
	add_child(eye)
	add_child(cover)
	eye.current = true
	_centre = Vector3(area.get_center().x,1,area.get_center().y)
	var x := area.size.x
	var z := area.size.y
	_wide = maxf((x*0.924+z*0.383)/1.6, (z*0.924+x*0.383)*0.707) * 1.08 + 3.0
	# Never build from a network-supplied path or arbitrary floor size.
	pedestals = Feed.market_layout(arena,area,friends,teams,false)
	if not pedestals.is_empty():
		market = Market.new()
		market.name = "BellMarket"
		add_child(market)
		market.gallery(area)
		# Frame the exposed edges of the paving like a small gaming board.
		var span := area.size.x + 9.0
		_piece(market, Vector3.DOWN*0.14, Vector3(span+0.28,0.26,span+0.28), RIM)
		_piece(market, Vector3.DOWN*0.64, Vector3(span,0.74,span), INK)
		_piece(market, Vector3.DOWN*1.12, Vector3(span-0.34,0.22,span-0.34), RIM)
		# Include the two far belfries above the playable square.
		_centre.y += 3.3
		_wide += 14.0
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b182b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e3eaff")
	env.ambient_light_energy = 0.75
	eye.environment = env
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-55,-35,0)
	light.light_color = Color("fff0d9")
	light.light_energy = 1.15
	if arena=="library" and Library.supports(area,friends,teams):
		library = Library.new()
		library.name = "GreatLibrary"
		add_child(library)
		library.build(cover,friends,teams)
		env.background_color = Color("141b32")
		env.ambient_light_color = Color("c1caeb")
		env.ambient_light_energy = 0.94
		light.rotation_degrees = Vector3(-49,-26,0)
		light.light_color = Color("ffdfb8")
		light.light_energy = 1.55
		_centre.y = 5.6
		_wide += 6.2
		_piece(library,Vector3.DOWN*0.11,Vector3(x,0.14,z),RIM)
		_piece(library,Vector3.DOWN*0.05,Vector3(x-0.21,0.06,z-0.21),Color("4a3840"))
		_piece(library,Vector3.DOWN*0.50,Vector3(x-0.22,0.64,z-0.22),INK)
		_piece(library,Vector3.DOWN*0.87,Vector3(x-0.36,0.10,z-0.36),RIM)
		return
	_ground(area,Color(FLOORS.get(arena,"203549")))


func _paint(item: MeshInstance3D, tint: Color, lit := true) -> void:
	var key := tint.to_html() + str(lit)
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		if not lit:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if tint.a<1:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_materials[key] = mat
	item.material_override = _materials[key]


func _piece(parent: Node, pos: Vector3, dims: Vector3, tint: Color, taper := -1.0, lit := true) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	if taper<0:
		item.mesh = BoxMesh.new()
	else:
		var mesh := CylinderMesh.new()
		mesh.height = 1
		mesh.bottom_radius = 0.5
		mesh.top_radius = 0.5*taper
		mesh.radial_segments = 10
		mesh.rings = 1
		item.mesh = mesh
	item.scale = dims
	item.position = pos
	_paint(item,tint,lit)
	parent.add_child(item)
	return item


func _ground(area: Rect2, tone: Color) -> void:
	var base := Node3D.new()
	add_child(base)
	base.position = Vector3(area.get_center().x,0,area.get_center().y)
	var x := area.size.x
	var z := area.size.y
	_piece(base,Vector3.DOWN*0.42,Vector3(x+0.35,0.32,z+0.35),RIM)
	_piece(base,Vector3.DOWN*0.15,Vector3(x,0.3,z),tone)
	for i in range(-4,5):
		var paint := RIM if absi(i)==4 else tone.lightened(0.09)
		var width := 0.095 if absi(i)==4 else 0.027
		_piece(base,Vector3(x*i/8,0,0),Vector3(width,0.025,z),paint)
		_piece(base,Vector3(0,0,z*i/8),Vector3(x,0.025,width),paint)
	var d := minf(x,z)*0.32
	_piece(base,Vector3.UP*0.01,Vector3(d,0.03,d),RIM,1)
	_piece(base,Vector3.UP*0.02,Vector3(d*0.97,0.04,d*0.97),tone,1)
	for i in 2:
		_piece(base,Vector3.UP*0.04,Vector3(d*0.39,0.016,d*0.39),tone.lightened(0.15)).rotation.y = i*PI/4


func _actor(slot: int, tint: Color) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var robe := Node3D.new()
	root.add_child(robe)
	_piece(robe,Vector3.DOWN*0.46,Vector3(0.96,1.05,0.96),tint.darkened(0.28),0.56)
	_piece(robe,Vector3.DOWN*0.12,Vector3(0.72,0.09,0.72),RIM,1)
	_piece(robe,Vector3.UP*0.07,Vector3(0.83,0.3,0.83),tint,0.56)
	_piece(robe,Vector3.UP*0.38,Vector3.ONE*0.46,INK)
	for side in [-1,1]:
		_piece(robe,Vector3(0.09*side,0.4,0.24),Vector3(0.055,0.09,0.035),RIM,-1,false)
	_piece(robe,Vector3.UP*0.61,Vector3(1,0.09,1),tint,1)
	_piece(robe,Vector3.UP*0.95,Vector3(0.68,0.65,0.68),tint,0.04).rotation.z = 0.17
	_piece(robe,Vector3(0.4,0.07,0.29),Vector3(0.2,0.21,0.68),tint)
	_piece(robe,Vector3(0.4,0.12,0.87),Vector3(0.08,0.08,0.74),RIM).rotation.x = -0.18
	var spark := _piece(robe,Vector3(0.4,0.19,1.25),Vector3.ONE*0.37,tint,-1,false)
	spark.rotation_degrees = Vector3(45,0,45)
	var ward := _piece(robe,Vector3.ZERO,Vector3.ONE*2.5,Color(tint,0.30),1,false)
	var shell := SphereMesh.new()
	shell.radius = 0.5
	shell.height = 1
	ward.mesh = shell
	var fallen := Node3D.new()
	root.add_child(fallen)
	for sign_ in [-1,1]:
		_piece(fallen,Vector3.DOWN*0.91,Vector3(1.4,0.12,0.23),tint,-1,false).rotation.y = PI*0.25*sign_
	var tag := Label3D.new()
	root.add_child(tag)
	tag.text = "ABCDEFGH"[slot]
	tag.modulate = tint
	tag.font_size = 52
	tag.outline_size = 14
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	return {"root":root,"robe":robe,"ward":ward,"spark":spark,"fallen":fallen,"tag":tag}


## A small halo marks the source. It conveys no inferred deadline or
## blast radius. Unknown samples hide every model and halo.
func set_bells(states: PackedByteArray) -> void:
	if market==null:
		return
	var known := states.size()==pedestals.size()
	if known and bells.is_empty():
		var halo := TorusMesh.new()
		halo.outer_radius = 1.11
		halo.inner_radius = 0.91
		halo.rings = 32
		halo.ring_segments = 8
		for i in pedestals.size():
			var at := pedestals[i]
			var bell := Market.Models.dress(market,"bell")
			bell.name = "StreetBell%d"%i
			bell.position = Vector3(at.x,0,at.y)
			bell.rotation.y = atan2(at.x,at.y)
			var ring := MeshInstance3D.new()
			ring.name = "Warning"
			ring.mesh = halo
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring.position.y = 1.18
			_paint(ring,Color("ffdc65"),false)
			bell.add_child(ring)
			bells.append(bell)
			warnings.append(ring)
	for i in bells.size():
		bells[i].visible = known and states[i]!=Feed.Bell.SPENT
		warnings[i].visible = known and states[i]==Feed.Bell.WARNING


## The public frame contains dimensions rounded to 5 cm and no base
## elevation. Only the two known ground-level market models qualify.
func _market_cover(dims: Vector3, at: Vector3, yaw: float) -> bool:
	var asset: String
	if dims.is_equal_approx(Vector3(3.10,0.90,0.60)):
		asset = "ac_low_wall"
	elif dims.is_equal_approx(Vector3(2.40,1.80,0.15)):
		asset = "ac_wood_screen"
	else:
		return false
	var model := VoxelArt.make(asset)
	if model==null:
		return false
	model.name = "%s_%d"%[asset,cover.get_child_count()]
	model.position = at
	model.rotation.y = yaw
	cover.add_child(model)
	if asset=="ac_low_wall":
		Market.Models.accent(model,"bell_market")
	return true


func _props(layout: Array) -> void:
	if layout==_layout:
		return
	_layout = layout
	var plain := cover
	if library!=null:
		layout = library.present(layout)
		plain = library.unknown
	for item in plain.get_children():
		item.free()
	for prop: Array in layout:
		var dims: Vector3 = prop[2]
		if market!=null and _market_cover(dims,prop[0],prop[1]):
			continue
		var column := dims.x==0
		if column:
			dims.x = dims.z
		var at: Vector3 = prop[0]
		var tint := Color("4a7181") if column else Color("765544" if dims.z<0.4 else "465569")
		_piece(plain,at+Vector3.UP*dims.y*0.5,dims,tint,1 if column else -1).rotation.y = prop[1]
		var cap := Vector3(dims.x+0.035,0.065,dims.z+0.035)
		_piece(plain,at+Vector3.UP*dims.y,cap,RIM,1 if column else -1).rotation.y = prop[1]


func _flights(active: Array) -> void:
	while shots.size()<active.size():
		shots.append(_piece(self,Vector3.ZERO,Vector3.ONE,RIM,-1,false))
	for i in shots.size():
		var item: MeshInstance3D = shots[i]
		item.visible = i<active.size()
		if not item.visible:
			continue
		var a: Vector3 = active[i][0]
		var b: Vector3 = active[i][1]
		var axis := b-a
		item.position = (a+b)*0.5
		item.basis = Basis.IDENTITY
		if axis.length_squared()>0.0001:
			item.basis = Basis.looking_at(axis,Vector3.RIGHT if absf(axis.normalized().y)>0.95 else Vector3.UP)
			item.scale = Vector3(0.14,0.14,axis.length())
		else:
			item.scale = Vector3.ONE*0.44
		_paint(item,Wizard.school_color(active[i][2]),false)


func accept(sheet: Dictionary, colors: Array, slot: int) -> void:
	var frame := Feed.Frame.read(sheet.scene,sheet.figures.size())
	var fresh := actors.is_empty()
	for i in sheet.figures.size():
		if fresh:
			actors.append(_actor(i,colors[i]))
		var actor: Dictionary = actors[i]
		var fig: Array = sheet.figures[i]
		var pose: Vector2 = frame.poses[i]
		var p := Vector3(fig[0].x,1.0 if fig[1] else maxf(1.0,pose.x),fig[0].y)
		var root: Node3D = actor.root
		if fresh or actor.fallen.visible!=fig[1] or root.position.distance_to(p)>4.0:
			root.position = p
			root.rotation.y = pose.y
		actor.start = root.position
		actor.end = p
		actor.yaw = root.rotation.y
		actor.facing = pose.y
		actor.fallen.visible = fig[1]
		actor.robe.visible = not fig[1]
		actor.ward.visible = fig[2]
		actor.spark.visible = fig[3]!=""
		if actor.spark.visible:
			_paint(actor.spark,Wizard.school_color(fig[3]),false)
		actor.tag.position.y = -0.3 if fig[1] else 1.8
	_props(frame.cover)
	_flights(frame.shots)
	_elapsed = 0.0
	follow(slot)


func follow(slot: int) -> void:
	selected = slot if slot>=0 and slot<actors.size() else -1
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL if selected<0 else Camera3D.PROJECTION_PERSPECTIVE
	eye.size = _wide
	eye.fov = 55
	for i in actors.size():
		actors[i].tag.pixel_size = _wide*0.00072 if selected<0 else 0.006
		actors[i].tag.visible = i!=selected
	_position_eye()


func _position_eye() -> void:
	if selected<0:
		eye.position = _centre + Vector3(0.383,1,0.924)*(_wide+20)
		eye.look_at(_centre)
	else:
		var target: Node3D = actors[selected].root
		var ahead := target.basis.z
		eye.position = target.position - ahead*7.5 + Vector3.UP*5.8
		eye.look_at(target.position+ahead*2.5)
	if market!=null:
		market.sightline(eye.position)
	if library!=null:
		library.sightline(eye.position)
		if selected>=0:
			# Keep actual obstacles in place, including a shelf directly
			# behind the followed wizard. Pitch up over that shelf.
			var subject: Node3D = actors[selected].root
			if library.obstructed(eye.position,subject.position):
				eye.position = subject.position - subject.basis.z*1.55 + Vector3.UP*7.5
				eye.look_at(subject.position+subject.basis.z*1.1)
				library.sightline(eye.position)


func _process(dt: float) -> void:
	if _elapsed>=Feed.PERIOD or actors.is_empty():
		return
	_elapsed = minf(Feed.PERIOD,_elapsed+dt)
	var blend := _elapsed/Feed.PERIOD
	for actor: Dictionary in actors:
		actor.root.position = actor.start.lerp(actor.end,blend)
		actor.root.rotation.y = lerp_angle(actor.yaw,actor.facing,blend)
	if selected>=0:
		_position_eye()

extends Node3D
## Two practical lessons. Only projectile contacts and a real wall crossing
## the ink channel advance the mechanism. Failed attempts cost no progress.
const LAMP := Vector3(0,1.36,-1.85)
const PRESS := Vector3(0,1.2,1.85)
const SEED := Vector3(-1.45,0.95,-1.55)
const MILL := Vector3(-2.45,1.32,1.8)
const TRACK := 2.50
const TRAVEL_S := 0.95
const STEEL := "9fb3c8"
const DRAIN := Vector3(1.36,0.06,-1.55)
const GOLD := "e2a857"
const WOOD := "703c34"
const BRASS := "9e653f"
const DARK := "292039"
const MINT := "57f7d9"
var d: CreatureDirector
var phase := 0
var library := false
var completed := -1.0
var opened := -1.0
var targets: Array[Vector3] = []
var _flame: Node3D
var _rotor: Node3D
var _page: Node3D
var _plant: Node3D
var _water: Node3D
var _ink: Node3D
var _seal: Node3D
var _guide: Node3D
var _glow: OmniLight3D
var _materials := {}
var mill: Area3D
var rail_serial := 0
var rail_fraction := 0.0
var blocked := false
var _clearance: PhysicsShapeQueryParameters3D
var _magnet: Node3D
var _sparks: Node3D


func start(owner_trial: CreatureDirector) -> void:
	d = owner_trial
	library = d.activity == "scribe"
	if library:
		targets.assign([LAMP,PRESS])
	else:
		targets.assign([SEED,MILL,DRAIN])
	for i in 2:
		var target := Area3D.new()
		target.collision_layer = SpellLayers.LAYER_SPELL
		target.collision_mask = 0
		target.set_meta("lesson_target",i)
		var shape := CollisionShape3D.new()
		shape.shape = Courtyard._box(Vector3(1.08,1.58,1.36))
		target.add_child(shape)
		add_child(target)
		target.position = targets[i]
		if not library and i==1:
			mill = target
	if not d.yard.headless:
		if library:
			_bindery()
		else:
			_aqueduct()
		_light()


func focus() -> Vector3:
	return targets[mini(phase,targets.size()-1)]


func lesson() -> Dictionary:
	if completed >= 0.0:
		return {}
	if library:
		return {"school":"fire" if phase==0 else "earth","bolt":true,
			"goal":Loc.t("Light the reading lamp with a Fire Bolt.") if phase==0 else Loc.t("Strike the brass lock with an Earth Bolt.")}
	match phase:
		0: return {"school":"water","bolt":true,"goal":Loc.t("Water the wilted seed with a Water Bolt.")}
		1: return {"school":"air","bolt":false,"goal":Loc.t("Step close. Spin the mill with an Air Burst.")}
		_: return {"school":"earth","bolt":false,"wall":true,"goal":Loc.t("Block the ink at the gold grate with an Earth Wall.")}


func hit(slot: int, spec: SpellSpec) -> void:
	if slot != phase or completed >= 0.0 or spec.backfire or spec.quality == RecognitionResult.Quality.CRUMBLE:
		return
	var plan := lesson()
	if spec.subject == plan.school and spec.form == ("bolt" if plan.bolt else "burst"):
		_advance()


## A detour costs only footsteps. Metal buys a clear shot from the mill
## bank, but never spins the sails, creates a wall or advances a lesson.
func mill_offer() -> bool:
	return not library and phase==2 and rail_serial==0 and d.player().z>0.0 \
		and d.player().x<MILL.x and d.caster.symbols.has(d.glyph("metal"))


func pull_mill(area: Area3D, spec: SpellSpec, serial: int) -> void:
	if library or phase!=2 or rail_serial!=0 or area!=mill or spec==null or spec.subject!="metal" \
			or spec.form!="bolt" or spec.payload!="" or spec.copies!=1 or spec.backfire \
			or spec.quality!=RecognitionResult.Quality.CLEAN:
		return
	var ev: CastEvent = d.projectiles.event_for(serial)
	if ev==null or ev.spec!=spec or ev.caster!=d.wizard or ev.mana_before<=ev.mana_after:
		return
	rail_serial = serial
	_clearance = PhysicsShapeQueryParameters3D.new()
	_clearance.shape = Courtyard._box(Vector3(1.16,2.12,1.88))
	_clearance.collision_mask = d.projectiles.BODIES
	d.flash(mill.global_position,Color(STEEL),0.51)


func _slide(dt: float) -> void:
	var next := minf(1.0,rail_fraction+dt/TRAVEL_S)
	var to := MILL+Vector3.BACK*TRACK*smoothstep(0.0,1.0,next)
	# Check the carriage against actual cover and the student. The
	# rails resume as soon as the obstruction moves, at no extra cost.
	_clearance.transform = Transform3D(Basis.IDENTITY,to+Vector3.DOWN*0.18)
	blocked = not get_world_3d().direct_space_state.intersect_shape(_clearance,1).is_empty()
	if blocked:
		return
	rail_fraction = next
	mill.position = to
	if rail_fraction>=1.0:
		d.flash(to,Color(MINT),0.43)
		_clearance = null


func wall(field: Dictionary) -> void:
	if library or phase != 2 or field.enemy or field.spec.subject != "earth" or field.spec.quality == RecognitionResult.Quality.CRUMBLE:
		return
	# Cross the actual width of the wall with the flowing section of canal.
	var half: Vector3 = Vector3(-field.axis.z,0,field.axis.x) * field.reach
	var at: Vector3 = field.center
	if Geometry2D.segment_intersects_segment(Vector2(-1.15,DRAIN.z), Vector2(4.0,DRAIN.z),
			Vector2(at.x-half.x,at.z-half.z),Vector2(at.x+half.x,at.z+half.z)) != null:
		_advance()


func _advance() -> void:
	phase += 1
	opened = d.clock
	if phase == targets.size():
		completed = d.clock
	if _glow:
		_light()


func tick(dt: float) -> bool:
	if _clearance!=null and completed<0:
		_slide(dt)
	return completed >= 0.0 and d.clock >= completed+1.55


func _process(dt: float) -> void:
	if not is_instance_valid(_glow):
		return
	var time := d.clock
	var u := clampf((time-opened)/1.15,0,1)
	_guide.position.y = focus().y+1.14+0.085*sin(time*3.6)
	_guide.rotation.y += 1.6*dt
	if library:
		_flame.visible = phase>0
		_flame.scale.y = 0.96+0.1*sin(time*12.2)
		_seal.visible = phase<2
		_page.position.y = 1.6+(smoothstep(0,1,u)*0.99+0.05*sin(time*4) if phase==2 else 0.0)
		_page.rotation.z = -0.04+1.2*u if phase==2 else -0.04
		_page.rotation.y = 0.2*sin(time*2.7) if phase==2 else 0.0
	else:
		if phase>=2:
			_rotor.rotation.x += dt*4.1
		_magnet.visible = phase==2
		_sparks.visible = phase==2 and _clearance!=null and not blocked
		if _sparks.visible:
			for i in _sparks.get_child_count():
				var v := fposmod(time*2.4+i*0.17,1.0)
				_sparks.get_child(i).position = Vector3(-0.47,0.15+v*(1.0-v),(-0.2-v)*0.79)
		_plant.scale = Vector3.ONE*(0.38 if phase==0 else (1.0+0.75*u if phase==3 else 1.0))
		_plant.rotation.z = 0.65 if phase==0 else 0.06*sin(time*3.3)
		_water.visible = phase>0
		_ink.visible = phase==2
		for i in _ink.get_child_count():
			var f := fposmod(i*0.077+time*0.48,1.0)
			_ink.get_child(i).position = Vector3(4.08-f*5.54,0.29+sin(f*PI)*0.33,DRAIN.z)
		_seal.visible = phase==2


func _box(parent: Node3D, at: Vector3, dimensions: Vector3, paint: String, glow:=0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = dimensions
	var key := paint+str(glow)
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(paint)
		mat.roughness = 0.7
		if glow>0:
			mat.emission_enabled = true
			mat.emission = mat.albedo_color
			mat.emission_energy_multiplier = glow
		_materials[key] = mat
	cube.material = _materials[key]
	m.mesh = cube
	parent.add_child(m)
	m.position = at
	return m


func _pivot(at: Vector3) -> Node3D:
	var part := Node3D.new()
	add_child(part)
	part.position = at
	return part


func _light() -> void:
	if not _glow:
		_glow = OmniLight3D.new()
		_glow.omni_range = 3.4
		add_child(_glow)
		_guide = _pivot(Vector3.ZERO)
		for i in 2:
			_box(_guide,Vector3.ZERO,Vector3(0.18,0.18,0.18) if i==0 else Vector3(0.09,0.41,0.09),GOLD,1.6).rotation.x = PI*0.25 if i==0 else 0.0
	_guide.visible = completed<0
	_guide.position = focus()
	_glow.position = focus()+Vector3(-0.52,0.55,0)
	_glow.light_color = Color("94a9ff" if library and phase==0 else (GOLD if completed<0 else MINT))
	_glow.light_energy = 0.44 if library and phase==0 else 1.3


func _pedestal(at: Vector3, h: float, carriage: Node3D = null) -> void:
	var base := Vector3(at.x,0,at.z) if carriage==null else Vector3.DOWN*h
	var root: Node3D = self if carriage==null else carriage
	_box(root,base+Vector3.UP*h*0.5,Vector3(0.56,h,0.56),WOOD)
	for i in [0.1,h-0.08]:
		_box(root,base+Vector3.UP*i,Vector3(0.85,0.15,0.85),BRASS)
		_box(root,base+Vector3.UP*(i+0.09),Vector3(0.75,0.045,0.75),GOLD)
	for z in [-1,1]:
		_box(root,base+Vector3(-0.29,h*0.5,z*0.22),Vector3(0.06,h,0.055),BRASS)


func _bindery() -> void:
	_pedestal(LAMP,0.94)
	for y in [-0.39,0.44]:
		_box(self,LAMP+Vector3.UP*y,Vector3(0.79,0.12,0.79),GOLD,0.2)
	for step in 3:
		var span := 0.72-step*0.22
		_box(self,LAMP+Vector3.UP*(0.55+0.12*step),Vector3(span,0.13,span),BRASS)
	for x in [-1,1]:
		for z in [-1,1]:
			_box(self,LAMP+Vector3(x*0.29,0,z*0.29),Vector3(0.065,0.79,0.065),GOLD)
	_box(self,LAMP,Vector3(0.28,0.49,0.28),"392d48")
	_flame = _pivot(LAMP)
	_box(_flame,Vector3.ZERO,Vector3(0.35,0.51,0.35),"ffad42",3.4)
	_box(_flame,Vector3.UP*0.26,Vector3(0.22,0.24,0.22),"fff9b1",2.0).rotation.x = PI/4
	var fire := OmniLight3D.new()
	fire.light_color = Color("ffae43")
	fire.light_energy = 3.0
	fire.omni_range = 4.4
	_flame.add_child(fire)
	_pedestal(PRESS,0.9)
	_box(self,PRESS,Vector3(0.88,0.59,1.42),WOOD)
	for s in [-1,1]:
		_box(self,PRESS+Vector3.UP*s*0.28,Vector3(0.95,0.085,1.48),DARK)
		_box(self,PRESS+Vector3(0,0,s*0.52),Vector3(0.94,0.62,0.095),GOLD)
	_seal = _pivot(PRESS+Vector3.LEFT*0.5)
	_box(_seal,Vector3.ZERO,Vector3(0.11,0.42,0.42),GOLD,0.5).rotation.x = PI/4
	_box(_seal,Vector3.LEFT*0.06,Vector3(0.08,0.23,0.22),"c53833").rotation.x = PI/4
	_box(_seal,Vector3.LEFT*0.12,Vector3(0.03,0.16,0.065),DARK)
	_page = _pivot(PRESS+Vector3.UP*0.4)
	_box(_page,Vector3.ZERO,Vector3(0.92,0.05,0.77),"ffdf92",0.24)
	for i in 5:
		_box(_page,Vector3(0.25-i*0.123,0.03,0),Vector3(0.045,0.02,0.54-i*0.04),DARK)
	_box(_page,Vector3(-0.30,0.04,0.2),Vector3(0.13,0.03,0.13),"bc3229").rotation.y = PI/4
	for i in 11:
		_box(_flame,Vector3(0,-1.32,0.53+i*0.26),Vector3(0.105,0.05,0.105),GOLD,1.8).rotation.y = PI/4


func _aqueduct() -> void:
	_pedestal(SEED,0.7)
	_plant = _pivot(Vector3(SEED.x,0.75,SEED.z))
	_box(_plant,Vector3.UP*0.41,Vector3(0.09,0.84,0.09),"3c995e")
	for i in 6:
		var spoke := Node3D.new()
		_plant.add_child(spoke)
		spoke.rotation.y = i*2.4
		_box(spoke,Vector3(0,0.16+i*0.087,0.2),Vector3(0.2,0.07,0.54),"83c550" if i%2 else "28945d",0.25).rotation.x = -0.58
		_box(spoke,Vector3(0,0.9,0.14),Vector3(0.18,0.14,0.31),"ff837f",0.75).rotation.x = -0.72
	_box(_plant,Vector3.UP*0.98,Vector3.ONE*0.22,GOLD,1.4)
	_pedestal(MILL,MILL.y,mill)
	_rotor = Node3D.new()
	mill.add_child(_rotor)
	_rotor.position = Vector3.LEFT*0.48
	_rail_art()
	for i in 6:
		var blade := Node3D.new()
		_rotor.add_child(blade)
		blade.rotation.x = i*PI/3
		_box(blade,Vector3.UP*0.52,Vector3(0.1,0.85,0.07),GOLD)
		_box(blade,Vector3(0,0.58,0.16),Vector3(0.06,0.61,0.27),"30a9a6" if i%2==0 else "efe0b0",0.35).rotation.y = 0.46
	_box(_rotor,Vector3.ZERO,Vector3.ONE*0.32,GOLD,0.7).rotation.x = PI/4
	_water = _pivot(Vector3.ZERO)
	_ink = _pivot(Vector3.ZERO)
	_seal = _pivot(DRAIN)
	for i in 13:
		_box(_ink,Vector3.ZERO,Vector3(0.31,0.103,0.15),"b85dff",1.9).rotation.x = PI*i/5
	_pedestal(Vector3(4.14,0,DRAIN.z),0.84)
	_box(self,Vector3(4.08,0.56,DRAIN.z),Vector3(0.72,0.46,0.57),GOLD)
	_box(self,Vector3(3.7,0.56,DRAIN.z),Vector3(0.12,0.31,0.36),"883dd8",0.8)
	for sign_z in [-1,1]:
		_box(self,DRAIN+Vector3(0,0,sign_z*0.4),Vector3(5.24,0.12,0.12),BRASS)
	_box(_water,DRAIN,Vector3(5.22,0.035,0.71),"248cbd",0.8)
	for i in range(-3,4):
		_box(_seal,Vector3(i*0.17,0.115,0),Vector3(0.086,0.08,1.52),GOLD,1.7)


func _rail_art() -> void:
	var bed := _pivot(MILL.slide(Vector3.UP))
	for i in 7:
		_box(bed,Vector3(0,0.034,-0.39+i*0.54),Vector3(0.94,0.064,0.15),WOOD)
	for side in [-1,1]:
		_box(bed,Vector3(0.27*side,0.086,TRACK*0.5),Vector3(0.10,0.07,TRACK+1.08),STEEL,0.27)
		_box(bed,Vector3(0.27*side,0.19,TRACK+0.51),Vector3(0.21,0.33,0.16),BRASS)
	# The bright horseshoe on the axle reads like the Metal glyph.
	_magnet = Node3D.new()
	mill.add_child(_magnet)
	_magnet.position = Vector3.LEFT*0.62
	_magnet.visible = false
	_box(_magnet,Vector3.ZERO,Vector3(0.072,0.55,0.58),DARK)
	_box(_magnet,Vector3(-0.064,0.16,0),Vector3(0.07,0.084,0.27),STEEL,1.4)
	for side in [-1,1]:
		_box(_magnet,Vector3(-0.064,-0.02,side*0.153),Vector3(0.07,0.31,0.082),STEEL,1.4)
		_box(_magnet,Vector3(-0.064,0.117,side*0.126),Vector3(0.07,0.12,0.078),STEEL,1.4).rotation.x = -side*0.72
		_box(_magnet,Vector3(-0.064,-0.19,side*0.153),Vector3(0.08,0.075,0.098),MINT,1.32)
	_sparks = Node3D.new()
	mill.add_child(_sparks)
	_sparks.position = Vector3.DOWN*MILL.y
	_sparks.visible = false
	for i in 6:
		_box(_sparks,Vector3.ZERO,Vector3(0.065,0.058,0.13),MINT if i%2 else GOLD,1.1).rotation.x = 0.77

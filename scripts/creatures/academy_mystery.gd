extends Node3D
## Two practical lessons. Only projectile contacts and a real wall crossing
## the ink channel advance the mechanism. Failed attempts cost no progress.
const LAMP := Vector3(0,1.36,-1.85)
const PRESS := Vector3(0,1.2,1.85)
const SEED := Vector3(-1.45,0.95,-1.55)
const MILL := Vector3(-2.45,1.32,1.8)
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


func tick(_dt: float) -> bool:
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


func _pedestal(at: Vector3, h: float) -> void:
	var base := Vector3(at.x,0,at.z)
	_box(self,base+Vector3.UP*h*0.5,Vector3(0.56,h,0.56),WOOD)
	for i in [0.1,h-0.08]:
		_box(self,base+Vector3.UP*i,Vector3(0.85,0.15,0.85),BRASS)
		_box(self,base+Vector3.UP*(i+0.09),Vector3(0.75,0.045,0.75),GOLD)
	for z in [-1,1]:
		_box(self,base+Vector3(-0.29,h*0.5,z*0.22),Vector3(0.06,h,0.055),BRASS)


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
	_pedestal(MILL,1.32)
	_rotor = _pivot(MILL+Vector3.LEFT*0.48)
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

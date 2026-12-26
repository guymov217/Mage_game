extends "res://scripts/duel/alchemy_floor_art.gd"
## Murk is an opaque, knee-high bank, never a camera or vision filter.
## Black Ice is a thin wash with a bright initial frost fracture. The
## same exposed cells are used for both the art and the foot contacts.
const INDIGO := Color("141933")
const RIME := Color("56729e")
const LILAC := Color("a89fce")
const FROST := Color("a4edff")
const KNEE_M := 0.42
var black := false
var revealed := false
var quiet := false
var warning := 0.42


func begin(at: Vector3, radius_m: float, cell_m: float, dark: bool, tell: float, reduced: bool) -> void:
	black = dark
	quiet = reduced
	warning = tell
	setup(at,radius_m,cell_m,black)


func expose() -> void:
	revealed = true
	(material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint()


func finish(_shatter: bool) -> void:
	# The lower layer becomes visible on this very tick.
	hide()
	queue_free()


func _process(dt: float) -> void:
	elapsed += dt
	var n := floori(elapsed * (18.0 if elapsed < warning else 7.0))
	if elapsed >= warning and (quiet or black or revealed):
		set_process(false)
		_paint()
	elif n != frame:
		frame = n
		_paint()


func _paint() -> void:
	pen.clear_surfaces()
	if plates.is_empty():
		return
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for world: Vector3 in plates:
		var at := world-global_position
		var seed := fposmod(sin(world.x*33.1+world.z*11.8)*12.41,1.0)
		var edge := clampf(at.length()/radius,0.0,1.0)
		var grow := 1.0 if quiet else smoothstep(edge*0.22,warning,elapsed)
		if black or revealed:
			_ice(at,seed,edge,grow)
		else:
			_mist(at,seed,edge,grow)
	pen.surface_end()


func _mist(at: Vector3, seed: float, edge: float, grow: float) -> void:
	var roll := 0.0 if quiet else sin(2.8*elapsed+at.x*3.2+at.z*1.4)
	var base := INDIGO.lerp(RIME,0.26+0.34*seed+0.13*roll)
	var cap := at+U*(0.025+grow*(KNEE_M-0.08*seed+0.022*roll-0.075*edge))
	var h := width*0.501
	# Overlapping skirts hide objects only below the actual local surface.
	for j in 4:
		var a: Vector3 = CORNERS[j]*h
		var b: Vector3 = CORNERS[(j+1)%4]*h
		_quad(cap+a,cap+b,at+a,at+b,INDIGO.lerp(base,0.47))
		_tri(cap+a,cap+b,cap+U*0.018,base.lerp(LILAC,0.07*j))
	# A broken border of windblown ridges, with cold flecks tucked
	# inside the footprint. They never enlarge the physical patch.
	if edge > 0.72 or seed > 0.77:
		var crest := cap + U * 0.021
		var tangent := U.cross(at).normalized() if edge > 0.72 else X
		var drift := tangent * width * (0.13 + 0.08 * roll)
		var ridge := crest + drift + U * grow * (0.04 + 0.045 * seed)
		var wing := tangent * width * 0.36
		_tri(crest-wing,crest+wing,ridge,FROST.lerp(LILAC,seed))
		_tri(crest-wing,crest-wing*0.35,ridge,base.lerp(RIME,0.34))
		if seed > 0.77:
			var flake := ridge + U * grow * 0.045
			_tri(flake-tangent*0.026, flake+tangent*0.018, flake+U*0.021, FROST)


func _ice(at: Vector3, seed: float, edge: float, grow: float) -> void:
	var h := width*(0.28+0.22*grow)
	var centre := at+U*0.025
	var lit := revealed or elapsed < warning
	var ice := RIME.lerp(FROST,seed) if lit else INDIGO.lerp(RIME,seed*0.33)
	var alpha := 0.52 if lit else 0.18
	for j in 4:
		var a: Vector3 = centre+CORNERS[j]*h
		var b: Vector3 = centre+CORNERS[(j+1)%4]*h
		_tri(a,b,centre,Color(ice,alpha))
		if j==int(seed*4.0) and (lit or edge>0.78):
			# Fractures turn bright blue in Light. Before that only a
			# broken outer line and the cold creak give the trap away.
			var color := Color(FROST,0.95) if lit else Color(LILAC,0.29)
			var bend := centre.lerp(a.lerp(b,0.5),0.79)+U*0.009
			_tri(a,b,bend,color)
			if lit:
				var split := centre.lerp(a,0.20) + U * 0.013
				_tri(bend,bend+(a-b)*0.036,split,Color(FROST,0.92))
				_tri(split,split+(b-a)*0.027,centre.lerp(b,0.6)+U*0.01,Color(FROST,0.81))

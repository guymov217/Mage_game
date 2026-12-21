extends Node3D
## +Z is the face. Body and crown are baked once. Only the small row of
## warning chevrons and the airborne spore trail change voxel positions.
const LEAF := Color("4cbd56")
const LIME := Color("d4f348")
const GOLD := Color("ffb33f")
const SEED := Color("443238")
const INK := Color("21204b")
const TEAL := Color("5affd9")
const CORAL := Color("ff76ae")
const WHITE := Color("fffadc")

var body := VoxelShape.new()
var crown := VoxelShape.new()
var tell := VoxelShape.new()
var _last := -1
var _phase := ""


func build(pea: bool) -> void:
	add_child(body)
	body.add_child(crown)
	add_child(tell)
	tell.top_level = true
	tell.visible = false
	var cells := []
	var petals := []
	if pea:
		_bellflower(cells, petals)
	else:
		_kite(cells, petals)
	body.set_cubes(cells)
	crown.set_cubes(petals)


func _cube(cells: Array, pos: Vector3, sz: float, color: Color, energy := 0.0) -> void:
	cells.append(VoxelShape.cube(pos, sz, color, energy, 0.0 if energy > 0.5 else 1.0))


func _eyes(cells: Array, z: float, color: Color, pupil: Color) -> void:
	for side in [-1.0, 1.0]:
		var eye := Vector3(side * 0.136, 0.02, z)
		_cube(cells, eye, 0.153, color, 0.45)
		_cube(cells, eye + Vector3(-side * 0.018, -0.006, 0.070), 0.088, pupil)
		_cube(cells, eye + Vector3(-0.014, 0.022, 0.116), 0.03, WHITE, 0.6)


func _bellflower(cells: Array, petals: Array) -> void:
	# Round green body on a wound golden tendril, two broad leaf shoes.
	for x in range(-4, 5):
		for y in range(-4, 5):
			for z in range(-4, 5):
				var p := Vector3(x,y,z)
				if p.length_squared() <= 19 and p.length_squared() > 10:
					var col := LIME if y >= 2 else LEAF.lerp(LIME, (y + 4) * 0.094)
					_cube(cells, p * 0.082 + Vector3.UP * 0.04, 0.083, col)
	_eyes(cells, 0.36, WHITE, SEED)
	_cube(cells, Vector3(0, -0.1, 0.38), 0.088, SEED)
	for side in [-1.0, 1.0]:
		_cube(cells, Vector3(side * 0.22,-0.085,0.31),0.065, Color("ff8865"),0.22)
		for i in 4:
			_cube(cells, Vector3(side * (0.10 + i * 0.071),-0.44, i * 0.044), 0.126 - i * 0.01, LEAF)
	for i in 20:
		var rad := i * 0.64
		_cube(cells, Vector3(0.144 * cos(rad), -0.42 + i * 0.011, 0.144 * sin(rad)),0.079,GOLD,0.38)
	# Fluted orange bonnet, drooping tips and a pollen bell.
	for i in 8:
		var axis := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8)
		for j in 5:
			var at := axis * (0.10 + j * 0.102) + Vector3.UP * (0.46 - 0.015 * j * j)
			var col := GOLD if j == 4 else Color("ff6133").lerp(GOLD, j * 0.135)
			_cube(petals, at, 0.155 if j < 4 else 0.11, col, 0.2)
	_cube(petals, Vector3.UP * 0.55, 0.16, LEAF)
	_cube(petals, Vector3.UP * 0.66, 0.11, LIME, 0.7)


func _kite(cells: Array, petals: Array) -> void:
	# Inverted diamond with a luminous gill fringe and paired ink streamers.
	for y in range(-5, 4):
		var radius := mini(4, 5 + y)
		for x in range(-radius, radius + 1):
			var z := maxi(0, radius - absi(x))
			for depth in ([0] if z == 0 else [-z,z]):
				_cube(cells, Vector3(x,y,depth) * 0.093, 0.097, INK.lerp(Color("8349c7"), (y + 5) * 0.092))
	_eyes(cells, 0.324, TEAL, INK)
	_cube(cells, Vector3(0,-0.131,0.388), 0.126, CORAL, 0.4)
	_cube(cells, Vector3(0,-0.131,0.441), 0.08, INK)
	for side in [-1,1]:
		for j in 10:
			var at := Vector3(side * (0.26 + 0.082 * sin(j * 0.75)), -0.09 - j * 0.076, -0.045 * j)
			_cube(cells, at, 0.088 if j < 9 else 0.143, CORAL if j == 9 else TEAL, 0.61)
	# Wing canopy striped underneath, crown studded with bright spores.
	for x in range(-9,10):
		var h := absf(x) / 9.0
		var half := roundi(5.0 * (1.0 - h))
		for z in range(-half,half+1):
			var y := 0.56 - 0.28 * sqrt(h) - absf(z) * 0.046
			var rim := absi(z) == half
			var col := TEAL if rim else Color("a767ee").lerp(INK, h)
			var at := Vector3(x * 0.092, y, z * 0.09)
			_cube(petals, at, 0.098, col, 0.54 if rim else 0.07)
			if z == 0 and x % 3 == 0:
				_cube(petals, at + Vector3.UP * 0.10, 0.12, CORAL, 0.58)


func pose(a, clock: float, progress: float) -> void:
	global_position = a.pos
	rotation.y = atan2(a.axis.x, a.axis.z)
	var loading := progress if a.phase == "tell" else 0.0
	var dizzy: bool = a.phase == "stunned"
	var squash := sin(clock * 5.5) * 0.035 + 0.25 * loading + 0.76 * float(a.pain)
	body.scale = Vector3(1.0 + squash * 0.55, 1.0 - squash, 1.0 + squash * 0.55)
	body.rotation.z = sin(clock * 7.0) * (0.58 if dizzy else 0.055)
	crown.rotation.y = clock * 0.56 if a.pea else sin(clock * 2.3) * 0.21
	crown.position.y = 0.039 * sin(clock * 6) + loading * 0.065
	crown.set_fade(1.0, 1.0 + 2.35 * loading)
	body.set_fade(1.0, 1.0 + 5.0 * float(a.pain))
	var frame := floori(clock * 30)
	if frame == _last and _phase == a.phase:
		return
	_last = frame
	_phase = a.phase
	tell.visible = _phase in ["attack", "tell", "stunned"]
	if not tell.visible:
		return
	var cells := []
	if dizzy:
		for i in 5:
			var star := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 5 + clock * 4)
			_cube(cells, a.pos + star * 0.33 + Vector3.UP * 0.83, 0.095, GOLD, 1.15)
	elif a.pea:
		var side: Vector3 = a.axis.cross(Vector3.UP)
		for i in 5:
			var u := (i + fposmod(clock * 2.0, 1.0)) / 5
			var point: Vector3 = a.origin.lerp(a.goal, u)
			point.y = 0.067
			for j in range(-2,3):
				_cube(cells, point + side * j * 0.114 - a.axis * absf(j) * 0.088, 0.114, GOLD if j else WHITE, 1.1)
	else:
		var attacking := _phase == "attack"
		var center: Vector3 = a.origin.lerp(a.goal, progress) if attacking else a.goal
		for i in 40:
			var angle := i * 2.4 + clock * 3
			var wave := fposmod(i * 0.37 + clock * 0.88, 1.0)
			var axis: Vector3 = a.axis.cross(Vector3.UP) * cos(angle) + Vector3.UP * sin(angle)
			var at: Vector3 = center + axis * (1.18 * wave) - a.axis * (1.0 - wave) * 0.74
			if not attacking:
				at = a.goal.lerp(a.origin, wave) + axis * (1.0 - wave * 0.6)
			_cube(cells, at, 0.119 if attacking else 0.07, CORAL if i % 3 == 0 else TEAL, 0.91)
	tell.set_cubes(cells)

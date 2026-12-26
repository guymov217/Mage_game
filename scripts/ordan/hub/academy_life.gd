extends Node3D
## Evening classes. All moving objects are scenery on the hub's visual pass.
## The fleet does not add fighters, consume match RNG or join spell targeting.
const Paper := preload("res://scripts/ordan/hub/paper_flight.gd")
const Chimes := preload("res://scripts/ordan/hub/clapper_class.gd")
const Steam := preload("res://scripts/ordan/hub/steam_timetable.gd")
const Person := preload("res://scripts/ordan/hub/academy_person.gd")
const Ways := preload("res://scripts/ordan/hub/hub_walk.gd")
const WalkTo := preload("res://scripts/ordan/hub/people_walk.gd")
const Orchids := preload("res://scripts/ordan/maps/moon_orchids.gd")
const A := Vector3.UP
const BRASS := Color("cd8946")
const GOLD := Color("ffe593")
const BLUE := Color("77efff")
const ROBES := ["478ab5", "aa363c", "754baf", "0e867e", "ba6731", "aa4779"]
const PALE := Color("fffae7")
const PAGE := Color("efe3c4")
const INK := Color("4b3a3a")
const LEATHERS := ["6b3a2e", "2f4a57", "4d3a63", "3c5440", "7a5a2e"]
const LOOK_M := 6.5                 # a person this near looks at whoever comes by
const GLOW := """
shader_type spatial;
render_mode specular_disabled;
varying vec4 paint;
varying vec3 local;
void vertex() {
	paint = INSTANCE_CUSTOM;
	local = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}
void fragment() {
	vec3 cell = floor(local*22.0);
	float grain = fract(sin(dot(cell,vec3(21.52,16.42,37.216)))*837.132);
	vec2 side = min(UV,1.-UV);
	float edge = smoothstep(.0,.046,min(side.x,side.y));
	ALBEDO = paint.rgb * (.78+.26*grain) * (.76+.24*edge);
	ROUGHNESS = 0.86;
	EMISSION = paint.rgb * paint.a * (.66 + grain*.25);
}
"""
## The crowns of the court's trees dissolve (view metres) where they would come between the camera and the player.
const CROWN_FADE := Vector2(3.4, 5.0)
const FADE := """
	float mist = smoothstep(%.2f, %.2f, length(VERTEX));
	if (mist <= fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))))) discard;
"""
var _cube: BoxMesh
var _items := []
var _rector: Person = null
var _people := []
var _books := []
var _beds: Array[Orchids] = []
var _couriers: Array = []
var _story_stage := 0
var _steam := Steam.new()
var someone_speaks := false         # a line is up over somebody's head (academy_guide.gd): captions wait
var _air_mastered := false
var _paper_still := false
var _sky_club := {}
var _planetarium: MultiMeshInstance3D
var _last_orbit := -1.0
const STARGAZER := Vector3(5.4,0,-10.45)
const STARGAZER_YAW := -1.03
var _rings: Array[Node3D] = []
const SCHOOLS := ["fire", "earth", "water", "air"]
const LESSON_COLORS := [Color("ff8c35"), Color("f3bf6a"), Color("4ec9ff"), Color("a6f6df")]
const CYCLE_S := 21.0
const PRACTICE_S := 8.0
const BREAK_S := 18.0
const PRAISE_S := 2.0
const FX_CAPACITY := 100
var _sky: Array[MultiMeshInstance3D] = []
var _last_sample := PackedFloat32Array()
var _success := PackedFloat32Array()
var _greet := PackedFloat32Array()
var _wave_ends := PackedFloat32Array()
var _class_feet: Array[Vector3] = []
var _desk_start := 0
var _walkers := {}                 # index -> how he goes to and fro (people_walk.gd)
var _painting: MultiMesh
var _painted := 0
var _chime: AudioStreamPlayer3D
var _time := 0.0
var _assignment := -1
var _solved := false
var _seed := RandomNumberGenerator.new()
var count := 0


static func _floor_height(x: float, north: float) -> float:
	# The six risers have a continuous ramp from the court to the podium.
	if absf(x) <= 6.0 and north >= 19.0 and north < 25.0:
		return Tuning.f("hub.hall_floor_m") * (north - 19.0) / 6.0
	if absf(x) < 15.0 and north >= 25.0 and north < 59.0:
		return Tuning.f("hub.hall_floor_m")
	return 0.0


static func class_spots() -> Array:
	var result: Array[Vector3] = []
	for a in [[4.4,7],[-5.1,13.4],[5.8,16],[-8.5,4.4],[8.8,11],[-4,34],[5,37],[-8.1,42],[6,51],[23,41],[-24,44],[9.6,61],[-9,67],[18,-3.8],[-14.5,10.8],[-13,-10]]:
		var h := _floor_height(a[0],a[1])
		result.append(HubKit.at(a[0],a[1],h))
	return result


static func school_at(i: int) -> String:
	return SCHOOLS[posmod(i, SCHOOLS.size())]


func assignment(i: int) -> void:
	_assignment = i
	_solved = false
	if i >= 0:
		_success[i] = -1.0
		_last_sample[i] = -1.0


## A pupil waves the player over (academy_guide.gd).
func beckon(i: int) -> void:
	if i >= 0 and i < _wave_ends.size() and _wave_ends[i] < _time:
		_wave_ends[i] = _time + 1.42


func celebrate(i: int) -> void:
	_solved = i == _assignment
	if i >= 0 and i < _success.size():
		if school_at(i) in ["air","fire","water"]:
			_read_air_seal()
		_success[i] = _time + PRAISE_S
		_wave_ends[i] = _success[i]
		_last_sample[i] = -1.0


## Read the journal's validated flag only on entry or after passing a class.
## The journal references our schedule, so load it after both scripts are ready.
func _read_air_seal() -> void:
	var panel = load("res://scripts/ordan/hub/lesson_panel.gd")
	var air := int(panel.SUBJECTS.find("air"))
	var seals := int(panel.saved_seals())
	_air_mastered = air >= 0 and (seals & (1 << air)) != 0
	_steam.history(panel,seals)
	_refresh_flights()


func set_motion_preference(mode: String) -> void:
	_paper_still = mode in ["reduced", "off"]
	Person.Motion.still = _paper_still
	_refresh_flights()


func _refresh_flights() -> void:
	for i in [Paper.GATE, Paper.TERRACE, Steam.LIBRARY, Steam.TOWER, Chimes.STATION]:
		if i < _last_sample.size():
			_last_sample[i] = -1.0


func _paper_beat(lesson: float) -> float:
	return 3.26 if _paper_still else Paper.beat(lesson, PRACTICE_S, BREAK_S)


func _box(p: Vector3, size: Vector3, c: Color, energy := 0.14, rot := Basis.IDENTITY) -> void:
	var tint := c.srgb_to_linear()
	tint.a = energy
	var xf := Transform3D(rot.scaled_local(size), p)
	if _painting == null:
		_items.append([xf, tint])
	elif _painted < _painting.instance_count:
		_painting.set_instance_transform(_painted, xf)
		_painting.set_instance_custom_data(_painted, tint)
		_painted += 1


func _bar(p: Vector3, q: Vector3, w: float, c: Color, energy := 0.12) -> void:
	var up := p.direction_to(q)
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.95 else Vector3.RIGHT).normalized()
	_box((p+q)*0.5, Vector3(w, p.distance_to(q) + w*0.18, w), c, energy, Basis(x,up,x.cross(up)))


func _batch(id: String, place := Vector3.ZERO, moving := false) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.name = id
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = _cube
	m.instance_count = _items.size()
	for i in _items.size():
		m.set_instance_transform(i, _items[i][0])
		m.set_instance_custom_data(i, _items[i][1])
	count += _items.size()
	n.multimesh = m
	n.position = place
	n.visibility_range_end = 37.0 if moving else 114.0
	add_child(n)
	_items.clear()
	return n


func _ready() -> void:
	add_to_group(&"ordan_motion_preferences")
	var prefs: Variant = Save.get_value("settings", {})
	if prefs is Dictionary:
		set_motion_preference(str(prefs.get("camera_motion", "normal")))
	_read_air_seal()
	_seed.seed = 32185
	var sh := Shader.new()
	sh.code = GLOW
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_cube = BoxMesh.new()
	_cube.material = mat
	_court()
	_gardens()
	_hall()
	_students()
	_post_and_gardens()
	_star_watch()
	_steam.setup(self)


func _swag(a: Vector3, b: Vector3, drop: float, flags: bool) -> void:
	var prev := a
	for i in 23:
		var k := (i+1)/23.0
		var p := a.lerp(b,k) - A*(drop*4.0*k*(1.0-k))
		_bar(prev,p,0.033,BRASS)
		prev=p
		if i%2:
			var c := Color(ROBES[(i/2)%6])
			if flags and i%4 == 1:
				var yaw := Basis(A,atan2(a.z-b.z,b.x-a.x))
				for j in 4:
					_box(p-A*(0.14+j*0.2), Vector3(0.68-0.13*j,0.215,0.04), c,0.40,yaw)
				_box(p-A*0.25,Vector3(0.18,0.18,0.062), GOLD,1.5,yaw*Basis(Vector3.BACK,PI/4.0))
			else:
				_lantern(p-A*0.32,0.68 if flags else 1.0, BLUE if i%6==1 else GOLD)


func _lantern(p: Vector3, k: float, c: Color) -> void:
	_box(p,Vector3(0.22,0.40,0.22)*k,c,3.2,Basis(A,0.65))
	for i in [-1,1]:
		_box(p+A*(0.23*k*i),Vector3(0.32,0.065,0.32)*k,BRASS,0.4,Basis(A,0.65))
	_box(p-A*(0.35*k),Vector3(0.06,0.22,0.06)*k,c,1.2)


func _garden(p: Vector3, k: float, id: int) -> void:
	var leaves := Color(["257467","357d54","2b727e","804757"][id%4])
	var c := Color(["ffb762","ff7395","7fe2ff","f69aff"][id%4])
	for j in 13:
		var a := j * 2.4
		var q := p+Vector3(cos(a),0,sin(a))*k*sqrt(j/13.0)*0.73
		var h := _seed.randf_range(0.2,0.57)*minf(k,1.5)
		_box(q+A*h*0.46,Vector3(0.38*k,h,0.39*k),leaves.lightened(0.075*(j%3)),0.20,Basis(A,a))
		_box(q+A*h,Vector3(0.10,0.14,0.11),c,1.8)


func _tree(p: Vector3, h: float, i: int) -> void:
	var c := Color(["144843","203a62","812e3b","28625b","614078"][i%5])
	var w := h*0.025
	_bar(p,p+A*h*0.67,w*1.75,Color("533444"))
	for j in 8:
		var a := j*2.40
		var q := p+Vector3(cos(a)*(1.0-j*0.1)*0.23,0.48+j*0.063,sin(a)*(1.0-j*0.1)*0.23)*h
		_bar(p+A*h*(0.22+j*0.05),q,w,Color("603a33"))
		var k := h*(0.29-0.065*(j%3))
		_box(q,Vector3(k,k*0.78,k),c.lightened(0.045*(j%4)),0.11,Basis(A,a))
		_box(q+A*k*0.43,Vector3(k*0.62,k*0.3,k*0.62),c.lightened(0.06),0.15,Basis(A,a))
		if j%3 == 0:
			_lantern(q-A*(0.6*k),0.72,GOLD if i%2==0 else BLUE)


func _court() -> void:
	# Split the nearest festoon at the gate to keep the clock face in view.
	for side: float in [-1.,1.]:
		_swag(HubKit.at(2.52*side,-1.94,5.85),HubKit.at(12.12*side,8.5,6.3),1.82,true)
	_swag(HubKit.at(-12.2,15.8,6.),HubKit.at(12.2,15.8,6.),2.1,true)
	for side in [-1,1]:
		for y in [0.8,5.3,11.8,16.8]:
			_garden(HubKit.at(side*10.35,y),1.45,int(y)+side+1)
		_swag(HubKit.at(side*7.4,19,5.5),HubKit.at(side*2.5,25,6),1.65,false)
		for y in [4.6,11.0,16.0]:
			HubKit.lamp(self,HubKit.at(side*5.9,y,2.6),Color("ffd388") if y!=11 else Color("99ddff"),2.6,6.4)
	# Lanterns follow the unobstructed route to the wand-house door.
	_swag(HubKit.at(7.5,-2,4.5),HubKit.at(16.5,-4.54,4.15),0.95,false)
	for x in [12.0,19.8,23.6,28.0]:
		_garden(HubKit.at(x,-3.92),0.76,int(x))
	_batch("arrival_festival")
	# The near right one stands back from the way to the lab's door, the near left one from the library's.
	for p: Vector3 in [Vector3(-9.85,4.9,3),Vector3(-9.0,16.7,15),Vector3(9.7,3.1,5),Vector3(9.0,16.7,17)]:
		_tree(HubKit.at(p.x,p.y),5.4,int(p.z))
	var crowns := _batch("court_trees")
	var sh := Shader.new()
	sh.code = GLOW.replace("void fragment() {", "void fragment() {" + FADE % [CROWN_FADE.x, CROWN_FADE.y])
	var mat := ShaderMaterial.new()
	mat.shader = sh
	crowns.material_override = mat


func _gardens() -> void:
	# Crowns against the horizon hide the old hard end of the ground plane.
	for side in [-1,1]:
		for i in 28:
			var p := HubKit.at((39 if side==1 else -51)+_seed.randf_range(-1.6,1.6),-34+4.5*i)
			_tree(p,_seed.randf_range(7.2,15.0),i)
		for i in 22:
			_tree(HubKit.at(-49+i*4.3,88 if side==1 else -38),_seed.randf_range(6.0,14.0),i)
		_batch("moonwood")
		for y in [26,38,50,57,63]:
			var p := HubKit.at(side*16.7,y)
			_tree(p,_seed.randf_range(4.6,7.2),y)
			_garden(p,1.45,y)
			HubKit.lamp(self,p+A*2.3,Color("ffc370"),2.4,6.2)
		for y in [30,35,57,62,79]:
			_tree(HubKit.at(side*30,y),5.8,y)
		for i in 7:
			_garden(HubKit.at(side*(4+i*1.55),60.2),1.3,i)
		_swag(HubKit.at(side*15,45,6),HubKit.at(side*27,46,5),1.25,true)
		_swag(HubKit.at(side*11,58,6),HubKit.at(side*21,66,6),1.7,true)
		_swag(HubKit.at(side*21,70,6),HubKit.at(side*4.0,76,5),1.55,false)
		for i in 9:
			var p := HubKit.at(side*(4+i*2),68+sin(i)*1.7)
			_garden(p,1.15,i)
			if i%3 == 0:
				_tree(p,5.1+i*0.31,i)
		_batch("tower_gardens")
	for i in 12:
		var p := HubKit.at(-38+i*5.8,-32.0)
		_tree(p,6.5,i)
		_garden(p,1.2,i)
	for p in [Vector2(-43,19),Vector2(-44,1),Vector2(29,23),Vector2(20,22),Vector2(9,-12),Vector2(-10,-15),Vector2(-6,-22),Vector2(6,-24),Vector2(14,-24),Vector2(28,-22)]:
		_tree(HubKit.at(p.x,p.y),6.6,int(absf(p.x)))
		_garden(HubKit.at(p.x,p.y),1.7,1)
	_batch("south_orchard")


func _hall() -> void:
	var center := HubKit.at(0,33.5,3.59)
	for side in [-1,1]:
		for y in [30,39,47,54]:
			var p := HubKit.at(12.6*side,y,0.96)
			_garden(p,1.18,y)
			_lantern(p+A*2.7,1.25,GOLD)
			HubKit.lamp(self,p+A*2.4,Color("ffd392"),2.6,6.6)
		_swag(HubKit.at(10*side,25,7),HubKit.at(10*side,57,7),2.3,false)
		_swag(HubKit.at(-13.8,39+side*8,7.4),HubKit.at(13.8,39+side*8,7.4),2.8,true)
		for i in 24:
			_lantern(HubKit.at(side*(2.5+i%5*1.7),27+i*1.19,5.4+sin(i*2.3)*1.6),0.76,GOLD)
	_batch("hall_of_candles")
	HubKit.lamp(self,center,Color("6adeff"),4.4,7.6)
	for j in 4:
		var r := 0.62+j*0.34
		for i in 48:
			var p := Vector3.RIGHT.rotated(A,TAU*i/48.0)*r
			var q := p.rotated(A,TAU/48.0)
			_bar(p,q,0.034,BLUE if j%2 else GOLD,1.65)
			if i%(12+j*3) == 0:
				_box(p,Vector3.ONE*0.155,GOLD,2.7)
		if j == 0:
			for k in 4:
				_box(Vector3.ZERO,Vector3.ONE*0.60,BLUE,2.6,Basis(A,k*0.72)*Basis(Vector3.RIGHT,k*0.51))
		_rings.append(_batch("orrery",center,true))


## Who stands at place `i` of `group` (data/academy_people.json "seats"): [person, their colours].
func _who(group: String, i: int) -> Array:
	var seats: Array = Person.data().seats[group]
	var seat := String(seats[i % seats.size()]).split("@")
	return [seat[0], Person.data().school_colors[seat[1]] if seat.size() > 1 else {}]


func _scholar(from: Vector3, to: Vector3, who: Array, angle := 0.0) -> void:
	var pair := _scholar_pair(from, to, who, angle, _people.size())
	_people.append(pair[0])
	_books.append(pair[1])


## One of the academy's people and their book: [[person, from, to, yaw], book]. Visiting readers use it too, without
## taking a seat or a numbered turn in the classroom timetable.
func _scholar_pair(from: Vector3, to: Vector3, who: Array, angle: float, idx: int) -> Array:
	var person := Person.make(String(who[0]), who[1], idx)
	person.name = "student"
	person.position = from
	person.rotation.y = angle
	person.visibility_range_end = 37.0
	add_child(person)
	person.solid()
	if idx == Steam.VISITOR:
		Steam.Art.cargo(self)
	# A real book: thin boards, a round back and leaves that bow to the middle.
	var leather := Color(LEATHERS[idx % LEATHERS.size()])
	_bar(Vector3(0, 0.0, -0.125), Vector3(0, 0.0, 0.125), 0.022, leather, 0.1)
	for s: float in [-1.0, 1.0]:
		var rot := Basis(Vector3.BACK, 0.2 * s)
		_box(Vector3(s * 0.096, 0.014, 0), Vector3(0.186, 0.011, 0.262), leather, 0.1, rot)
		for j in 4:
			var leaf := Basis(Vector3.BACK, s * (0.62 - 0.22 * j))
			var at := Vector3(s * (0.024 + 0.043 * j), 0.036 + 0.004 * sin(j * 1.2), 0)
			_box(at, Vector3(0.047, 0.021, 0.24), PAGE, 0.34, leaf)
			for k in 5:
				if (j + k + idx) % 4 != 0:
					_box(at + leaf.y * 0.0108 + Vector3(0, 0, 0.038 * (k - 2)), Vector3(0.036, 0.002, 0.007), INK, 0.1, leaf)
	var book := _batch("floating_book", Vector3.ZERO, true)
	return [[person, from, to, angle], book]


func _students() -> void:
	# Walk only on continuous paved lanes. Readers face their partners.
	var ways: RefCounted = Ways.open()
	for point: Vector3 in class_spots():
		ways.keep_clear(Vector2(point.x, -point.z), 1.5)
	for a in [
		[-2.5,3.1,-2.5,11.6],[2.4,15.5,2.4,3.6],[-8.3,9,-5.5,9],[6.65,5.6,6.65,14.4],
		[-6.6,28,-6.6,40],[7.25,39,7.25,27],[9,43,9,52],[-9,53,-9,44],
		[-20.8,33,-20.8,54],[20.8,34,20.8,54],[-9,64,9,64],[-14,71.5,14,71.5],
		[4,-4,8.3,-4],[-6,-3.6,-13,-3.6],
		[-3.65,17.8,-3.65,27.5],[3.65,27.5,3.65,17.8]]:
		var h := _floor_height(a[0],a[1])
		_scholar(HubKit.at(a[0],a[1],h),HubKit.at(a[2],a[3],h),_who("walkers",_people.size()))
		_walkers[_people.size() - 1] = WalkTo.between(ways, Vector2(a[0], a[1]), Vector2(a[2], a[3]), fposmod(_people.size() * 0.618034, 1.0))
	_walkers.erase(Steam.VISITOR)
	_desk_start = _people.size()
	for pos: Vector3 in class_spots():
		for s in [-1,1]:
			var point: Vector3 = pos + Vector3.RIGHT * 0.89 * s
			_scholar(point, point, _who("tables", _people.size() - _desk_start), -1.16 * s)
			if s > 0:
				_people[-1][0].motion.habits = Person.Motion.IN_TALK
		_class_feet.append(pos)
		_success.append(-1.0)
		_wave_ends.append(-4.0)
		_greet.append(0.0)
		_last_sample.append(-1.0)
		# All moving pieces of one lesson share one batch and cull together.
		var model := _batch("study_group", pos, true)
		var mm := model.multimesh
		mm.instance_count = Steam.CAPACITY if _sky.size() in Steam.HOSTS else FX_CAPACITY
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-1.4,0,-1.4), Vector3(2.8,3.7,2.8))
		if _sky.size() in Steam.HOSTS:
			mm.custom_aabb = AABB(Vector3(-1.9,-0.08,-1.4), Vector3(3.8,3.99,3.6))
		if Paper.hosts(_sky.size()):
			# The pupil can turn to greet a visitor while the bird is perched.
			mm.custom_aabb = AABB(Vector3(-1.85,0,-1.4), Vector3(3.7,3.7,2.8))
		_sky.append(model)
		_paint_lesson(_sky.size()-1, true)
	if DisplayServer.get_name() != "headless":
		var files := SoundBank.files_of("cast.perfect")
		if not files.is_empty():
			_chime = AudioStreamPlayer3D.new()
			_chime.stream = SoundBank.stream(files[0])
			_chime.bus = 'SFX'
			_chime.max_distance = 13.0
			_chime.unit_size = 2.8
			_chime.volume_db = -13.0
			add_child(_chime)


## Visual echoes of completed chapters. Books always deliver letters.
## The first lesson frees a paper escort, the second attracts butterflies.
## The Rector, by the exam board of the great hall (academy_session.gd, once the board is open).
func seat_rector(p: Vector3) -> void:
	if _rector == null:
		_rector = Person.make("rector")
		_rector.rotation.y = HubKit.yaw_to(1, 0)
		add_child(_rector)
		_rector.solid()
	_rector.position = p


func set_story_stage(stage: int) -> void:
	_story_stage = clampi(stage,0,3)
	if is_instance_valid(_planetarium):
		_planetarium.visible = _story_stage >= 3
		_last_orbit = -1.0
		for index: int in _sky_club:
			var active: bool = _story_stage >= 3 or _people[index][1] == STARGAZER
			_people[index][0].visible = active
			_people[index][0].here(active)
			_sky_club[index][0].visible = active
	for bed in _beds:
		bed.set_stage(_story_stage)
	for row: Array in _couriers:
		row[3] = -1.0


func _post_and_gardens() -> void:
	# Along the south orchard, the green strips beside the hall, and past
	# the towers. Keep the arch, ward, stairs and all class approaches open.
	for p in [Vector2(8.6,2.5),Vector2(-7.3,16.85),Vector2(-17.0,4.15),
			Vector2(9.5,-8.2),Vector2(-10,-7.5),Vector2(-4.0,-17),Vector2(3.6,-18.5),
			Vector2(11.3,-26.0),Vector2(-23,26.6),Vector2(22.4,24.5),
			Vector2(19.7,47.5),Vector2(-19.7,48.0),Vector2(-13.4,64.5),Vector2(14.1,65.4)]:
		var bed := Orchids.new()
		add_child(bed)
		var pos := HubKit.at(p.x,p.y)
		bed.plant(pos,_beds.size(),true)
		bed.set_stage(_story_stage)
		_beds.append(bed)
		var yaw := atan2(-p.x, p.y-17.0)
		bed.rotation.y = yaw
		for k in 3:
			_garden(pos+bed.basis.x*(k-1)*0.94,0.69,k+_beds.size())
	_batch("apprentice_gardens")
	# Routes stay within walkable courtyards. The first courier alone
	# threads the open library door at north 8.5, beneath its lintel.
	for path in [
			[-18.15,8.5, 3.6,8.5, 2.31], [-5.0,5.3, 5.7,14.93, 2.34],
			[-8.2,29.1, -8.2,52.4, 3.34],[5.1,36.0, 5.1,50, 3.38],
			[-19.1,28.1, -19.1,54.5, 2.55],[19.2,29.8, 19.2,56.6, 2.55],
			[-10.0,65.8, 10.8,63.5, 2.35],[-12.0,-5.8, 12.3,-7.5, 2.54],
			[-7.2,-9.1, -5.35,-28.5, 2.42],[9.0,-8.9, 10.2,-25.0, 2.42]]:
		var from := HubKit.at(path[0],path[1],path[4])
		var to := HubKit.at(path[2],path[3],path[4])
		var book := _batch("winged_courier", from, true)
		var mm := book.multimesh
		mm.instance_count = 84
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-1.4,-1.75,-2.3),Vector3(2.8,3.1,3.6))
		_couriers.append([book,from,to,-1.0])


func _deliver(cam: Camera3D) -> void:
	var eye := to_local(cam.global_position)
	for i in _couriers.size():
		var row: Array = _couriers[i]
		var book: MultiMeshInstance3D = row[0]
		var from: Vector3 = row[1]
		var to: Vector3 = row[2]
		var travel := from.distance_to(to)/3.16
		var lap := travel+2.64
		var cycle := fposmod(_time+4.7*i+travel*0.56,lap*2.0)
		var returning := cycle >= lap
		var t := fposmod(cycle,lap)
		var u := smoothstep(0.0,travel,t)
		var dir := from.direction_to(to)
		var flying := sin(u*PI)
		var beat := _time*8.2+i*1.07
		var p := from.lerp(to,1.0-u if returning else u) + A*(0.60*flying+0.066*cos(beat))
		var dist := eye.distance_squared_to(p)
		book.visible = dist > 2.89 and dist < 1210 and not cam.is_position_behind(to_global(p))
		if not book.visible:
			continue
		var yaw := atan2(dir.x,dir.z)+PI*(float(returning)+smoothstep(travel+1.58,lap,t))
		book.position = p
		book.rotation = Vector3(0.22*sin(beat*0.5)*flying,yaw,0.11*cos(_time*3.8+i))
		if _time - float(row[3]) < (0.029 if dist < 144 else 0.079):
			continue
		row[3] = _time
		_painting = book.multimesh
		_painted = 0
		_courier(i,beat,flying,t-travel)
		_painting.visible_instance_count = _painted
		_painting = null


func _courier(i: int, beat: float, flying: float, rest: float) -> void:
	var leather := Color(ROBES[i%ROBES.size()])
	var ink := Color("5c3645")
	var flap := 0.27+(0.24+0.52*flying)*sin(beat)
	_box(Vector3.ZERO,Vector3(0.11,0.115,0.46),leather,0.42)
	for side: float in [-1.0,1.0]:
		var turn := Basis(Vector3.BACK,side*flap)
		var page := turn.x*side*0.20
		_box(page,Vector3(0.40,0.06,0.46),leather,0.48,turn)
		_box(page+turn.y*0.054,Vector3(0.36,0.065,0.43),PALE,0.80,turn)
		for j in 4:
			_box(page+turn.y*0.093+turn.z*(0.077*j-0.11),Vector3(0.18+0.025*(j%3),0.012,0.017),ink,0.21,turn)
		var joint := page*2
		for k in 5:
			var arch := turn*Basis(Vector3.BACK,side*(0.32*sin(beat-0.76)-0.12*k))
			var length := 0.39-0.047*k
			var centre := joint+turn.z*(0.15-0.084*k)+arch.x*(0.5*length*side)
			_box(centre,Vector3(length,0.046,0.078),PALE,0.84,arch)
			_box(centre+arch.x*side*length*0.46,Vector3(0.037,0.049,0.079),GOLD,1.45,arch)
	# A sealed letter descends on a strand of light, opens, then dissolves
	# into written lines. A fresh letter joins the returning messenger.
	var drop := smoothstep(0.0,0.84,rest)
	var fresh := smoothstep(1.84,2.51,rest)
	var reveal := smoothstep(0.81,1.45,rest)
	var at := Vector3(0,-0.22-0.81*drop*(1.0-fresh),0.27*drop)
	var size := 1.0-reveal+fresh
	if size > 0.01:
		_bar(Vector3.ZERO,at,0.015*size,GOLD,1.42)
		_box(at,Vector3(0.38,0.23,0.046)*size,PALE,0.64)
		for side: float in [-1.0,1.0]:
			_box(at+Vector3(0.09*side,0.052,0.026)*size,Vector3(0.19,0.019,0.018)*size,BRASS,0.58,Basis(Vector3.BACK,side*0.53))
		_box(at+Vector3.BACK*0.048*size,Vector3.ONE*0.082*size,Color("e44446"),0.84,Basis(Vector3.BACK,PI/4))
	if reveal > 0 and reveal < 1:
		for k in 9:
			var ray := Vector3.RIGHT.rotated(A,2.4*k)*reveal*0.52
			_box(at+ray+A*(reveal*(0.4+0.14*k)),Vector3(0.072,0.04,0.039)*sin(PI*reveal),GOLD,2.35)
	if _story_stage > 0:
		var escort := Vector3(0.46*sin(0.35*beat),0.35+0.13*sin(beat),-0.87)
		var paper := Color("fff4c4")
		_box(escort,Vector3(0.11,0.12,0.33),paper,0.92,Basis(Vector3.RIGHT,0.22))
		_bar(escort,escort+Vector3(0,0.24,0.20),0.059,paper,1.1)
		_bar(escort+Vector3(0,0.24,0.20),escort+Vector3(0,0.19,0.31),0.046,GOLD,1.5)
		for s: float in [-1.0,1.0]:
			var wing := Basis(Vector3.BACK,s*(0.42+0.79*sin(beat*1.5)))
			for k in 3:
				_box(escort+wing.x*s*(0.064+0.086*k),Vector3(0.09,0.035,0.23-k*0.066),paper,0.98,wing)
		for k in 7:
			var u := fposmod(beat*0.17+k/7.0,1.0)
			_box(escort+Vector3(0.07*sin(11*u),-0.19*u,-1.02*u),Vector3.ONE*0.047*(1-u),GOLD,2.45)


## The tutor is available immediately. Other students join after graduation.
## These scholars are appended after every original pair, preserving all
## lesson IDs, outfits and hot spots. Their telescopes are visual only.
func _star_watch() -> void:
	_planetarium = _batch('ArrivalOrrery',HubKit.at(0,11,4.75),true)
	_planetarium.multimesh.instance_count = 184
	_planetarium.multimesh.visible_instance_count = 0
	_planetarium.multimesh.custom_aabb = AABB(Vector3(-3.6,-2.1,-2.2),Vector3(7.2,4.2,4.4))
	for p: Vector3 in [STARGAZER,HubKit.at(-11.5,-8.2),HubKit.at(7.2,-19.8),
			HubKit.at(22.5,32),HubKit.at(-22.5,32),HubKit.at(-3.7,65.5)]:
		var idx := _people.size()
		var yaw := STARGAZER_YAW if p==STARGAZER else atan2(-p.x, p.z)
		_scholar(p,p,_who("stargazers",_sky_club.size()),yaw)
		_books[idx].visible = false
		var chart := _batch('Telescope',p,true)
		chart.multimesh.instance_count = 106
		chart.multimesh.visible_instance_count = 0
		chart.multimesh.custom_aabb = AABB(Vector3(-3,0,-3),Vector3(6,5,6))
		_sky_club[idx] = [chart,-1.0]
	set_story_stage(_story_stage)


func _observe(i: int, student: Person, yaw: float) -> void:
	var row: Array = _sky_club[i]
	if _time-float(row[1]) < 1.0/30:
		return
	row[1] = _time
	var art: MultiMeshInstance3D = row[0]
	var t := _time+(i-1)*3.65
	var tilt := 0.42+0.077*cos(t*0.63)
	var turn := yaw+0.17*sin(t*0.74)
	student.rotation.y = turn
	_painting = art.multimesh
	_painted = 0
	var tube := Basis(A,turn)*Basis(Vector3.RIGHT,-tilt)
	var eye := student.basis*(student.eye+Vector3(0.03,0.0,0.05))
	var post := eye+tube.z*0.61
	var foot := Vector3(post.x,0.03,post.z)
	var ink := Color("21284b")
	for k in 3:
		var heel := foot+Vector3.RIGHT.rotated(A,k*TAU/3)*0.38
		_bar(heel,post,0.052,BRASS,0.47)
		_box(heel,Vector3(0.12,0.07,0.12),ink,0.51)
		var w := 0.108+0.055*k
		var q := eye+tube.z*(0.19+0.37*k)
		_box(q,Vector3(w,w,0.38),ink,0.51,tube)
		_box(q+tube.z*0.15,Vector3(w+0.035,w+0.035,0.07),BRASS,0.84,tube)
		_box(q+tube.z*0.084,Vector3(w+0.01,w+0.01,0.016),GOLD,1.67,tube)
	var lens := eye+tube.z*1.13
	_box(lens,Vector3(0.19,0.19,0.048),BLUE,1.87,tube)
	if _story_stage < 3:
		_painting.visible_instance_count = _painted
		_painting = null
		return
	# A spark leaves the lens, then traces an original winged constellation.
	var age := fposmod(t,9.0)
	var center := lens+tube.z*0.31+A*1.13
	var pattern := [Vector2(-1.06,0.45),Vector2(-0.47,0.27),Vector2(-0.37,0.01),Vector2(0,-0.19),
		Vector2(0.37,0.01),Vector2(0.47,0.27),Vector2(1.06,0.45),Vector2(0.77,-0.04),
		Vector2(0.13,-0.32),Vector2(0.0,-0.61),Vector2(-0.13,-0.32),Vector2(-0.77,-0.04),Vector2(-1.06,0.45)]
	var last := lens
	for j in pattern.size():
		var u := clampf((age-0.19*j)*5.0,0,1)
		if u <= 0:
			break
		var xy: Vector2 = pattern[j]
		var point := center + tube.x*xy.x + A*(xy.y+absf(xy.x)*0.18*sin(3*t))
		var glow := 1.0-smoothstep(6.2,8.7,age)
		if j > 0 and glow > 0.0:
			_bar(last,last.lerp(point,u),0.018,BLUE,1.52*glow)
		if glow > 0.01:
			_box(last.lerp(point,u),Vector3.ONE*(0.089*glow),GOLD,2.33,tube*Basis(Vector3.BACK,t))
		last = point
	_painting.visible_instance_count = _painted
	_painting = null


func _orbit(cam: Camera3D) -> void:
	var p := _planetarium.global_position
	if cam.is_position_behind(p) or cam.global_position.distance_squared_to(p)>1369.0 or _time-_last_orbit < 1.0/30:
		return
	_last_orbit = _time
	_painting = _planetarium.multimesh
	_painted = 0
	var t := _time
	# The three meridians of the observatory are recreated in miniature.
	for j in 3:
		var r := 1.05+0.31*j
		var axes := Basis(A,t*0.22+j*0.78)*Basis(Vector3.RIGHT,0.32+j*0.59)
		var hue := GOLD if j==1 else BLUE
		for k in 32:
			var a := TAU*(k/32.0+t*0.07)
			var p1 := axes*Vector3(cos(a),0,sin(a))*r
			var p2 := axes*Vector3(cos(a+TAU/32),0,sin(a+TAU/32))*r
			_bar(p1,p2,0.025 if j!=1 else 0.045,hue,1.77)
			if k%8 == 0:
				_box(p1,Vector3.ONE*0.10,PALE,2.48,axes)
		var m := t*(1.04-0.2*j)+j*2.09
		var moon := axes*Vector3(cos(m),0,sin(m))*r
		for k in 3:
			_box(moon,Vector3(0.20,0.26,0.22),hue,1.96,axes*Basis(Vector3.BACK,PI*k/3.))
	for j in range(-4,5):
		var width := 0.84*sqrt(1.-j*j/21.)
		for k in 3:
			_box(A*j*0.092,Vector3(width,0.095,width*0.68),GOLD.lerp(PALE,(j+4)/8.),2.25,
				Basis(A,t*0.34+k*PI/3.))
	for j in 10:
		var radial := Vector3.RIGHT.rotated(Vector3.BACK,TAU*j/10+t*0.41)
		_bar(radial*0.51,radial*(0.68+0.085*sin(3*t+j)),0.052,GOLD,2.39)
	_painting.visible_instance_count = _painted
	_painting = null


func _class_clock(cam: Camera3D, dt: float) -> Vector3:
	var player := Vector3.INF
	var hub: Variant = get_parent()
	if hub != null and hub.has_method("player_pos") and is_instance_valid(hub.wizard):
		player = to_local(hub.player_pos())
	_steam.update(self, player, cam)
	var observer := to_local(cam.global_position)
	var nearest := -1
	var close := 100.0
	for i in _class_feet.size():
		var at := _class_feet[i] + A
		var gap := player.distance_squared_to(at)
		if gap < close:
			nearest = i
			close = gap
		var facing := 1.0 - smoothstep(2.25, 4.15, sqrt(gap))
		if facing > 0.84 and _greet[i] < 0.6 and _wave_ends[i] < _time-3.0:
			_wave_ends[i] = _time + 1.42
		_greet[i] = lerpf(_greet[i], facing, 1.0-exp(-7.5*dt))
		var d2 := observer.distance_squared_to(at)
		var show_it := d2 < 1250.0 and d2 > 0.95 and not cam.is_position_behind(to_global(at))
		_sky[i].visible = show_it
		var period := 1.0/30.0 if d2 < 64.0 else (1.0/15.0 if d2 < 240.0 else 0.18)
		if show_it and _time - _last_sample[i] + 0.0001 >= period:
			_paint_lesson(i, d2 < 185.0)
			_last_sample[i] = _time
	# Only one quiet bell at the nearest table when the whole class pauses.
	if _chime != null and nearest >= 0 and fposmod(_time-BREAK_S,CYCLE_S) < dt:
		_chime.position = _class_feet[nearest]+A*1.9
		_chime.play()
	return player


# The timetable already read the per-chapter bookmarks on arrival.
# An individual lesson and its success gesture keep priority over the show.
func _bell_pair(i: int) -> bool:
	return i==Chimes.STATION and (_steam.stamps & Chimes.LECTURE)!=0 and i!=_assignment and _success[i]<=_time


## Whoever a walker might run into: the player and the others on their feet near him (plan points).
func _round_him(i: int, player: Vector3) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var at: Vector2 = _walkers[i].at
	if player.is_finite() and at.distance_squared_to(Vector2(player.x, -player.z)) < 4.0:
		out.append(Vector2(player.x, -player.z))
	for j: int in _walkers:
		if j != i and at.distance_squared_to(_walkers[j].at) < 4.0:
			out.append(_walkers[j].at)
	var visitor: Vector3 = _people[Steam.VISITOR][0].position
	if at.distance_squared_to(Vector2(visitor.x, -visitor.z)) < 4.0:
		out.append(Vector2(visitor.x, -visitor.z))
	return out


func _gesture(row: Array, i: int, yaw: float, player: Vector3) -> float:
	var person: Person = row[0]
	var group := (i-_desk_start)/2
	var cycle := fposmod(_time, CYCLE_S)
	var raise_hand := 0.0
	var sway := 0.0
	if _wave_ends[group] > _time:
		var left := _wave_ends[group]-_time
		var window := PRAISE_S if _success[group] > _time else 1.42
		raise_hand = smoothstep(0.0,0.25,minf(left,window-left))
		sway = 0.44*sin(11.0*left)
	elif cycle < BREAK_S:
		var taking_turn := (i-_desk_start)%2 == (0 if cycle < PRACTICE_S else 1)
		raise_hand = (0.20+0.12*sin(_time*2.7+group)) if taking_turn else 0.0
	if group==Chimes.STATION and _bell_pair(group):
		if _paper_still:
			raise_hand = 0.64 if i%2==1 else 0.19
			sway = 0.0
		elif cycle<BREAK_S and _wave_ends[group]<=_time:
			raise_hand = Chimes.hand(cycle,i%2==1)
	if group in Steam.HOSTS and group != _assignment and _success[group] <= _time:
		if _paper_still:
			raise_hand = 0.19
			sway = 0.0
		else:
			raise_hand = maxf(raise_hand,_steam.directing(group,i%2==1,_time))
	if Paper.hosts(group):
		if _paper_still:
			raise_hand = 0.57 if group == _assignment and _solved else 0.14
			sway = 0.0
		elif cycle < BREAK_S and group != _assignment:
			var novice := cycle >= PRACTICE_S and not _air_mastered
			var response := Paper.reaction(_paper_beat(cycle), novice, i % 2 == 1)
			raise_hand = maxf(raise_hand, response)
	person.reach(Basis(Vector3.BACK,-raise_hand*(0.55+sway))*Basis(Vector3.RIGHT,-1.70*raise_hand) if raise_hand > 0.03 else Basis.IDENTITY)
	if player.is_finite() and _greet[group] > 0.005:
		var vec := player - person.position
		yaw = lerp_angle(yaw, atan2(vec.x, vec.z), _greet[group])
	return yaw


func _process(dt: float) -> void:
	_time+=dt
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for i in _rings.size():
		_rings[i].rotation = Vector3(i*0.82, _time*(0.25+i*0.18), 0.5*sin(_time+i))
	_deliver(cam)
	if _story_stage >= 3:
		_orbit(cam)
	var player := _class_clock(cam,dt)
	if _rector != null and player.is_finite():
		var near := player.distance_squared_to(_rector.position+A)<LOOK_M*LOOK_M
		_rector.look(_rector.transform.affine_inverse()*(player+A*0.45) if near else _rector.eye+Vector3(0,0,2),0.08)
	for i in _people.size():
		var row: Array = _people[i]
		var person: Person = row[0]
		var book: Node3D = _books[i]
		var p: Vector3 = row[1]
		var yaw: float = row[3]
		var beat := 0.0 if _paper_still else _time*1.72+i*4.25
		var walker: RefCounted = _walkers.get(i)
		if i == Steam.VISITOR:
			p = _steam.position_at(_time)
			yaw = _steam.heading(_time)
		elif walker != null:
			walker.tick(dt, _round_him(i, player))
			p = HubKit.at(walker.at.x, walker.at.y)
			p.y = _floor_height(walker.at.x, walker.at.y)
			yaw = walker.yaw
		var d := cam.global_position.distance_squared_to(p+A)
		person.visible = d < 1250  # A nearby person is solid, never invisible.
		var watching := _sky_club.has(i)
		if watching:
			var came: bool = _story_stage >= 3 or p == STARGAZER
			person.here(came)
			person.visible = person.visible and came
			_sky_club[i][0].visible = person.visible
		book.visible=person.visible and not watching
		person.position=p
		if not person.visible:
			continue
		if watching:
			_observe(i,person,yaw)
			continue
		var duck := 0.0
		if i >= _desk_start:
			yaw = _gesture(row, i, yaw, player)
			var group := (i - _desk_start) / 2
			if group==Chimes.STATION and _bell_pair(group):
				var bell_beat := fposmod(_time,CYCLE_S)
				if not _paper_still and bell_beat<BREAK_S:
					duck = Chimes.recoil(bell_beat)*(1.0-_greet[group])
			if Paper.hosts(group):
				var lesson := fposmod(_time, CYCLE_S)
				if not _paper_still and group != _assignment and i % 2 == 0 and not _air_mastered and lesson >= PRACTICE_S and lesson < BREAK_S:
					duck = 0.16 * Paper.reaction(_paper_beat(lesson), true, false)
		# They turn round on their feet, whatever asked them to.
		if walker == null and dt > 0.0:
			yaw = rotate_toward(person.rotation.y, yaw, 3.4 * dt)
		person.rotation = Vector3(duck, yaw, 0.0)
		# The book hangs in the air before them; on the way it is shut and goes along in the hand at their side.
		var shut: float = person.motion.carry
		var open_at := person.motion.bent(person.hold + Vector3(0.012*sin(beat), 0.055+0.022*sin(beat), 0.17), 0.6)
		book.position = person.transform * open_at.lerp(person.motion.hand(1) + Vector3(0.0, 0.03, 0.02), shut)
		# They read, and look up at whoever comes by.
		if d<LOOK_M*LOOK_M and player.is_finite() and player.distance_squared_to(p+A)<LOOK_M*LOOK_M:
			person.look(person.transform.affine_inverse()*(player+A*0.45),0.12)
		elif d<16.0*LOOK_M:
			person.look(person.hold+Vector3(0,0,0.24),0.08)
		book.rotation = Vector3(lerpf(0.42 + 0.05*sin(beat), 0.15, shut), yaw, lerpf(0.04*cos(beat), 1.45, shut))
		book.scale = Vector3(lerpf(1.0, 0.5, shut), lerpf(1.0, 0.8, shut), 1.0)


func _paint_lesson(i: int, detail: bool) -> void:
	_painting = _sky[i].multimesh
	_painted = 0
	var school := school_at(i)
	var ink: Color = LESSON_COLORS[i % 4]
	var lesson := fposmod(_time, CYCLE_S)
	var t := _time + i * 0.691
	var praise := _success[i] > _time
	var doing := lesson >= PRACTICE_S
	var rest := lesson >= BREAK_S and not praise
	var lift := 1.0 if not doing else 0.87+0.20*cos(t*3.1)
	if praise:
		lift = 1.35
	elif rest:
		lift = 0.32
	# The lead moves between the books. During practice the exercise
	# bobs more, with a distinct pause before the next demonstration.
	var centre := A*(1.46+0.074*sin(2.5*t))
	var still := Paper.hosts(i) and _paper_still
	if still:
		centre = A * 1.46
	if i == _assignment:
		_exercise(centre, i, 0.0 if still else t)
		if praise and not still:
			_salute(centre, ink, PRAISE_S + _time - _success[i])
		_painting.visible_instance_count = _painted
		_painting = null
		return
	if i==Chimes.STATION and _bell_pair(i) and (_paper_still or not rest):
		Chimes.paint(self,lesson,detail,_paper_still)
		_painting.visible_instance_count = _painted
		_painting = null
		return
	if i in Steam.HOSTS and _steam.paint(self,i,detail,_paper_still):
		_painting.visible_instance_count = _painted
		_painting = null
		return
	if Paper.hosts(i):
		if lesson >= BREAK_S:
			_bell(centre, 0.0 if still else lesson - BREAK_S, ink)
		else:
			var novice := doing and not _air_mastered
			Paper.paint(self, i, _paper_beat(lesson), novice, _air_mastered and doing, detail, still)
		_painting.visible_instance_count = _painted
		_painting = null
		return
	if not rest:
		var side := 1.0 if doing else -1.0
		var start := Vector3(side*0.48,1.05,0.18)
		if _greet[i] > 0.01:
			var book: Node3D = _books[_desk_start+i*2+int(doing)]
			if book.visible:
				start = book.position - _class_feet[i] + A*0.11
		for k in (7 if detail else 3):
			var u := fposmod(t*0.88 + float(k)*0.141, 1.0)
			var q := start.lerp(centre,u) + Vector3(0,0.24,0.095*sin(u*TAU))*sin(u*PI)
			_box(q, Vector3.ONE*(0.035+0.028*sin(u*PI)), GOLD if k%3 == 0 else ink, 2.3, Basis(A,t+u))
	if rest:
		_bell(centre, lesson - BREAK_S, ink)
	else:
		match school:
			"fire": _fire(centre,t,lift,detail)
			"earth": _earth(centre,t,lift,detail)
			"water": _water(centre,t,lift,detail)
			"air": _air(centre,t,lift,detail)
	if praise:
		_salute(centre,ink,PRAISE_S+_time-_success[i])
	_painting.visible_instance_count = _painted
	_painting = null


# A crucible, bright forks curling inwards and a bed of flying embers.
func _fire(p: Vector3, t: float, lift: float, detail: bool) -> void:
	var coal := Color("4e2736")
	var heat := Color("ff531c")
	var axes := Basis(A, t*0.47)
	_box(p-A*0.10, Vector3(0.37,0.12,0.37), coal, 0.42, axes)
	_box(p-A*0.024, Vector3(0.50,0.055,0.50), BRASS, 1.17, axes)
	_box(p+A*0.015, Vector3(0.41,0.072,0.41), GOLD, 2.6, axes)
	for j in (7 if detail else 4):
		var a := j*2.40 + t*0.82
		var dir := Vector3(cos(a),0,sin(a))
		var r := 0.0 if j == 0 else 0.16
		var q := p + dir*r
		var h := lift*(0.61 if j == 0 else 0.33) + 0.11*sin(7*t+j*3.9)
		var knee := q+A*h*0.59+dir*(0.046+0.055*cos(6*t+j))
		var tip := q+A*h-dir*(0.09+0.07*sin(4*t+j))
		_bar(q, knee, 0.125, GOLD if j == 0 else heat, 2.0)
		_bar(knee, tip, 0.079, Color("ff9627"), 2.33)
		if detail:
			_bar(tip,tip+dir*0.08+A*0.11,0.039,GOLD,2.37)
	for j in (10 if detail else 4):
		var u := fposmod(1.11*t + 0.382*j,1.0)
		var dir := Vector3.RIGHT.rotated(A,2.4*j+u)
		_box(p + A*(0.26+u*0.67) + dir*(0.21+u*0.18), Vector3.ONE*(0.012+0.056*(1.0-u)), GOLD,2.26,Basis(A,j+t))


# Seamed slabs rise in sequence and tear pebbles out of orbit.
func _earth(p: Vector3, t: float, lift: float, detail: bool) -> void:
	var slate := Color("916649")
	var seam := Color("ffbe56")
	var turn := Basis(A,0.59*t)
	_box(p,Vector3(0.38,0.19,0.38),slate,0.37,turn)
	_box(p+A*0.105,Vector3(0.35,0.044,0.35),seam,1.66,turn)
	for j in 5:
		var a := TAU*j/5.0 + t*0.77
		var axis := Basis(A,a) * Basis(Vector3.BACK,-0.23)
		var h := (0.35+0.19*sin(t*2.5+j*1.25))*lift
		var q := p+Vector3.RIGHT.rotated(A,a)*0.276-A*(0.13+0.065*cos(t+j))
		var top := q+axis.y*h
		_bar(q,top,0.166,slate.lightened(j%3*0.09),0.42)
		_box(top,Vector3(0.171,0.038,0.171),seam,1.48,axis)
		_box(top+axis.y*0.088,Vector3(0.146,0.13,0.146),Color("d8a67c"),0.45,axis)
		if detail:
			_box(q+axis.y*h*0.36,Vector3(0.17,0.046,0.17),Color("492e3d"),0.32,axis)
	for j in (10 if detail else 4):
		var spin := j*2.4-t*1.64
		var orbit := Vector3(0.505*cos(spin),0.25+0.29*sin(1.7*t+j),0.50*sin(spin))
		_box(p+orbit,Vector3.ONE*(0.055+0.016*(j%3)), GOLD if j%4 == 2 else slate.lightened(0.19),1.08,Basis(A,spin)*Basis(Vector3.RIGHT,t+j))


# Four thin jets follow parabolic paths, catching light at their crests.
func _water(p: Vector3, t: float, lift: float, detail: bool) -> void:
	var blue := Color("2084f7")
	var frame := Basis(A,t*0.67)
	_box(p-A*0.08,Vector3(0.45,0.099,0.45),Color("285da9"),0.53,frame)
	_box(p-A*0.017,Vector3(0.46,0.049,0.46),BLUE,1.72,frame)
	var n := 8 if detail else 5
	for j in 4:
		var dir := Vector3.RIGHT.rotated(A,PI*j*0.5+t*0.88)
		var h := lift*(0.50+0.16*sin(t*3.0+j*1.57))
		var last := p
		for k in n:
			var u := float(k+1)/n
			var q := p+dir*(0.43*u) + A*(4.0*u*(1.0-u)*h)
			var light := 0.5+0.5*sin(u*TAU-t*5.72)
			_bar(last,q,0.045+0.040*(1.0-u),blue.lerp(BLUE,light),1.28)
			last=q
		for k in (3 if detail else 1):
			var v := fposmod(t*1.9+k*0.333+j*0.14,1.0)
			var drop := last-dir*(0.25*v)+A*(0.54*v*(1.0-v))
			_box(drop,Vector3.ONE*(0.067-0.036*v),BLUE,1.98,frame)
	_box(p+A*lift*0.48, Vector3(0.118,0.159,0.118),PALE,2.11,Basis(Vector3.BACK, PI/4.0))


# Twin torn ribbons and notes caught in a conical updraft.
func _air(p: Vector3, t: float, lift: float, detail: bool) -> void:
	var mint := Color("94ffce")
	var sky := Color("99caf3")
	var n := 16 if detail else 8
	for j in 2:
		var last := p
		for k in n+1:
			var u := float(k)/n
			var r := 0.074 + 0.39*u
			var a := t*3.95 + 8.2*u + PI*j
			var q := p + Vector3(r*cos(a)+0.08*sin(5*u+t),-0.14+0.72*lift*u,r*sin(a))
			if k > 0 and k%8 != 5:
				_bar(last,q,0.025+0.034*u,mint if j == 0 else sky,1.53)
			last=q
	for j in (6 if detail else 3):
		var phase := fposmod(t*0.65+j/6.0,1.0)
		var a := phase*TAU*1.55+j*2.40
		var twig := Basis(A,a)*Basis(Vector3.BACK,0.81*cos(t*4+j))
		var q := p+Vector3.RIGHT.rotated(A,a)*(0.13+phase*0.39)+A*(phase*lift*0.86)
		_box(q,Vector3(0.12,0.023,0.17),PALE if j%2 else GOLD,1.17,twig)


func _bell(p: Vector3, t: float, ink: Color) -> void:
	var rock := Basis(Vector3.BACK,0.75*sin(10.8*t)*exp(-1.2*t))
	var top := p + A*0.50
	_box(top+A*0.078, Vector3.ONE*0.11,ink,1.62,rock)
	for j in 5:
		var w := 0.19+0.018*j*j
		_box(top-rock.y*(j*0.084),Vector3(w,0.092,w),GOLD if j == 4 else BRASS,0.73,rock)
	_box(top-rock.y*0.45+rock.x*0.074*cos(t*11), Vector3.ONE*0.12,ink,2.0,rock)
	for s: float in [-1.0,1.0]:
		for j in 4:
			var u := fposmod(t*0.96+j*0.25,1.0)
			var q := p+A*(0.38+0.19*sin(u*PI))+Vector3.RIGHT*s*(0.19+u*0.4)
			_box(q,Vector3.ONE*(0.061-0.035*u),ink,1.78,rock)


func _salute(p: Vector3, ink: Color, age: float) -> void:
	for j in 25:
		var u := clampf((age-0.018*j)*0.71,0.0,1.0)
		if u <= 0 or u >= 1:
			continue
		var dir := Vector3.RIGHT.rotated(A,j*2.4)
		var h := u*(1.0-u)*(4.85+1.10*sin(j*3.73))
		var q := p+A*(0.34+h)+dir*(u*(1.25+0.19*cos(j)))
		_box(q,Vector3(0.069,0.151,0.047)*(1.0-u), GOLD if j%3==0 else ink, 2.22,Basis(A,j)*Basis(Vector3.RIGHT,age*5+j))


## The pupil's live demonstration replaces the practice sparks during
## conversation. Read only the gesture result. These miniatures share the
## group's batch and cannot count as hits or targets in the training yard.
func _exercise(p: Vector3, i: int, t: float) -> void:
	var age := maxf(0.0, PRAISE_S + _time - _success[i]) if _solved else 0.0
	if _solved and _paper_still and Paper.hosts(i):
		age = PRAISE_S
	var lift := smoothstep(0.05, 0.85, age)
	var face := get_viewport().get_camera_3d()
	var front := to_local(face.global_position) - _class_feet[i]
	front.y = 0.0
	if front.length_squared() < 0.01:
		front = Vector3.BACK
	front = front.normalized()
	var basis_page := Basis(A,atan2(front.x,front.z))
	var right := basis_page.x
	var blue := Color("2b1955")
	var soot := Color("54369c")
	var lesson := school_at(i)
	var center := p + A*0.31
	if _solved and age < 0.63:
		var u := minf(1.0, age/0.42)
		var fired := lesson in ["water","earth"]
		for j in 9:
			var use_color: Color = LESSON_COLORS[i%4]
			var q := center + (front*(1.0-u)*1.15 + A*sin(PI*u)*0.17 if fired else Vector3.RIGHT.rotated(A,TAU*j/9.0)*u*0.56)
			_box(q-A*0.14,Vector3.ONE*(0.052 + 0.035*sin(PI*u)),use_color,2.35,Basis(A,j+t))
	match lesson:
		"fire":
			var book := basis_page * Basis(Vector3.RIGHT, 0.87)
			for side: float in [-1.0,1.0]:
				var page := book * Basis(Vector3.BACK,side*0.22)
				var at := center + page.x * (0.23*side)
				_box(at,Vector3(0.46,0.058,0.62),PALE,0.62,page)
				for j in 5:
					_box(at+page.y*0.035+page.z*(j-2)*0.091,Vector3(0.3,0.012,0.016),BRASS,0.25,page)
				for j in 3:
					var spot := at+page.y*(0.10+0.04*cos(4*t+j)+lift*0.28)+page.z*(j-1)*0.16+page.x*sin(j*4.0)*0.06
					if lift < 1.0:
						_box(spot,Vector3.ONE*(0.137-0.13*lift),blue.lerp(GOLD,lift),0.25+lift,Basis(A,t+j))
					if age > 0 and age < 1.2:
						_box(spot + A*lift*0.18,Vector3.ONE*0.058,Color("ff6b2c"),2.8)
		"earth":
			for side: float in [-1.0,1.0]:
				var at := center+right*side*(0.113+0.227*lift)+A*sin(t*3.0+lift*side*1.45)*0.073
				var rot := basis_page * Basis(Vector3.BACK,-side*lift*0.38)
				_box(at,Vector3(0.239,0.43-0.19*lift,0.397-0.12*lift),blue,0.62,rot)
				_box(at+rot.y*0.14,Vector3(0.176,0.178,0.23),soot,0.38,rot)
				_box(at+front*(0.206-0.06*lift),Vector3(0.054,0.096,0.041),GOLD,1.75,rot)
		"water":
			var cloth := basis_page * Basis(Vector3.BACK,0.64)
			_box(p,Vector3(0.58,0.31,0.34),Color("27609a"),0.44,cloth)
			_box(p+cloth.x*0.26,Vector3(0.12,0.35,0.37),GOLD,0.55,cloth)
			if lift < 1.0:
				_fire(p+A*0.26,t,1.0-lift,false)
			else:
				for j in 11:
					var drip := fposmod(t*1.6+j*0.24,1.0)
					_box(p+right*0.32*sin(5.35*j)-A*drip*0.56,Vector3(0.035,0.092,0.035),BLUE,1.6)
		"air":
			var turn := basis_page * Basis(A,t*0.9)
			var base := center - A*0.15
			_box(base,Vector3(0.355,0.046,0.355),PALE,0.63,turn)
			for j in 4:
				var fold := turn * Basis(A,PI*0.5*j)
				var flap := fold * Basis(Vector3.RIGHT, lift*1.62)
				var at := base+fold.z*0.177+flap.y*0.175
				_box(at,Vector3(0.355,0.35,0.044),PALE,0.64,flap)
				_box(at+flap.z*0.025,Vector3(0.119,0.119,0.022),BRASS,0.54,flap*Basis(Vector3.BACK,PI/4))
			_box(base+A*(0.37+0.35*lift),Vector3(0.354,0.043,0.355),GOLD,0.95,turn*Basis(Vector3.RIGHT,lift*0.69))

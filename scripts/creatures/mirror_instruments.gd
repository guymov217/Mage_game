extends Node3D
## A pair of chased silver looking glasses, a mechanical heart and a
## three-note carillon. Static bronze goes in one batch. Each fixed set of
## moving parts only changes its transform. A single batch carries sparks.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const EBONY := Color("171d32")
const LAPIS := Color("254561")
const JADE := Color("2a817e")
const BRONZE := Color("98542c")
const GOLD := Color("e9ab4d")
const HONEY := Color("ffe386")
const IVORY := Color("fff4db")
const ICE := Color("a6efff")
const MINT := Color("5defd9")
const GARNET := Color("871e42")
const RUBY := Color("f72652")
const BLUSH := Color("ffac91")
const NOTES := [1.0,1.25,1.5]

var _pulse := false
var _points: Array[Vector3]
var _pivot := Vector3.ZERO
var _hearts: Array[VoxelShape] = []
var _gates: Array[VoxelShape] = []
var _bells: Array[VoxelShape] = []
var _wheels: Array[VoxelShape] = []
var _bob: VoxelShape
var _light := OmniLight3D.new()
var _fx := VoxelShape.new()
var _frame := -1
var _last_chime := -1
var _speakers: Array[AudioStreamPlayer3D] = []


func build(pulse: bool, targets: Array[Vector3], pivot: Vector3) -> void:
	_pulse = pulse
	_points = targets
	_pivot = pivot
	var metal := []
	if pulse:
		_reliquary(metal)
		for i in 3:
			_heart(i)
	else:
		_tower(metal)
		_bell_tone()
	_part(metal)
	add_child(_fx)
	_light.omni_range = 3.65
	_light.shadow_enabled = false
	add_child(_light)
	_light.position = _points[0] - X


func _part(out: Array, at := Vector3.ZERO) -> VoxelShape:
	var item := VoxelShape.new()
	item.set_cubes(out)
	item.position = at
	add_child(item)
	return item


func _v(out: Array, at: Vector3, size: float, color: Color, glow := 0.0) -> void:
	out.append(VoxelShape.cube(at,size,color,glow,0.0 if glow > 0.45 else 1.0))


func _line(out: Array, a: Vector3, b: Vector3, size: float, color: Color, glow := 0.0) -> void:
	var n := maxi(1,ceili(a.distance_to(b) / size))
	for i in n + 1:
		_v(out,a.lerp(b,i / float(n)),size,color,glow)


func _rim(out: Array, p: Vector3, r: float, size: float, color: Color, glow := 0.0, axis := X) -> void:
	var n := ceili(TAU * r / size)
	for i in n:
		_v(out,p + Z.rotated(axis,TAU * i / n) * r,size,color,glow)


func _spark(out: Array, at: Vector3, r: float, color: Color) -> void:
	for i in 4:
		_line(out,at,at + Y.rotated(X,i * PI * 0.5) * r * (0.63 if i%2 else 1.0),0.047,color,0.92)
	_v(out,at,0.078,IVORY,1.32)


func _pillar(out: Array, toe: Vector3, radius: float, height: float) -> void:
	for i in 8:
		var side := Z.rotated(Y,i * PI * 0.25)
		var base := toe + side * radius * 0.61
		_line(out,base + Y * 0.12,base + Y * (height - 0.075),radius * 0.49,LAPIS if i%2 else EBONY)
		if i % 2 == 0:
			var edge := base + side * radius * 0.25
			_line(out,edge + Y * 0.14,edge + Y * (height - 0.05),0.065,BRONZE)
	for i in 3:
		_rim(out,toe + Y * [0.077,0.20,height - 0.047][i],radius * (0.82 if i==1 else 1.03),0.138,BRONZE if i==0 else GOLD,0.16,Y)


func _gear(at: Vector3, radius: float) -> void:
	var metal := []
	_rim(metal,Vector3.ZERO,radius * 0.77,0.116,BRONZE)
	_rim(metal,-X*0.063,radius * 0.73,0.07,GOLD,0.22)
	for i in 16:
		var ray := Y.rotated(X,i * PI / 8)
		_v(metal,ray * radius * 0.903,0.122,GOLD if i%2 else BRONZE,0.125)
		if i%4 == 0:
			_line(metal,ray * 0.07,ray * radius * 0.74,0.102,BRONZE)
	_v(metal,Vector3.ZERO,0.24,EBONY)
	_v(metal,-X*0.1,0.137,HONEY,0.56)
	_wheels.append(_part(metal,at))


func _heart(id: int) -> void:
	# Carve deep, faceted garnets. Only the centre stone has a pulse.
	var cells := []
	var real := id == 0
	for y in range(-6,6):
		for z in range(-6,7):
			var u := Vector2(z,y) * 0.185
			var r := u.length_squared() - 1.0
			if r*r*r - u.x*u.x*u.y*u.y*u.y > 0.0:
				continue
			var depth := clampi(4 - floori(u.length() * 3.0),1,4)
			for x in range(-depth,2):
				var p := Vector3(x,y,z) * 0.084
				var c := GARNET if real else JADE
				var glow := 0.12
				if x == -depth:
					var tint := clampf(0.6 - u.x * 0.28 + u.y * 0.34,0.06,0.98)
					c = GARNET.lerp(RUBY,tint) if real else JADE.lerp(ICE,tint)
					glow = 0.53
					if y >= 2 and y <= 3 and z in [-4,-3]:
						c = BLUSH if real else IVORY
						glow = 0.98
				_v(cells,p,0.087,c,glow)
	_hearts.append(_part(cells,_points[id]))


func _reliquary(out: Array) -> void:
	var c := _points[0]
	for i in 3:
		var focus := _points[i]
		var toe := Vector3(focus.x,0,focus.z)
		_pillar(out,toe,0.47,1.0 if i==0 else 0.72)
		if i == 0:
			continue
		# Tapered Venetian mirror, silvered in two diagonal strips.
		for h in range(-10,11):
			var w := 7 - maxi(0,absi(h)-6)
			for j in range(-w,w+1):
				var p := focus + Vector3(0.149,h * 0.107,j * 0.097)
				if absi(j) == w or absi(h) == 10:
					_v(out,p,0.139,BRONZE)
					_v(out,p - X * 0.08,0.079,GOLD,0.31)
				else:
					var stripe := posmod(h + j * 2,13)
					var ink := LAPIS if stripe >= 3 else (ICE if stripe == 0 else JADE)
					_v(out,p,0.116,ink,0.19)
		_spark(out,focus + Y * 1.27,0.17,ICE)
		var side := float(i*2 - 3)
		_gear(c + Vector3(0.11,-0.32,side * 1.09),0.512)
		var panel := []
		for j in 7:
			var rise := 0.72 - 0.046 * j
			var a := Vector3(0,0,side * (0.053 + 0.10 * j))
			_line(panel,a - Y * rise,a + Y * rise,0.115,EBONY if j%2 else LAPIS)
			_v(panel,a - X * 0.061 + Y * rise,0.113,GOLD,0.28)
			_v(panel,a - X * 0.061 - Y * rise,0.113,GOLD,0.28)
		var edge := Vector3(-0.081,0,side * 0.059)
		_line(panel,edge - Y * 0.69,edge + Y * 0.69,0.067,HONEY,0.51)
		_gates.append(_part(panel,c - X * 0.48))
	_rim(out,c,0.84,0.168,BRONZE)
	_rim(out,c - X * 0.08,0.81,0.071,HONEY,0.36)
	for i in 12:
		var ray := Y.rotated(X,TAU * i / 12)
		_v(out,c + ray * 0.846 - X * 0.121,0.112,RUBY if i%3 else HONEY,0.55)


func _carillon(at: Vector3, id: int) -> void:
	var metal := []
	var radius := 0.516 - id * 0.047
	for j in 9:
		var w: float = radius * [0.48,0.61,0.72,0.74,0.76,0.81,0.87,0.99,1.08][j]
		var center := -Y * (0.14 + 0.088 * j)
		_rim(metal,center,w,0.104,HONEY if j in [1,7] else (BRONZE if j%2 else GOLD),0.22,Y)
	_v(metal,-Y * 0.93,0.184,BRONZE)
	_v(metal,-Y * 1.02,0.132,MINT,0.72)
	_line(metal,Vector3.ZERO,-Y * 0.17,0.118,LAPIS)
	for j in range(id + 1):
		_v(metal,Vector3(-radius * 0.85,-0.486,(j - id/2.0) * 0.12),0.096,ICE,0.88)
	_bells.append(_part(metal,at + Y*0.48))


func _tower(out: Array) -> void:
	for side: float in [-1.0,1.0]:
		var foot := Vector3(0.76,0,side * 2.93)
		_pillar(out,foot,0.252,3.25)
		var last := foot + Y * 3.25
		for j in range(1,25):
			var a := PI * j / 48.0
			var next := Vector3(foot.x,3.25 + 1.18 * sin(a),foot.z * cos(a))
			_line(out,last,next,0.154,LAPIS)
			_line(out,last - X * 0.087,next - X * 0.087,0.069,GOLD,0.33)
			if j%4 == 0:
				_v(out,next - X * 0.096,0.114,MINT,0.54)
			last = next
		_gear(Vector3(0.83,1.26,side*1.31),0.66)
		_gear(Vector3(0.90,2.17,side*0.89),0.46)
		_line(out,foot + Y * 0.34,Vector3(0.76,0.34,0),0.185,LAPIS)
	for i in 3:
		var p := _points[i+1]
		_line(out,p + Y * 0.45,p + Y * (0.98 if i==1 else 1.67),0.112,BRONZE)
		_carillon(p,i)
	var bob := []
	_rim(bob,Vector3.ZERO,0.48,0.138,BRONZE)
	_rim(bob,-X * 0.061,0.442,0.072,HONEY,0.72)
	for k in range(-4,5):
		_line(bob,Vector3(0.04,k*0.09,-0.40),Vector3(0.04,k*0.09,0.40),0.096,EBONY)
	for s: float in [-1.0,1.0]:
		_line(bob,Vector3(-0.11,0.269,s*0.20),Vector3(-0.11,-0.269,-s*0.20),0.064,IVORY,1.12)
		_line(bob,Vector3(-0.11,s*0.269,-0.21),Vector3(-0.11,s*0.269,0.21),0.061,HONEY,0.86)
	_bob = _part(bob,_points[0])


# One short, original struck-metal sample pitched by bell size. The flock
# of voices is limited to one per bell on the arena SFX bus.
func _bell_tone() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var tone := AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 16000
	var data := PackedByteArray()
	data.resize(25600)
	for j in 12800:
		var t := j / 16000.0
		var p := TAU * 392.0 * t
		var note := sin(p) + 0.37 * sin(p * 2.75) * exp(-10.1 * t) + 0.21 * sin(p * 4.16) * exp(-8.4 * t)
		var envelope := smoothstep(0.0,0.005,t) * exp(-4.9*t) * (1.0 - smoothstep(0.62,0.8,t))
		data.encode_s16(2*j,roundi(12900 * envelope * note))
	tone.data = data
	for i in 3:
		var voice := AudioStreamPlayer3D.new()
		voice.stream = tone
		voice.pitch_scale = NOTES[i]
		voice.bus = "SFX"
		voice.unit_size = 6.0
		voice.max_distance = 23.0
		voice.position = _points[i+1]
		add_child(voice)
		_speakers.append(voice)


func _chime(id: int) -> void:
	if _last_chime == id:
		return
	_last_chime = id
	if id <= 0 or _speakers.is_empty() or Sfx.volume * Sfx.backdrop_mul <= 0.0:
		return
	var voice := _speakers[id-1]
	voice.volume_db = -8.0 + linear_to_db(Sfx.volume * Sfx.backdrop_mul)
	voice.play()


func pose(clock: float, selected: int, sounding: int, stamps: Array[float], departed: int, changed: float, opened: float, completed: float) -> void:
	var frame := floori(clock * 30)
	if frame == _frame:
		return
	_frame = frame
	var out := []
	var age := clock - completed if completed >= 0.0 else 0.0
	var motion := clock
	if _pulse:
		_beat(out,clock,stamps,opened,age)
	elif opened >= 0.0:
		motion = opened - 1.54 * (clock - opened)
		_ringing(out,clock,selected,stamps,age)
	else:
		_ringing(out,clock,sounding,stamps,age)
	for i in _wheels.size():
		var direction := 1 if i%2 else -1
		_wheels[i].rotation.x = motion * direction * (0.71 if _pulse else (0.92 if i%2 else 0.64))
	if changed >= 0 and clock-changed < 0.78:
		var reach := smoothstep(0.0,0.85,clock - changed)
		for i in 37:
			var ray := Y.rotated(X,i*2.402)
			var pos := _points[departed] + (ray * (0.78 + fposmod(i * 0.546,1.28)) - X * 0.34) * reach
			_v(out,pos,0.084 - 0.061 * reach,HONEY if i%2 else MINT,0.91)
	_fx.set_cubes(out)


func _beat(out: Array, clock: float, stamps: Array[float], opened: float, age: float) -> void:
	var heart := _points[0]
	var open := smoothstep(0,0.56,clock-opened) if opened >= 0 else 0.0
	var alive := smoothstep(0.0,0.31,age)
	var tick := fposmod(clock*(0.89 + 0.48*alive),1.0)
	var pulse := exp(-80.0*(tick-0.25)*(tick-0.25)) + 0.63*exp(-147.0*(tick-0.47)*(tick-0.47))
	_light.light_color = ICE.lerp(RUBY,open)
	_light.light_energy = 1.22 + open * pulse * 1.46
	_hearts[0].scale = Vector3.ONE * (0.92 + pulse * (0.14 + 0.22*alive))
	_hearts[0].position = heart - X * alive * 0.87 + Y * alive * 0.41
	for i in 2:
		var p := _points[i+1]
		var side := 2.0 * i - 1
		var elapsed := clock - stamps[i+1] if stamps[i+1] >= 0 else -1.0
		var gone := smoothstep(0,0.56,elapsed)
		_hearts[i+1].visible = gone < 0.99
		_hearts[i+1].scale = Vector3.ONE * maxf(0.01,1.0 - gone)
		_hearts[i+1].rotation.y = (0.22 * sin(clock * 1.33) + PI * gone) * side
		_gates[i].position = heart - X * 0.48 + Z * side * open * 0.758
		if elapsed < 0.0:
			_spark(out,p + Vector3(-0.227,0.48 + 0.064*sin(clock*3.12),side*0.42),0.09,ICE)
		else:
			for j in 16:
				var t := fposmod(clock + j/16.0,1.0)
				var point := p.lerp(heart,t) + Y * (1.19 * sin(t*PI)) - X * 0.28
				_v(out,point,0.039 + 0.027 * t,IVORY if j%3 else RUBY,0.88)
		if age > 0:
			# The brass machine draws one luminous heartbeat across both panes.
			for k in 45:
				var u := k/45.0
				var phase := fposmod(u-age*0.92,1.0) - 0.5
				var wave := sin(phase * 32.0) * exp(-phase * phase * 92.0)
				var trace := _hearts[0].position + Vector3(-0.1,wave * 0.71,side * (0.43 + 2.26*u))
				_v(out,trace,0.059,BLUSH if k%3 else RUBY,0.87)


func _ringing(out: Array, clock: float, lit: int, stamps: Array[float], age: float) -> void:
	var p := _points[0]
	var struck := stamps[0] >= 0
	_bob.position = p
	_line(out,_pivot,p,0.095,GOLD,0.24)
	_v(out,_pivot,0.163,HONEY,0.62)
	var target := _points[lit] if struck else p
	_light.position = target - X*0.94
	_light.light_energy = 1.24 + 0.38*sin(clock * 5.21)
	_light.light_color = MINT if struck else HONEY
	_chime(0 if age > 0 else lit)
	for i in 3:
		var q := _points[i+1]
		var active := lit == i+1 and age <= 0
		var angle := 0.19 * sin(5.65*clock) if active else 0.0
		if stamps[i+1] >= 0:
			var since := clock - stamps[i+1]
			angle = 0.47 * sin(since*12.0) * exp(-since*3.4)
			_bells[i].scale = Vector3.ONE * (1.0 - 0.43 * smoothstep(0.0,0.46,since))
		_bells[i].rotation.x = angle
		if active:
			_spark(out,q + Vector3(-0.72,0,0),0.19,MINT if struck else HONEY)
			var r := 0.61 + 0.080 * cos(clock * 5.3)
			for j in 24:
				var point := q + Y.rotated(X,j*TAU/24 + clock) * r - X*0.21
				_v(out,point,0.065,MINT if struck else HONEY,0.84)
			if struck:
				for j in 18:
					var u := fposmod(j / 18.0 + clock * 1.24,1.0)
					_v(out,p.lerp(q,u) - X*0.36 + Z * 0.126*sin(u*TAU),0.045,MINT,0.66)
		elif stamps[i+1] >= 0:
			_v(out,q - Y*0.33,0.128,MINT,0.72)
	if age > 0:
		# The missing hour rises from the stopped pendulum as an hourglass.
		var gem := p.lerp(Vector3(-0.93,2.57,0),smoothstep(0.0,1.1,age))
		for s: float in [-1.0,1.0]:
			_rim(out,gem + Y*s*0.68,0.405,0.086,GOLD,0.61,Y)
			for i in range(1,7):
				var u := float(i)/7.0
				_rim(out,gem + Y*s*0.68*u,0.39*u,0.058,ICE,0.47,Y)
		for i in 46:
			var y := fposmod(i*0.278 + age*1.16,1.0) * 1.23 - 0.615
			_v(out,gem + Y*y + Z.rotated(Y,i*2.7) * absf(y)*0.46,0.052,HONEY,1.08)

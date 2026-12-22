extends Node
## Five visitors read beside the doors. Only after a local stamp do
## they trace the rival's stroke, in the orientation seen from the path.
## Copy it in the bout and their books grow wings and perch on a hat.
## Return the rival's bolt on a later visit and a chalk shield repeats
## the trick over the open book, with the actual answer on its face.
const Tower := preload("res://scripts/ordan/hub/tower_lesson.gd")
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Life := preload("res://scripts/ordan/hub/academy_life.gd")
const MINT := Color("94e9da")
const START := Color("ff8879")
const CELLS := 62
enum { READING, TEACHING, CHEERING, DEFLECTING }


class Reader:
	var door: HubSpot
	var school: String
	var path: PackedVector2Array
	var color: Color
	var response: PackedVector2Array
	var enamel: Color
	var row: Array
	var pupil: MultiMeshInstance3D
	var book: MultiMeshInstance3D
	var chalk: MultiMeshInstance3D
	var stage := -1
	var began := 0.0
	var poll := -1.0
	var still := false

	func show(yes: bool) -> void:
		pupil.visible = yes
		book.visible = yes
		chalk.visible = yes


var readers: Array[Reader] = []
var _life: Life
var _next := 0.0


func setup(life: Life, spots: Array) -> void:
	_life = life
	for spot: HubSpot in spots:
		var wing := String(spot.get_meta("tower",""))
		if wing not in Tower.RIVALS:
			continue
		var r := Reader.new()
		r.door = spot
		r.school = Tower.RIVALS[wing]
		r.path = Ink._unit(Ink.pattern(r.school))
		r.color = GlyphBank.color_of(Grammar.school(r.school).symbol).lerp(Life.PALE,0.24)
		# Keep the 2.4 m door and the walkers crossing the north path clear.
		var feet := spot.position.slide(Vector3.UP) - spot.basis.x*2.04
		var idx := life._people.size()+readers.size()
		var pair := life._scholar_pair(feet,feet,idx,spot.rotation.y+0.59,idx)
		r.row = pair[0]
		r.pupil = r.row[0]
		r.pupil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.book = pair[1]
		r.chalk = life._batch("DoorScript",feet,true)
		r.chalk.basis = spot.basis
		var mm := r.chalk.multimesh
		mm.instance_count = CELLS
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-0.75,0.66,-0.48),Vector3(2.0,2.44,1.38))
		r.show(false)
		readers.append(r)


func _process(_delta: float) -> void:
	if _life._time < _next:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		sample(cam.global_position,_life._time)
	_next = _life._time+0.05


func sample(eye: Vector3, now: float) -> void:
	for r in readers:
		var d := eye.distance_squared_to(r.chalk.global_position+Vector3.UP*1.42)
		if d>225.0 or d<1.44 or not r.door.enabled:
			if r.pupil.visible:
				r.show(false)
				r.poll = -1.0
			continue
		var before := r.stage
		if now>=r.poll:
			r.poll = now+0.36
			var known := Tower.record()
			r.stage = READING
			for id: String in Tower.WINGS[r.door.get_meta("tower")]:
				if known.has(id):
					if Ink.returned(r.school):
						r.stage = DEFLECTING
						if r.response.is_empty():
							# TowerGuard also lends basic counters. They do
							# not all have study scrolls of their own.
							var answer: String = Grammar.school(r.school).counter
							var glyph: String = Grammar.school(answer).symbol
							r.response = Ink._unit(GlyphShapes.build(glyph))
							r.enamel = GlyphBank.color_of(glyph).lerp(Life.PALE,0.35)
					else:
						r.stage = CHEERING if Ink.copied(r.school) else TEACHING
					break
		if before!=r.stage or not r.pupil.visible:
			r.began = now
			r.show(true)
		elif r.still and _life._paper_still:
			continue
		r.still = _life._paper_still
		var age := now-r.began + (3.65 if r.stage==CHEERING else 0.0)
		_paint(r,3.0 if r.still else fposmod(age,6.0))


func _paint(r: Reader, beat: float) -> void:
	var lift := 0.0
	var flap := 0.0
	if r.stage==CHEERING and not r.still:
		lift = smoothstep(3.1,4.0,beat)*(1.0-smoothstep(4.7,5.65,beat))
		flap = sin(18.0*beat)*lift
	var teach := smoothstep(0.2,0.7,beat)*(1.0-smoothstep(3.0,3.8,beat)) if r.stage!=READING else 0.0
	var nod := 0.0 if r.still else sin(TAU*beat/3.0)*0.048
	var phase := 1.9 if r.still else fposmod(beat,3.0)
	if r.stage==DEFLECTING:
		teach = 1.0
		# A little bow when the mote strikes the rim.
		nod += 0.12*smoothstep(0.56,0.80,phase)*(1.0-smoothstep(0.80,1.23,phase))
	r.pupil.rotation = Vector3(0.16*(1.0-teach)-0.31*lift+nod,r.row[3],0.0)
	var pivot := Vector3(0.23,1.14,0)
	var arm := Basis(Vector3.RIGHT,-1.25*teach-1.65*lift)
	var motion := Transform3D(arm,pivot-arm*pivot)
	r.pupil.multimesh.set_instance_transform(r.row[4],motion*r.row[5])
	r.pupil.multimesh.set_instance_transform(r.row[4]+1,motion*r.row[6])
	var page := Vector3(0.38,0.97+nod,0.47).lerp(Vector3(0.06,2.24*r.pupil.scale.y,0.26),lift)
	r.book.position = r.chalk.transform*page
	r.book.rotation = Vector3(-0.25+0.15*lift,r.row[3],nod*2.0)
	_life._painting = r.chalk.multimesh
	_life._painted = 0
	if r.stage==DEFLECTING:
		_reflection(r,phase)
	elif r.stage!=READING and beat<4.0:
		var n := clampi(1+int((beat-0.42)*21.0),1,r.path.size())
		for i in n:
			var point := r.path[i]
			var at := Vector3(0.74+point.x*0.75,1.58-point.y*0.75,0.51)
			var tint := START if i==0 else (Life.PALE if i==n-1 else r.color)
			var w := 0.078 if i==0 or i==n-1 else 0.046
			_life._box(at,Vector3.ONE*w,tint,1.75)
	if r.stage==CHEERING:
		for side in [-1,1]:
			for j in 4:
				var root := page+Vector3(side*0.202,0.045,0.096-j*0.065)
				var tip := root+Vector3(side*(0.16+0.036*j),0.17+0.19*flap-0.03*j,-0.14)
				_life._bar(root,tip,0.052,MINT if j<3 else Life.GOLD,1.45)
	r.chalk.multimesh.visible_instance_count = _life._painted
	_life._painting = null


## One existing chalk batch. In reduced motion the whole return arrow
## stays drawn and the mote sits at its tip. No lights or projectiles.
func _reflection(r: Reader, phase: float) -> void:
	var centre := Vector3(0.72,1.70,0.56)
	for i in r.response.size():
		var point := r.response[i]
		var tint := START if i==0 else (Life.PALE if i==r.response.size()-1 else r.enamel)
		var edge := 0.072 if i==0 or i==r.response.size()-1 else 0.046
		_life._box(centre+Vector3(point.x,-point.y,0)*0.52,Vector3.ONE*edge,tint,1.65)
	var rim := centre+Vector3.UP*0.46
	var jewel := centre+Vector3.DOWN*0.55
	for sign_: float in [-1.0,1.0]:
		var shoulder := centre+Vector3(0.425*sign_,0.36,0)
		var hip := centre+Vector3(0.395*sign_,-0.26,0)
		_life._bar(rim,shoulder,0.054,Life.GOLD,1.35)
		_life._bar(shoulder,hip,0.046,Life.BRASS,1.15)
		_life._bar(hip,jewel,0.054,Life.GOLD,1.35)
	var cut := Basis(Vector3.BACK,PI/4.0)
	_life._box(jewel,Vector3.ONE*0.085,r.color,1.45,cut)
	var start := rim+Vector3(-0.72,0.59,0)
	var end := rim+Vector3(0.41,0.66,0)
	_life._bar(start,rim,0.031,r.color,0.82)
	_life._bar(rim,end,0.036,MINT,1.08)
	_life._bar(end,end+Vector3(-0.18,-0.06,0),0.043,Life.GOLD,1.5)
	_life._bar(end,end+Vector3(0.02,-0.19,0),0.043,Life.GOLD,1.5)
	var mote := start.lerp(rim,smoothstep(0.0,0.80,phase)) if phase<0.80 else rim.lerp(end,smoothstep(0.80,1.76,phase))
	# Shrink the departing spark into its arrow before the next one forms.
	var shine := lerpf(0.08,1.0,smoothstep(0.0,0.24,phase)*(1.0-smoothstep(2.34,2.90,phase)))
	_life._box(mote,Vector3.ONE*0.122*shine,r.color,1.6,cut)
	_life._box(mote+Vector3.BACK*0.066*shine,Vector3.ONE*0.057*shine,Life.PALE,1.7,cut)

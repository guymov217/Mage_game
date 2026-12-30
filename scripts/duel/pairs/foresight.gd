extends "res://scripts/duel/pairs/amber_window.gd"
## Foresight reads only the pen now moving in the bubble. No previous
## glyph, aim, button or queued release is ever copied into the cast.
const Mirror := preload("res://scripts/duel/pairs/private_stroke.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
var contacts := {}
var readings := {}
var dazzled := {}


func start() -> void:
	accent = Color("ffa7eb")
	paint_edge = Color("a52f89")
	super()


func _offer(f: Fighter) -> void:
	if not _allowed(f) or f is Creature:
		return
	var id := f.get_instance_id()
	if contacts.has(id) or dazzled.has(id):
		return
	if not Sight.sees(self,f,Sight.point(source)):
		dazzled[id] = true
		note("averted",id)
		return
	contacts[id] = f
	note("listening",id)


func prepare(f: Fighter,_p: VoxelPart,_h: HitEvent,_axis: Vector3,_k: float,_q: Dictionary) -> void:
	_offer(f)


func _inside(f: Fighter) -> bool:
	if not is_instance_valid(f) or not _allowed(f):
		return false
	for q: Dictionary in pockets:
		if occupied(f,q):
			return true
	return false


func _end(id: int) -> void:
	if readings.has(id):
		Mirror.erase(readings[id])
		readings.erase(id)
		note("hidden",id)


func _listen() -> void:
	for id: int in contacts.keys():
		var f: Fighter = contacts[id] if is_instance_valid(contacts[id]) else null
		if not _inside(f) or dazzled.has(id):
			_end(id)
			contacts.erase(id)
			continue
		var pen := Mirror.pen(self,f)
		if pen==null or not pen.drawing or pen.stroke==null or pen.stroke.size()<2:
			_end(id)
			continue
		if not readings.has(id):
			readings[id] = Mirror.blank(self,f,accent)
			note("reading",id)
		var q: Dictionary = readings[id]
		if int(q.line)!=pen.stroke.get_instance_id() or int(q.count)!=pen.stroke.size():
			Mirror.copy(q,pen.stroke)
		Mirror.paint(self,q,true)


func advance(dt: float) -> void:
	super(dt)
	if not pockets.is_empty():
		for f: Fighter in others():
			if not contacts.has(f.get_instance_id()) and not dazzled.has(f.get_instance_id()) and _inside(f):
				_offer(f)
	_listen()


func lit_segment(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	for id: int in contacts.keys():
		if not is_instance_valid(contacts[id]):
			continue
		var f: Fighter = contacts[id]
		var eye := Sight.point(f)
		if not eye.is_finite():
			continue
		var foot := a if a==b else Geometry3D.get_closest_point_to_segment(eye,a,b)
		if (f==skin or foot.distance_to(eye)<=r+0.23) and sees(foot,eye):
			dazzled[id] = true
			_end(id)
			contacts.erase(id)
			note("cleared",id)


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	super(school,at,r,power,from)
	if school=="light":
		lit_segment(at,at,r,null)
	elif school=="chaos":
		_listen()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall" and not retired and not sites.is_empty():
		# One open eye spans the armed row. Its pupil follows the pen motif of the live pockets.
		var across := flat_aim().cross(UP)
		var centre: Vector3 = sites[sites.size() >> 1].at+UP*1.69
		for sign_: float in [-1.0,1.0]:
			for j in 24:
				var u := j/24.0
				var v := (j+1)/24.0
				var lift := UP*sign_*(0.79+0.05*cos(t*3.8))
				var p1 := centre+across*((u-0.5)*5.6)+lift*sin(u*PI)
				var p2 := centre+across*((v-0.5)*5.6)+lift*sin(v*PI)
				Ink.line(out,p1,p2,0.151,accent,0.96)
		var iris := centre+across*(0.24*sin(t*2.07))
		for j in 18:
			var radius := UP.rotated(flat_aim(),TAU*j/18.0)
			Ink.line(out,iris+radius*0.215,iris+radius*0.565,0.111,paint_edge,0.79)
		out.append(VoxelShape.cube(iris,0.281,accent,1.23))
	var x := flat_aim().cross(UP)
	for q: Dictionary in pockets:
		var a: Vector3 = q.a+UP*0.51
		for sign_: float in [-1.0,1.0]:
			for n in 10:
				var u := n/10.0
				var v := (n+1)/10.0
				var h := UP*(0.21+0.079*cos(t*4.1))*sign_
				Ink.line(out,a+x*(u-0.5)+h*sin(u*PI),a+x*(v-0.5)+h*sin(v*PI),0.061,accent,1.16)
		out.append(VoxelShape.cube(a+x*0.11*sin(t*3.61),0.151,paint_edge,1.05))


func clear_objects() -> void:
	for q: Dictionary in readings.values():
		Mirror.erase(q)
	readings.clear()
	contacts.clear()

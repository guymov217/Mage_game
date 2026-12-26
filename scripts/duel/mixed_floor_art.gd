extends "res://scripts/duel/school_contact_art.gd"
## One bounded batch per cast. Carved sockets and bright shoulders show
## the actual contact width, including the larger joint under the crosshair.
const Footprint := preload("res://scripts/duel/mixed_floor.gd")
var stem := ""
var crown := ""
var _tell := 0.0
var _duration := 0.0


func mark(court: Courtyard, a: String, b: String, segments: Array, w: float) -> void:
	super.mark(court,a,b,segments,w)
	stem = a
	crown = b
	set_physics_process(false)


## A triggered Rune already has a real circular boundary. Inlay its
## interior only during the tell, without disclosing a waiting trap.
func warn(court: Courtyard, a: String, b: String, axis: Vector3, radius: float, seconds: float) -> void:
	var unit := radius*0.36
	mark(court,a,b,Footprint.path(a,b,axis,unit),unit*0.55)
	_duration = seconds
	set_physics_process(true)
	field_frame(0.0,0.0)


func _physics_process(dt: float) -> void:
	_tell += dt
	if _tell >= _duration:
		queue_free()
		return
	field_frame(_tell/_duration,0.0)


func _crest(school: String, u: float) -> float:
	# Relief belongs to each school as well as its plan. A blade leans,
	# a falling weight drops inward, a flame climbs towards its tip.
	match school:
		"gravity","earth","metal","time": return 0.26-0.14*u
		"life","nature","levitation","fire","light": return 0.11+0.31*u
		"water","air","sound","space","illusion": return 0.13+0.15*sin(PI*u)
		"lightning","blades","ice","beasts","chaos": return 0.33 if u>0.5 else 0.10
		_: return 0.16+0.12*u


func _cap(p: Vector3, radius: float, pigment: Color, k: float) -> void:
	# Interleaved squares stay inside the rounded end of a live segment.
	for i in 2:
		var y := 0.024+i*0.002
		_stone(p+U*y,Basis(U,i*PI*0.25),Vector3(radius*1.414,0.034,radius*1.414)*k,pigment)


func field_frame(progress: float, decay: float) -> void:
	if decay >= 1.0 or parts.is_empty():
		visible = false
		return
	var t := clampf(progress,0.0,1.0)
	var out := maxf(decay,0.0)
	var index := roundi((t+out)*14.0)
	if index == previous:
		return
	previous = index
	used = 0
	var k := 1.0-out
	var r := width*0.56
	var sense := width/0.42
	var capped := {Vector3.ZERO:true}
	for seg: Array in parts:
		var start: Vector3 = seg[0]
		var finish: Vector3 = seg[1]
		var head: bool = seg[2]
		var d := start.direction_to(finish)
		var side := d.cross(U)
		var frame := Basis(side,U,-d)
		var length_m := start.distance_to(finish)
		var mid := (start+finish)*0.5
		var pigment := reply if head else primary
		var stone := pigment.darkened(0.53)
		var trim := pigment.lerp(pale,0.08+0.45*t)
		var school := crown if head else stem
		var depth := clampf(mid.length()/maxf(width*3.1,0.01),0.0,1.0)
		var lift := 0.0 if reduced else 0.36*sin(PI*out)
		var h := (_crest(school,depth)*(0.4+0.6*t)+lift)*sense
		# Adjacent sections share one socket, including at a branch.
		_stone(mid+U*0.028,frame,Vector3(r*2,0.045,length_m)*k,stone)
		for flank: float in [-1.0,1.0]:
			_stone(mid+U*0.059+side*r*flank*0.87,frame,Vector3(r*0.19,0.036,length_m)*k,pigment)
		for end: Vector3 in [start,finish]:
			if not capped.has(end):
				_cap(end,r,stone,k)
				capped[end] = true
		var pitch := 0.21 if head else -0.21
		var top := mid+U*(0.05+h*0.5)
		_stone(top,frame*Basis(Vector3.RIGHT,pitch),Vector3(r*0.92,h,length_m*0.77)*k,pigment)
		_stone(top+U*0.5*h,frame*Basis(Vector3.RIGHT,pitch),Vector3(r*0.36,0.034,length_m*0.68)*k,trim)
	_cap(Vector3.ZERO,width,primary.darkened(0.37),k)
	_stone(U*0.078,Basis(U,PI*0.25),Vector3(width,0.08,width)*k,reply)
	_stone(U*0.135,Basis(U,PI*0.25),Vector3(width*0.51,0.049,width*0.51)*k,pale)
	multimesh.visible_instance_count = used

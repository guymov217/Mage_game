extends "res://scripts/duel/pairs/psychic_gaze.gd"
## The psychic carrier supplies one real brow strike and recoil.
## A held gaze refreshes only when a new stroke actually finishes.
const Mirror := preload("res://scripts/duel/pairs/private_stroke.gd")
const SUN := Color("ffc952")
var readings := {}
var known := {}
var scrambled := {}


func core() -> Color:
	return SUN


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source:
		super(p,hit)


func flight(t: float,speed: float) -> Array:
	var out := super(t,speed)
	for n in 6:
		var u := n/5.0
		for sign_: float in [-1.0,1.0]:
			out.append(VoxelShape.cube(Vector3((u-0.5)*0.22*sign_,(u-0.5)*0.31,-0.243),0.055,SUN,1.17))
	return out


func gazed(f: Fighter,_brow: VoxelPart,_at: Vector3,first: bool) -> void:
	var id := f.get_instance_id()
	if first:
		note("pressure",id)
		if spec.form=="imbue":
			note("returned",id)
	if scrambled.has(id):
		return
	var input_ := Mirror.pen(self,f)
	if input_==null or input_.last_completed_line==null:
		return
	var s := input_.last_completed_line
	if s.size()<2 or known.get(id,0)==s.get_instance_id():
		return
	known[id] = s.get_instance_id()
	if readings.has(id):
		Mirror.erase(readings[id])
	var q := Mirror.blank(self,f,SUN)
	q["end"] = age+Tuning.f("combo.hindsight.s")
	Mirror.copy(q,s)
	readings[id] = q
	note("replay",id)


func work(dt: float) -> void:
	super(dt)
	for id: int in readings.keys():
		var q: Dictionary = readings[id]
		if retired or age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or friend(q.f):
			Mirror.erase(q)
			readings.erase(id)
		else:
			Mirror.paint(self,q,false)


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	super(school,at,r,power,from)
	if retired or school!="chaos":
		return
	for id: int in readings.keys():
		var q: Dictionary = readings[id]
		if not is_instance_valid(q.f):
			continue
		for eye: Vector3 in [Sight.point(q.f),Sight.point(source)]:
			if eye.is_finite() and at.distance_to(eye)<=r+0.26 and sees(at,eye):
				Mirror.erase(q)
				readings.erase(id)
				scrambled[id] = true
				note("scrambled",id)
				break


func busy() -> bool:
	return not readings.is_empty() or super()


func retire() -> void:
	for q: Dictionary in readings.values():
		Mirror.erase(q)
	readings.clear()
	super()

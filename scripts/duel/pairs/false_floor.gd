extends "res://scripts/duel/pairs/water_mirage.gd"
## Dry patches grow with the same ragged floor geometry. They never
## enter room water, never claim a zone and never run a physics test.
const TINT := [DEEP,Color("236bad"),BLUE,Color("86e6ff")]
var images := []


func _copy(patch: Dictionary,at: Vector3) -> bool:
	if cleared or not at.is_finite():
		return false
	var a := ground(at+UP*0.105)
	if not a.is_finite() or not sees(patch.at+UP*0.094,a+UP*0.094) or home.water_floor.wet_at(a):
		return false
	for img: Dictionary in images:
		if (img.at as Vector3).distance_to(a)<float(patch.r)*1.16:
			return false
	var z := Zone.new(self,6.0)
	z.pour(a,patch.r)
	images.append({"at":a,"zone":z,"owner":patch,"until":age+float(patch.left)*Tuning.f("combo.payload_share")})
	note("dry",images.size())
	return true


func place(at: Vector3) -> void:
	if painted:
		return
	if spec.form=="beam":
		var lane := _spawn(at,float(cfg.lane_m))
		if not lane.is_empty():
			for sign_: float in [-1.0,1.0]:
				_copy(lane,lane.at+side*sign_*float(lane.r)*1.94)
		return
	var patch := _spawn(at,float(cfg.pool_m))
	if patch.is_empty():
		return
	painted = true
	var n := Tuning.i("combo.water_illusion.fakes")
	if spec.form=="wall":
		var other := _spawn(patch.at-flat_aim()*float(patch.r)*1.66,patch.r)
		for sign_: float in [-1.0,1.0]:
			_copy(patch,patch.at+side*sign_*float(patch.r)*1.95)
			if not other.is_empty():
				_copy(other,other.at+side*sign_*float(other.r)*1.95)
	elif spec.form=="nova":
		var a := feet_point()
		for i: int in n:
			_copy(patch,a+flat_aim().rotated(UP,TAU*(i+1)/(n+1))*float(patch.r))
	else:
		var axis := flat_aim().rotated(UP,float(cast_id%7)*0.263)
		for i in 12:
			if images.size()>=n:
				break
			_copy(patch,patch.at+axis.rotated(UP,TAU*i/3.0+floorf(i/3.0)*0.51)*float(patch.r)*1.93)


func show_light(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in images:
		if lit(a,b,q.at+UP*0.067,r+float(q.owner.r)):
			images.clear()
			cleared = true
			note("revealed")
			return


func update_images(dt: float) -> void:
	for q: Dictionary in images.duplicate():
		if age>=float(q.until) or not q.owner.has("zone") or not ponds.has(q.owner) or home.water_floor.wet_at(q.at):
			images.erase(q)
			continue
		if DisplayServer.get_name()!="headless":
			q.zone.grow(dt)


func clean_up() -> void:
	images.clear()


func _portrait(out: Array,q: Dictionary) -> void:
	if not is_instance_valid(source) or not is_instance_valid(source.torso):
		return
	var a: Vector3 = q.at+UP*0.047
	var d := (source.torso.global_position-a).slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	if not sees(a,source.torso.global_position):
		return
	var across := d.cross(UP)
	for part: VoxelPart in source.parts:
		if not is_instance_valid(part) or part.missing or part.severed:
			continue
		var delta := part.global_position-source.torso.global_position
		var center := a+(across*delta.dot(across)-d*delta.y)*float(q.r)*0.64
		out.append(VoxelShape.cube(center,0.136 if part==source.torso else 0.093,DEEP,0.11))
		if part==source.head:
			Ink.line(out,center-across*0.128,center+across*0.128,0.047,WHITE)
			Ink.line(out,center,center-d*0.122+across*0.044,0.074,LILAC)


func paint(out: Array) -> void:
	super(out)
	if retired:
		return
	for pond: Dictionary in ponds:
		if pond.get("chill",0.0)<=0.0:
			_portrait(out,pond)
	for q: Dictionary in images:
		var zone: Zone = q.zone
		if not trap.is_empty():
			for i in 6:
				var d := side.rotated(UP,i*TAU/6.0)
				var mark: Vector3 = q.at+d*0.53+UP*0.046
				Ink.line(out,mark,mark-d*0.26+d.cross(UP)*0.13,0.061,WHITE)
		for key: Vector2i in zone.cells:
			var a := zone.place(key)
			var n := int(zone.cells[key].n)
			var distance := a.distance_to(q.at)
			var v := sin((0.0 if quiet else age*4.0)-distance*10.0)
			var ink: Color = TINT[3 if v>0.93 else n%3]
			if distance>float(q.owner.r)*0.77:
				ink = ink.lerp(LILAC,0.226)
			out.append(VoxelShape.cube(a-UP*(0.082-v*0.012),Zone.CELL*1.04,ink,0.08,1.0,1.0))

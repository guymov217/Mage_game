extends "res://scripts/duel/pairs/hanging_lens.gd"
## A magnet lifts worn iron only while the wearer stays under the orb.
## Projectiles always pass. Bare cloth takes just the levitation thump.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const LILAC := Color("e6d8ff")
const Plate := preload("res://scripts/duel/pairs/plate_arc.gd")
const CORE := Color("9fb3c8")
const GAP := &"ord_brace_gap"
const TAG := &"ord_iron_lift"
const COAT := &"ord_iron_lift_coat"
var toes := {}
var next_seek := 0.0


func start() -> void:
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)


func release_look() -> Dictionary:
	return {"chunks":[LILAC,CORE],"light":CORE,"sparks":[CORE,LILAC],"n":13}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


func burst() -> void:
	for i: int in [-1,0,1]:
		var d := ev.aim_dir.rotated(UP,float(i)*float(cfg.fan_rad))
		_gate(ev.tip,ev.tip+d*float(cfg.train_m),d,float(cfg.orb_m),"train",0.82)


func iron_kg(f: Fighter) -> float:
	var kg := 0.0
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		for row: Dictionary in p.get_meta(&"armor",[]):
			if ClashSound.is_metal(row.mat) and not Fighter._cosmetic(row.id) and 1 in row.on:
				kg += int(row.alive)*float(Data.material(String(row.mat)).get("mass",0.03))*Armory.KG_PER_CELL
	return kg


func imbue() -> void:
	super()
	if coat>0.0 and not source.has_meta(COAT):
		source.set_meta(COAT,self)


func _uncoat() -> void:
	if is_instance_valid(source) and source.has_meta(COAT) and source.get_meta(COAT)==self:
		source.remove_meta(COAT)


func _under(q: Dictionary,f: Fighter,p: VoxelPart) -> bool:
	if q not in gates or q.mode in ["wand","fall"] or not eligible(f,q.single) or not mobile(f) or f.in_air():
		return false
	if not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.freeze or f.torso.freeze:
		return false
	var diff: Vector3 = p.global_position-q.at
	var reach := Tuning.f("combo.iron_lift.column_m")
	return diff.slide(UP).length()<=reach and absf(diff.y)<float(cfg.reach_m) and sees(q.at,p.global_position)


func _tug(q: Dictionary,f: Fighter,p: VoxelPart) -> void:
	var id := f.get_instance_id()
	if f.has_meta(TAG) or f.has_meta(GAP) or not _under(q,f,p):
		return
	var dir: Vector3 = (p.global_position-q.at).slide(UP).normalized()
	if warded(f,dir if not dir.is_zero_approx() else flat_aim(),p.global_position,"levitation"):
		return
	var span := control(f,Tuning.f("combo.iron_lift.hold_s"))
	if span<=0.0:
		return
	f.set_meta(TAG,self)
	f.set_meta(GAP,self)
	toes[id] = {"f":f,"gate":q,"p":p,"until":age+span,"id":id,"kg":iron_kg(f)}
	note("on_toes",id)
	cue("brand_clang",p.global_position)


func _lower(s: Dictionary) -> void:
	for key: StringName in [TAG,GAP]:
		if is_instance_valid(s.f) and s.f.has_meta(key) and s.f.get_meta(key)==self:
			s.f.remove_meta(key)
	toes.erase(s.id)
	note("lowered",s.id)


func _touch_gate(q: Dictionary) -> void:
	super(q)
	if q in gates and q.mode=="park":
		for f: Fighter in others():
			if eligible(f,q.single) and not used.has(f.get_instance_id()):
				var plate := Plate.plate(f)
				if is_instance_valid(plate):
					_tug(q,f,plate)


func _move_gate(q: Dictionary,dt: float) -> void:
	super(q,dt)
	if spec.form!="raise" or q.mode!="park" or q not in gates:
		return
	if age>=next_seek:
		next_seek = age+0.12
		var best := 0.0
		q.erase("target")
		for f: Fighter in others():
			if not eligible(f):
				continue
			var plate := Plate.plate(f)
			if not is_instance_valid(plate) or plate.global_position.distance_to(q.at)>float(cfg.seek_m) or not sees(q.at,plate.global_position):
				continue
			var mass := iron_kg(f)
			if mass>best:
				q["target"] = plate
				best = mass
	if is_instance_valid(q.get("target")):
		var p: VoxelPart = q.target
		if is_instance_valid(p.fighter) and eligible(p.fighter) and Plate.plate(p.fighter)==p and sees(q.at,p.global_position):
			q.at = q.at.move_toward(p.global_position,dt*float(cfg.follow_mps))


func _lane(dt: float) -> void:
	super(dt)
	if jet.is_empty() or gates.is_empty():
		return
	var q: Dictionary = gates.front()
	if q.mode=="tow" and is_instance_valid(jet.hit.get("fighter")):
		q.at = jet.to
		var f: Fighter = jet.hit.fighter
		_tug(q,f,Plate.plate(f))


func upkeep(dt: float) -> void:
	super(dt)
	if coat<=0.0:
		_uncoat()
	for s: Dictionary in toes.values():
		if age>=float(s.until) or not is_instance_valid(s.f) or not _under(s.gate,s.f,s.p) or Plate.plate(s.f)!=s.p or not s.f.has_meta(TAG) or s.f.get_meta(TAG)!=self:
			_lower(s)
			continue
		# The plate bears part of its own weight. Never hoist the owner
		# bodily or suspend gravity on the remaining limbs.
		var p: VoxelPart = s.p
		var ratio := clampf(iron_kg(s.f)/float(cfg.full_kg),0.24,1.0)
		var lift := clampf(float(s.f.gravity)*dt*ratio*0.88,0.0,maxf(0.0,0.21-p.linear_velocity.y))
		if lift>0.0:
			p.apply_central_impulse(UP*p.mass*lift)
			note("lift",lift)


func spark(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in gates.duplicate():
		if q.at.distance_to(at)>r+float(q.r) or not sees(at,q.at):
			continue
		if q.mode=="wand":
			coat = 0.0
			_uncoat()
		elif q.mode=="tow":
			held = -1.0
			jet.clear()
		gates.erase(q)
		note("dispelled",q.id)
	_release_lost()


func _release_lost() -> void:
	for s: Dictionary in toes.values():
		if s.gate not in gates or s.gate.mode=="fall":
			_lower(s)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if school=="gravity":
		super(school,at,r,energy,origin)
		_release_lost()
		if coat<=0.0:
			_uncoat()
	elif school=="lightning":
		spark(at,r)


func stop_all() -> void:
	for s: Dictionary in toes.values():
		_lower(s)
	_uncoat()
	super()


func paint(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.071,Color("a7d4ff"),1.02)
	super(out)
	if spec.form=="wall":
		# Raise the same horseshoe and lit pole tips carried by the live magnetic orb.
		var row_axis := flat_aim().cross(UP).normalized()
		for mark: Dictionary in marks:
			var opening := clampf((age-float(mark.born))/float(cfg.arm_s),0.0,1.0)
			var crown: Vector3 = mark.at+UP*(float(cfg.high_m)*opening+0.38)
			Ink.line(out,crown-row_axis*0.31,crown+row_axis*0.31,0.125,CORE,0.73)
			for hand: int in [-1,1]:
				var end := crown+row_axis*0.31*float(hand)
				var pole := end-UP*(0.16+0.24*opening)
				Ink.line(out,end,pole,0.115,CORE,0.75)
				out.append(VoxelShape.cube(pole,0.158,LILAC,1.31))
	for q: Dictionary in gates:
		if q.mode=="fall":
			continue
		var across := flat_aim().cross(UP)
		var top: Vector3 = q.at+UP*0.38
		Ink.line(out,top-across*0.21,top+across*0.21,0.083,CORE,0.79)
		for i: int in [-1,1]:
			var a := top+across*0.21*i
			Ink.line(out,a,a-UP*0.32,0.087,CORE,0.88)
			Ink.line(out,a-UP*0.32,a-UP*0.49,0.091,LILAC,1.31)
	for s: Dictionary in toes.values():
		if not is_instance_valid(s.p):
			continue
		var at: Vector3 = s.p.global_position
		for i: int in [-1,1]:
			var axis := flat_aim().cross(UP)*i*0.21
			Ink.line(out,at+axis,s.gate.at+axis+UP*0.26,0.036,LILAC,1.16)
			Ink.line(out,at+axis+UP*0.21,at+axis*0.62+UP*0.073,0.064,CORE,0.96)

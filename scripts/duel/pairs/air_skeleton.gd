extends "res://scripts/duel/pairs/hanging_lens.gd"
## The orb can park and fall as usual. A cold bone within reach buys
## a separate, breakable, weightless hunter. It can fly over an edge,
## but the dive requires real space above that particular head.
const Swimmer := preload("res://scripts/duel/pairs/bone_swimmer.gd")
const Brow := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Crawler := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
var swimmers := []
var clawed := {}
var born_n := 0


func start() -> void:
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)
	watch = null
	court.solid.contacted.connect(_struck_swimmer)


func release_look() -> Dictionary:
	return {"chunks":[Rib.Hands.IVORY,Swimmer.LILAC],"sparks":[Swimmer.GREEN],"light":Swimmer.LILAC,"n":11}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func _struck_swimmer(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or p.ward_hit or not hit.get("first",false):
		return
	var body := hit.get("collider") as Swimmer
	if body==null or body not in swimmers:
		return
	if p.school=="life":
		body.retire()
		note("dust")
		return
	var force := maxf(float(hit.get("J",0.0)),p.mass_kg*float(hit.get("speed",0.0)))
	body.hp -= force
	if body.hp<=0.0:
		body.retire()
		note("shattered")
	elif force>1.4 and p.school!="air":
		body.buffet((hit.get("dir",flat_aim()) as Vector3).normalized())


func _raise_at(at: Vector3,single := 0) -> bool:
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(source.torso):
		return false
	if retired or born_n>=2 or (born_n>0 and spec.form not in ["burst","wall","nova"]):
		return false
	if not Crawler.enough(self):
		note("full")
		return false
	var stock := Rib.Hands.nearest(self,at,float(cfg.stock_m),true)
	if stock.is_empty():
		note("bare",at)
		return false
	var p := stock.get("part") as VoxelPart
	if is_instance_valid(p):
		if not court.is_ancestor_of(p) or p.has_meta(&"carried_bone") or p.has_meta(&"ord_charged_remnant"):
			return false
		if spec.form=="imbue" and p.fighter==source:
			return false
		var has_bone := false
		for i: int in mini(p.alive.size(),p.bone.size()):
			if p.alive[i] and p.bone[i]:
				has_bone = true
				break
		if not has_bone:
			return false
	var actor := Swimmer.new()
	var spot := at+UP*(1.55 if spec.form in ["nova","rune"] else 0.95)
	if not actor.set_up(self,stock,spot,single):
		actor.free()
		note("no_room",at)
		return false
	swimmers.append(actor)
	born_n += 1
	cue("bone_click",stock.at)
	note("swimmer",actor.get_instance_id())
	return true


func _open(q: Dictionary) -> void:
	if spec.form=="rune":
		var pt: Vector3 = q.at+UP*1.26
		if sees(q.at+UP*0.11,pt):
			_gate(pt,pt,flat_aim(),float(q.r),"park",q.k)
			note("landed",q.at)
	else:
		super(q)
	if spec.form in ["wall","raise","rune"] and not gates.is_empty():
		_raise_at(q.at+UP*0.31)


func _park(q: Dictionary) -> void:
	super(q)
	if q.mode=="park" and q.get("single",0)==0:
		_raise_at(q.at)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float,_frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,d,at,"levitation"):
		return false
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
	var h := blow(f,p,at,d,maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.impact)*k),"levitation")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(spec.power*k),0.61,1.0))
	_watch_section(h,f,p,cells,{"at":h.point,"d":d,"k":k})
	return true


func _lens_reply(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	var flat := d.slide(UP).normalized()
	var speed := float(cfg.push_mps)*sqrt(k)/maxf(0.1,Tuning.f("knockback.gain_hit"))
	pay_off_at(f,flat if not flat.is_zero_approx() else flat_aim(),speed,Rib.print_of(),"levitation",p,at)
	var id := f.get_instance_id()
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
		_raise_at(source.torso.global_position,id)
	else:
		_raise_at(at)
	_flash(at,d,1.0)


func claw(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,tiny: bool) -> void:
	if not eligible(f) or clawed.has(f.get_instance_id()) or p!=Brow.brow(f) or warded(f,d,at,"necromancy"):
		return
	clawed[f.get_instance_id()] = true
	var h := blow(f,p,at,d,budget*float(cfg.paw_k)*(0.71 if tiny else 1.0),"necromancy","blunt")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*0.53)
	var axis := d.slide(UP).normalized()
	pay_off(f,axis if not axis.is_zero_approx() else flat_aim(),0.94,Rib.print_of(),"necromancy")
	note("claw",p)
	cue("bone_click",at)


func _lane(dt: float) -> void:
	super(dt)
	if not jet.is_empty() and not gates.is_empty() and born_n==0 and not told.has("ward"):
		_raise_at(gates[0].at)


func upkeep(dt: float) -> void:
	super(dt)
	for actor: Swimmer in swimmers.duplicate():
		if not is_instance_valid(actor):
			swimmers.erase(actor)
		else:
			actor.step(dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="gravity":
		super(school,at,r,energy,from)
	if school!="life":
		return
	for actor: Swimmer in swimmers.duplicate():
		if actor.global_position.distance_to(at)<=r+actor.shell.radius and actor.clear(at,actor.global_position):
			actor.retire()
			note("dust",at)


func gust(at: Vector3,r: float) -> void:
	for actor: Swimmer in swimmers:
		if actor.global_position.distance_to(at)>r+actor.shell.radius or not actor.clear(at,actor.global_position):
			continue
		var away := at.direction_to(actor.global_position)
		actor.buffet(away if not away.is_zero_approx() else flat_aim())


func extra() -> bool:
	return super() or not swimmers.is_empty()


func _dismiss() -> void:
	for actor: Swimmer in swimmers.duplicate():
		if is_instance_valid(actor):
			actor.retire()
	swimmers.clear()


func stop_all() -> void:
	_dismiss()
	super()


func _exit_tree() -> void:
	_dismiss()
	super()


func _orb(out: Array,at: Vector3,r: float) -> void:
	var side := flat_aim().cross(UP)
	var axis := flat_aim()
	for j in 3:
		var x := side.rotated(UP,j*PI/3.0)
		for i in 20:
			var a := TAU*i/20.0
			var pt := at+(x*cos(a)+UP*sin(a))*r
			out.append(VoxelShape.cube(pt,r*0.256,Swimmer.LILAC,0.39))
	for i in 7:
		var point := at+UP*((i-3)*0.116*r)+axis*sin(i*1.17)*0.059
		out.append(VoxelShape.cube(point,r*0.267,Swimmer.GREEN,0.55))


func paint(out: Array) -> void:
	for q: Dictionary in gates:
		var a: Vector3 = q.at
		var r := minf(0.52,float(q.r)*0.68)
		_orb(out,a,r)
		if spec.form=="wall":
			for sign_: float in [-1.0,1.0]:
				var axis := flat_aim().cross(UP)*sign_
				var root := a+axis*r*0.71
				var end := root+axis*0.249-UP*0.57
				Rib.bone(out,root,end,0.074,Swimmer.GREEN)
				Rib.Hands.hand(out,end,-UP,flat_aim(),0.58,0.64,sign_)
	for q: Dictionary in marks+([] if trap.is_empty() else [trap]):
		_orb(out,q.at+UP*0.19,0.161)
	for actor: Swimmer in swimmers:
		if is_instance_valid(actor):
			actor.paint(out)


func glows() -> Array:
	var out := []
	if not quiet:
		for q: Dictionary in gates:
			out.append({"at":q.at,"c":Swimmer.LILAC,"r":1.81,"e":0.44})
			if out.size()>=2:
				break
	return out

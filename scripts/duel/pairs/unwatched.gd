extends "res://scripts/duel/pairs/pair_forms.gd"
## A watching opponent pins a physical stool in place, right up to its last dash.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Walker := preload("res://scripts/duel/pairs/glancing_prop.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const BRASS := Color("ffb164")
const PINK := Color("f479ce")
var pile := false
var boards := {}
var walkers := []
var reply := {}
var awake := false
var chair_ray: Dictionary = {}


func start() -> void:
	court.hits.landed.connect(_board_result)
	super()


func release_look() -> Dictionary:
	return {"chunks":[BRASS,Color("774d4c")],"sparks":[PINK],"light":PINK,"n":9}


func _summon(f: Fighter) -> bool:
	if not Garden.opponent(self,f):
		return false
	var tool := Walker.new()
	if not tool.bind(self,f,true):
		tool.free()
		if not told.has("full"):
			note("empty")
		return false
	walkers.append(tool)
	note("quarry",f.get_instance_id())
	return true


func _send(around: bool,many: bool,nearby: bool) -> void:
	if retired or awake:
		return
	awake = true
	var at := source.torso.global_position
	var best := INF
	var chosen: Fighter
	for f: Fighter in others():
		if not Garden.opponent(self,f) or not sees(at,f.torso.global_position):
			continue
		var delta := f.torso.global_position-at
		var gap := delta.length()
		if gap>float(cfg.close_m if nearby else cfg.seek_m):
			continue
		var offset := delta.slide(UP).normalized().dot(flat_aim())
		if not around and offset<0.38:
			continue
		var value := gap if around or nearby else gap*(1.0-offset)+f.torso.global_position.distance_to(ev.lock_point)
		if value<best:
			chosen = f
			best = value
	if not is_instance_valid(chosen) or not _summon(chosen) or not many:
		return
	for f: Fighter in others():
		if f!=chosen and Garden.opponent(self,f) and sees(at,f.torso.global_position):
			var d := f.torso.global_position-at
			if d.length()<=float(cfg.close_m if nearby else cfg.seek_m) and (around or d.slide(UP).normalized().dot(flat_aim())>0.38):
				_summon(f)
				return
	if spec.form=="wall":
		_summon(chosen)


func bolt() -> void:
	_send(false,false,false)


func burst() -> void:
	_send(true,false,true)


func nova() -> void:
	_send(true,true,true)


func wall() -> void:
	_send(false,true,false)


func raise() -> void:
	_send(true,false,false)


func rune() -> void:
	var here := spot_ahead()
	if here.is_finite():
		set_trap(here,float(cfg.trap_m))


func imbue() -> void:
	set_coat(_shed)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or not is_instance_valid(p):
		return
	coat = 0.0
	reply = coat_hit(h,p.global_position)
	note("shed")


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	if held>=0.0:
		var aim := stream(dt)
		chair_ray = {} if aim.is_empty() else {"a":aim.from,"b":aim.to,"hit":aim.hit}
		var hit: Fighter = aim.get("hit",{}).get("fighter")
		if not awake and is_instance_valid(hit) and Garden.opponent(self,hit):
			awake = true
			_summon(hit)
	if not trap.is_empty() and age>=trap.arm:
		for f: Fighter in others():
			if Garden.opponent(self,f) and not f.in_air() and flat_gap(f,trap.at)<=float(trap.r) and sees(trap.at+UP*0.15,f.torso.global_position):
				trap.clear()
				note("sprung",f)
				_summon(f)
				break
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var holder: Node = source.grabbed_by
		var aggressor: Fighter = holder.f if holder is Wizard else holder as Fighter
		if Garden.opponent(self,aggressor):
			reply = coat_grab(aggressor,source.torso.global_position)
			coat = 0.0
			note("shed")
	if not reply.is_empty():
		for f: Fighter in others():
			if coat_from(f,reply) and Garden.opponent(self,f) and flat_gap(f,feet_point())<=float(cfg.coat_m):
				_summon(f)
				break
		reply.clear()
	_review_boards()
	_advance_stools(dt)


# The timber hit may be cancelled after its hull is stopped. Preserve
# the current pilot across a theft, and wait for the matching event.
const Arrival := preload("res://scripts/duel/pairs/forge_contact.gd")
var board_wait := {}
var slipper_fx := []


# Room arrivals recheck the real opponent when the queue drains.
# A stolen chair still has to pass the pilot and origin receipt below.
func eligible(f: Fighter) -> bool:
	return Garden.opponent(self,f)


func _board_result(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not board_wait.has(h):
		return
	var row: Dictionary = board_wait[h]
	if row.story:
		return
	board_wait.erase(h)
	if row.f!=f or row.p!=p or res.is_empty() or res.get("blocked",false) or res.get("clot",false) or res.get("stopped",false) or res.get("cocoon",false) or res.get("stone",false) or res.get("deflected",false):
		return
	if f is Creature and (f as Creature).visual.cell_count()>=int(row.cells):
		return
	_board_paid(row)


func _review_boards() -> void:
	for h: HitEvent in board_wait.keys():
		var row: Dictionary = board_wait[h]
		if age>=float(row.until) or not is_instance_valid(row.f) or not is_instance_valid(row.p):
			board_wait.erase(h)
		elif row.story:
			var receipt: Dictionary = h.get_meta(&"forge_arrival",{})
			var status := int(receipt.get("status",0))
			if status==0:
				continue
			board_wait.erase(h)
			if status==1 and receipt.get("target")==row.f.get_instance_id() and receipt.get("trial")==trial_id and row.f.visual.cell_count()<int(row.cells):
				_board_paid(row)
	while not slipper_fx.is_empty() and age-float(slipper_fx[0].born)>0.39:
		slipper_fx.pop_front()


func _board_paid(row: Dictionary) -> void:
	if retired or age>=float(row.until) or not is_instance_valid(row.pilot) or not is_instance_valid(row.f) or not is_instance_valid(row.p):
		return
	var f: Fighter = row.f
	var p: VoxelPart = row.p
	var h: HitEvent = row.h
	var id := f.get_instance_id()
	if boards.has(id) or not row.pilot.alive or not f.alive or p.fighter!=f or p.severed or p.missing or p.stone or not Garden.still_opposed(row.pilot,f):
		return
	if h.caster_id!=row.pilot.slot or h.get_meta(&"origin_piece",0)!=row.piece or h.part!=String(p.part_name) or h.momentum()<=0.0:
		return
	boards[id] = true
	var axis: Vector3 = row.axis
	var across := axis.cross(UP)
	var side := signf((f.torso.global_position-h.point).dot(across))
	if is_zero_approx(side):
		side = 1.0
	# A frontal stool scoops up. The sneaking stool kicks across the
	# contacted side. Both rotate the original shove, never add a stun.
	var shove := (axis+across*side*0.94).normalized() if row.stalk else (axis+UP*0.74).normalized()
	var speed := minf(float(cfg.push_mps)*float(row.factor),float(home.room.limits().dv_mps))
	if row.stalk:
		pay_off_at(f,shove,speed,{"kind":"plaster","colors":[Color("ec9b59"),Color("ff8bc7")],"size":0.051,"fill":0.37,"climb_s":0.13,"burn_s":0.13,"linger_s":0.3,"top":0.84},"animation",p,h.point)
	else:
		var mass := Knockback.body_mass(f)
		if f is Creature:
			mass = minf(mass,Knockback.body_mass(row.pilot))*maxf(0.2,float(home.room.yields(f)))
		Knockback.push_only(f,speed*mass,shove,h.point,"animation",false,p)
	note("board",row.piece)
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	var cue_at := h.point
	note("chair_landed",{"piece":row.piece,"pilot":row.pilot.slot,"limb":h.part,"at":cue_at,"axis":axis,"shove":shove,"stalk":row.stalk})
	cue("rock_knock",cue_at)
	if not (is_instance_valid(court.hud) and court.hud.reduce_motion):
		slipper_fx.append({"at":cue_at,"axis":axis,"born":age,"shove":shove,"stalk":row.stalk})


func _paint_slippers(out: Array) -> void:
	if is_instance_valid(court.hud) and court.hud.reduce_motion:
		return
	for row: Dictionary in slipper_fx:
		var dt := age-float(row.born)
		var axis: Vector3 = row.axis
		var across := axis.cross(UP)
		for sign_: float in [-1.0,1.0]:
			var at: Vector3 = row.at-axis*dt*0.96+across*sign_*(0.07+dt*1.28)
			at += UP*dt*(3.65-8.9*dt)
			var toe := at+axis.rotated(across,dt*14.0*sign_)*0.23
			Ink.line(out,at,toe,0.11,Color("ae5830"),0.31)
			out.append(VoxelShape.cube(toe,0.14,Color("ffe999"),0.69))


func smash(body: Walker,f: Fighter,p: VoxelPart,at: Vector3) -> bool:
	if retired or not is_instance_valid(body.pilot) or not body._enemy(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	var ratio := Tuning.f("combo.payload_share") if not body.stalking else 1.0
	var j := budget*float(cfg.fight_k)*ratio*body.weight
	var cells: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := blow(f,p,at,body.axis,j,"animation")
	if h==null:
		return false
	var momentum := h.momentum()
	h.caster_id = body.pilot.slot
	h.mass_kg = maxf(0.09,body.kg)
	h.velocity = body.axis*momentum/h.mass_kg
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"origin_piece",body.origin_id)
	eats(h,float(cfg.pit_m)*sqrt(ratio*body.weight))
	var row := Arrival.ticket(self,h,f,p)
	row.merge({"pilot":body.pilot,"piece":body.origin_id,"axis":body.axis,"stalk":body.stalking,
		"factor":ratio*body.weight,"cells":cells})
	board_wait[h] = row
	return true


func _advance_stools(dt: float) -> void:
	for tool: Variant in walkers.duplicate():
		if not is_instance_valid(tool) or tool.dead:
			walkers.erase(tool)
		else:
			tool.step(dt)


func _drop_stools() -> void:
	for tool: Variant in walkers:
		if is_instance_valid(tool):
			tool.retire()
	walkers.clear()


func lit_segment(a: Vector3,b: Vector3,r: float,_skin: Fighter=null) -> void:
	if retired:
		return
	for tool: Variant in walkers:
		if not is_instance_valid(tool) or tool.dead:
			continue
		var at: Vector3 = tool.global_position
		var p := Geometry3D.get_closest_point_to_segment(at,a,b) if not a.is_equal_approx(b) else a
		if at.distance_to(p)<r+0.36 and tool._clear(p):
			tool.unmask()


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r)


func busy() -> bool:
	return not board_wait.is_empty() or not slipper_fx.is_empty() or not walkers.is_empty() or not reply.is_empty()


func retire() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_board_result):
		court.hits.landed.disconnect(_board_result)
	board_wait.clear()
	slipper_fx.clear()
	_drop_stools()
	trap.clear()
	reply.clear()
	held = -1.0
	coat = 0.0
	super()


func paint(out: Array) -> void:
	if held>=0.0 and not retired and not chair_ray.is_empty():
		var start: Vector3 = chair_ray.a
		var stop: Vector3 = chair_ray.b
		var rail := start.direction_to(stop).cross(UP).normalized()*0.065
		Ink.line(out,start,stop,0.093,BRASS,0.89)
		for i in 6:
			var end := start.lerp(stop,(float(i)+0.5)/6.0)
			Ink.line(out,end-rail,end+rail,0.068,PINK,0.94)
	_paint_slippers(out)
	for tool: Variant in walkers:
		if is_instance_valid(tool):
			tool.paint(out,age)
	if not trap.is_empty():
		for sign_: float in [-1.0,1.0]:
			var heel: Vector3 = trap.at+UP*0.056+flat_aim().cross(UP)*0.17*sign_
			Ink.line(out,heel,heel+flat_aim()*0.31,0.13,BRASS,0.56)
			for n in 3:
				out.append(VoxelShape.cube(heel+flat_aim()*0.46+flat_aim().cross(UP)*(n-1)*0.107,0.079,PINK,0.78))

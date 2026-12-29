extends "res://scripts/duel/pairs/loom_wisp.gd"
## The real strike is held. No second blow at timeout. The visual nib
## recoils with its arm. Stored stroke samples and mouse deltas never move.
const TAG := &"dark_time_sleeve"
const GOLD := Color("ffc569")
const GILT := Color("fff0ad")
var sleeves := {}
var seen := {}
var snaps := []
var _spending := -1


func busy() -> bool:
	return super() or not sleeves.is_empty() or not snaps.is_empty()


func bolt() -> void:
	var p := throw_body("shadow",budget,_arrived.bind(1.0),_hour,ev.tip,ev.aim_dir,by_size("wisp_mps"))
	if p!=null:
		Wisp.launch(self,p)


func _hour(t: float,_speed: float) -> Array:
	var out := []
	var s := 0.0 if _quiet else 4.2*t
	for i in 13:
		var h := (i-6)*0.039
		var side := Vector3(cos(s),0,sin(s))*(0.023+absf(h)*0.62)
		for k: float in [-1.0,1.0]:
			var p := side*k+UP*h
			out.append(VoxelShape.cube(p,0.103,Night.INK[1],0.0))
			if look.haze:
				out.append(VoxelShape.cube(p+Vector3.BACK*0.13,0.057,Night.INK[3],0.0))
		out.append(VoxelShape.cube(UP*h,0.056,GILT if look.bright or i%4==0 else GOLD,0.0))
	return out


func plume(q: Dictionary) -> void:
	if q.kind in ["nova","burst","touch","floor"]:
		q.end = age+float(cfg.body_s)


func _arm(f: Fighter,p: VoxelPart) -> VoxelPart:
	if not f is Creature:
		var cs: Caster = home.room.hand(f.slot)
		if is_instance_valid(cs) and is_instance_valid(cs.wizard) and cs.wizard.f==f:
			var side := cs.wizard.wand_side()
			if f.arm.has(side):
				var arm: VoxelPart = f.arm[side].fore
				if is_instance_valid(arm) and not arm.missing and not arm.severed:
					return arm
	return p if is_instance_valid(p) and not p.severed and not p.missing else null


func touch_body(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float) -> void:
	if retired or not targetable(f) or not is_instance_valid(p) or p.missing or p.severed:
		return
	var id := f.get_instance_id()
	if _spending==id:
		super(f,p,at,way,k)
		return
	if seen.has(id):
		return
	seen[id] = true
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if f.has_meta(TAG) or warded(f,d,at,"shadow"):
		return
	var wrist := _arm(f,p)
	if not is_instance_valid(wrist):
		return
	var q := {"f":f,"id":id,"p":wrist,"dir":d,"k":k,"born":age,"due":age+Tuning.f("combo.held_strike.max_s"),
		"input":null,"trigger":Callable(),"trace":null,"pulled":false}
	if not f is Creature:
		var cs: Caster = home.room.hand(f.slot)
		if is_instance_valid(cs) and is_instance_valid(cs.input) and is_instance_valid(cs.input.wizard) and cs.input.wizard.f==f:
			q.input = cs.input
			q.trigger = _written.bind(id)
			cs.input.stroke_started.connect(q.trigger)
	sleeves[id] = q
	f.set_meta(TAG,get_instance_id())
	note("waiting",id)


func _written(_hand: int,_at: Vector3,id: int) -> void:
	if not sleeves.has(id) or retired:
		return
	var q: Dictionary = sleeves[id]
	if q.pulled or not is_instance_valid(q.input) or not q.input.drawing:
		return
	q.pulled = true
	q.trace = q.input.trace
	# Queue for the physics step so that a signal in input dispatch
	# cannot modify that dispatch or re-enter the hit queue.
	note("new_stroke",id)


func _forget(q: Dictionary) -> void:
	if is_instance_valid(q.input) and q.input.stroke_started.is_connected(q.trigger):
		q.input.stroke_started.disconnect(q.trigger)
	if is_instance_valid(q.f) and q.f.get_meta(TAG,-1)==get_instance_id():
		q.f.remove_meta(TAG)
	sleeves.erase(q.id)


func _fire(q: Dictionary) -> void:
	_forget(q)
	var f: Fighter = q.f
	if not targetable(f) or not is_instance_valid(q.p) or q.p.severed or q.p.missing:
		note("evaded",q.id)
		return
	var p := _arm(f,q.p)
	if not is_instance_valid(p):
		return
	var at := p.global_position
	_spending = f.get_instance_id()
	touch_body(f,p,at,q.dir,q.k)
	_spending = -1
	if not struck.has(q.id):
		return
	if spec.form=="imbue":
		note("returned",q.id)
	if q.pulled and not _quiet and is_instance_valid(q.trace) and is_instance_valid(q.input) and q.input.trace==q.trace:
		var px := Tuning.f("combo.held_strike.jolt_px")
		q.trace.set_meta(&"ord_waited_jolt",{"px":px,"left":float(cfg.snap_s),"span":float(cfg.snap_s)})
		note("jolt",px)
	snaps.append({"at":at,"born":age})
	note("written" if q.pulled else "timeout",q.id)
	cue("hand_close",at)


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in sleeves.values():
		if not is_instance_valid(source) or not source.alive or not is_instance_valid(q.f) or not q.f.alive or q.f.get_meta(TAG,-1)!=get_instance_id() or not is_instance_valid(q.p) or q.p.severed or q.p.missing:
			_forget(q)
		elif q.has("input") and q.input!=null and (not is_instance_valid(q.input) or not is_instance_valid(q.input.wizard) or q.input.wizard.f!=q.f):
			_forget(q)
		elif q.pulled or age>=float(q.due):
			_fire(q)
	for e: Dictionary in snaps.duplicate():
		if age-float(e.born)>=float(cfg.snap_s):
			snaps.erase(e)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if not retired and school=="chaos":
		for q: Dictionary in sleeves.values():
			if is_instance_valid(q.f) and is_instance_valid(q.p) and brushes(q.f,at,r)!=null and sees(at,q.p.global_position):
				_forget(q)
				note("undone",q.id)


func retire() -> void:
	for q: Dictionary in sleeves.values():
		_forget(q)
	snaps.clear()
	super()


func _exit_tree() -> void:
	for q: Dictionary in sleeves.values():
		_forget(q)
	super()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in mounts:
		var at: Vector3 = q.at
		var r := 0.49 if q.kind=="wall" else 0.28
		if q.kind=="raise":
			r = 0.82
		var rise_k := 1.0 if age>=float(q.armed) else 0.4
		for side: float in [-1,1]:
			var tip := at+(flat_aim().cross(UP)*side*0.62+UP*rise_k)*r
			var base := at+(-flat_aim().cross(UP)*side*0.62-UP*rise_k)*r
			Night.LINE.line(out,tip,base,0.105,Night.INK[1],0.0)
			Night.LINE.line(out,tip+UP*0.052,at+UP*(rise_k*r),0.049,GOLD,0.47)
	for q: Dictionary in sleeves.values():
		if not is_instance_valid(q.p):
			continue
		var mid: Vector3 = q.p.global_position
		var right := flat_aim().cross(UP)
		var t := clampf((age-float(q.born))/(float(q.due)-float(q.born)),0.0,1.0)
		for i in 13:
			var a := TAU*i/13.0
			var axis := right*cos(a)+UP*sin(a)
			var color := GOLD if i/13.0>=t else Night.INK[1]
			out.append(VoxelShape.cube(mid+axis*0.234,0.057,color,0.47))
		Night.LINE.line(out,mid,mid+(right*sin(t*TAU)+UP*cos(t*TAU))*0.213,0.041,GILT,0.71)
	for q: Dictionary in snaps:
		var t := (age-float(q.born))/float(cfg.snap_s)
		for i in 8:
			var axis := (UP+Vector3.RIGHT.rotated(UP,i*TAU/8.0)).normalized()
			Night.LINE.line(out,q.at+axis*t*0.41,q.at+axis*t*0.41+axis*0.22,0.061,GILT,0.92)

extends "res://scripts/duel/pairs/loom_wisp.gd"
## One physical wisp, one mark per foe. The next hard contact can
## knock the mark clean off before the caster gets a flame to it.
const Coal := preload("res://scripts/duel/pairs/charcoal_piece.gd")
const Wand := preload("res://scripts/duel/pairs/wand_fastener.gd")
const Print := preload("res://scripts/duel/pairs/charcoal_tread.gd")
var coals := []
var stamps := []
var prints := []
var grips := []
var scan_at := 0.0


func start() -> void:
	court.hits.landed.connect(_tap)
	super()


func bolt() -> void:
	var p := throw_body("shadow",budget,_arrived.bind(1.0),Print.spiral.bind(look,_quiet),ev.tip,ev.aim_dir,by_size("wisp_mps"))
	if p!=null:
		Wisp.launch(self,p)


func stepped(f: Fighter,at: Vector3) -> void:
	var p := leg(f)
	if is_instance_valid(p) and sees(at+UP*0.066,p.global_position):
		touch_body(f,p,p.global_position,at.direction_to(p.global_position),0.91)


func _rider(f: Fighter,p: VoxelPart,h: HitEvent,_at: Vector3,_k: float) -> void:
	var cell := Coal.Forge.pick(f,p,h.point,float(cfg.plate_m)*f.S,false)
	stamps.append({"f":f,"p":p,"lp":p.to_local(h.point),"cell":cell,"due":age+0.038})
	note("contact",p)


func _tap(h: HitEvent,f: Fighter,p: VoxelPart,_res: Dictionary) -> void:
	Coal.hit(self,h,f,p)


func _track(q: Dictionary) -> void:
	var f: Fighter = q.f
	if f.in_air() or not is_instance_valid(f.torso):
		return
	var soles := RuneTrap.feet_of(f) if not f is Creature else []
	if f is Creature:
		var pad := Growth.lowest(f)
		if is_instance_valid(pad):
			soles.append(pad.global_position-UP*pad.half_ext.y)
	for i: int in soles.size():
		var foot: Vector3 = soles[i]
		if q.last.has(i) and foot.distance_to(q.last[i]) < 0.4:
			continue
		var floor_at := ground(foot+UP*0.051,0.31)
		if not floor_at.is_finite() or absf(foot.y-floor_at.y) > 0.26:
			continue
		q.last[i] = floor_at
		var d := f.torso.linear_velocity.slide(UP).normalized()
		if d.is_zero_approx():
			d = Vector3.FORWARD.rotated(UP,f.yaw)
		prints.append({"at":floor_at,"dir":d,"end":age+float(cfg.print_s),"side":i})
		if prints.size()>20:
			prints.pop_front()
		note("print",floor_at)


func _grip(q: Dictionary) -> void:
	var w := Wand.wizard_of(self,q.f)
	if not is_instance_valid(w) or not is_instance_valid(w.held_wand()):
		return
	var p: VoxelPart = q.f.arm[w.wand_side()].fore
	if not is_instance_valid(p) or p.severed or p.missing:
		return
	for s: Dictionary in grips:
		if s.wand==w.held_wand() and s.p==p:
			s.end = age+float(cfg.print_s)
			return
	grips.append({"p":p,"w":w,"side":w.wand_side(),"wand":w.held_wand(),"end":age+float(cfg.print_s)})
	note("grip",p)


func _upkeep(q: Dictionary) -> void:
	if q.kind not in ["floor","wall","raise"] or age<float(q.armed) or not q.has("hot"):
		return
	for item: Array in near(q.at,minf(float(q.r),1.37)):
		var f: Fighter = item[0]
		if not targetable(f):
			continue
		var p: VoxelPart = item[2]
		touch_body(f,p,p.global_position,flat_aim(),0.68)


func work(dt: float) -> void:
	if retired:
		return
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		snag_grab(source.grabbed_by.f,source.torso.global_position)
	super(dt)
	for s: Dictionary in stamps.duplicate():
		if age>=float(s.due):
			stamps.erase(s)
			if is_instance_valid(s.p):
				Coal.bind_piece(self,s.f,s.p,s.p.to_global(s.lp),false,s.cell)
	Coal.tick(self)
	if age<scan_at:
		return
	scan_at = age+0.064
	for q: Dictionary in coals:
		_track(q)
		_grip(q)
	while not prints.is_empty() and age>=float(prints.front().end):
		prints.pop_front()
	for s: Dictionary in grips.duplicate():
		if age>=float(s.end) or not Print.held(s):
			grips.erase(s)


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in coals:
		if Coal.near_piece(self,q,at,r):
			Coal.ember(self,q)
	for q: Dictionary in mounts:
		if q.kind in ["wall","raise","floor"] and q.alive and not q.has("hot") and q.at.distance_to(at)<=r+0.87 and sees(q.at,at):
			q["hot"] = true
			q.end = minf(float(q.end),age+0.96)
			note("brazier",q.at)


func shatter(at: Vector3,r: float) -> void:
	for q: Dictionary in mounts:
		if q.alive and q.kind in ["wall","raise"] and q.at.distance_to(at)<=r+0.67 and sees(q.at,at):
			q.alive = false
			note("broken",q.at)


func unmake(at: Vector3,r: float) -> void:
	if retired:
		return
	Coal.revert(self,at,r)
	for s: Dictionary in stamps.duplicate():
		if is_instance_valid(s.p) and s.p.to_global(s.lp).distance_to(at)<=r+0.25:
			stamps.erase(s)
			note("undone",at)
	for q: Dictionary in mounts:
		if q.at.distance_to(at)<=r+0.62 and sees(q.at,at):
			q.alive = false
			note("undone",at)


func busy() -> bool:
	return super() or not coals.is_empty() or not stamps.is_empty() or not prints.is_empty() or not grips.is_empty()


func retire() -> void:
	if retired:
		return
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_tap):
		court.hits.landed.disconnect(_tap)
	Coal.clear(self)
	stamps.clear()
	prints.clear()
	grips.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	super(out)
	Coal.paint(self,out)
	Print.draw(self,out,_quiet)

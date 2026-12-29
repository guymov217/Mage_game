extends "res://scripts/duel/pairs/bone_pageant.gd"
## One swept bone, three silent traces. On landing, each other fresh
## grave may pay an image only. It never spends or reserves that grave.
class Shade extends Node3D:
	var face := Vector3.FORWARD
	var growth := 0.0
	var stride := 0.0
	var from_bone := Vector3.ZERO
	var breath := 0.0
	var fist := 0.0
	var curl := 0.0
	var air := false
	var end := 0.0
	var born := 0.0
	var grave := {}
	var slot := -1


var shades := []
var silhouettes := []
var flights := []
var lifted := false
var last_click := 0.0


func start() -> void:
	super()
	note("fronts",4)


func bolt() -> void:
	_send(ev.aim_dir,1.0)
	for index in 3:
		var d := (ev.aim_dir+_fan(index,0.078)).normalized()
		flights.append({"at":ev.tip,"d":d,"end":age+float(cfg.flight_s)})


func _fan(i: int,r: float) -> Vector3:
	var side := flat_aim().cross(UP)
	return (side*cos(i*TAU/3.0)+UP*sin(i*TAU/3.0))*r


func _picture(_t: float,_v: float,_lens: Dictionary) -> Array:
	var out := []
	_dart(out,Vector3.ZERO,Vector3.FORWARD)
	return out


func _dart(out: Array,a: Vector3,d: Vector3) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	Anatomy.bone(out,a-d*0.37,a+d*0.46,0.11)
	var fletching := out.size()
	for sign_: float in [-1.0,1.0]:
		Anatomy.bone(out,a+d*0.24,a+side*0.16*sign_,0.084,HUSH)
		out.append(VoxelShape.cube(a+side*0.16*sign_,0.103,HUSH,0.61))
	# Violet barbs separate the four bright shafts. Apply the same
	# material to every lane so the true bone stays indistinguishable.
	if spec.form=="beam":
		for index in range(fletching,out.size()):
			out[index][2] = HUSH
			out[index][3] = 0.14


func _decals(at: Vector3) -> void:
	var d := flat_aim()
	for i in 3:
		var offset := d.rotated(UP,TAU*(i+0.5)/3.0)*float(cfg.spread_m)
		if spec.form=="wall":
			offset = d.cross(UP)*float(cfg.spread_m)*[-1.0,1.0,2.0][i]
		var foot := ground(at+offset)
		if foot.is_finite() and sees(at+UP*0.56,foot+UP*0.56):
			silhouettes.append(foot)


var burst_origin := Vector3.ZERO


func burst() -> void:
	var spot := feet_point()
	burst_origin = spot
	_point(spot,float(cfg.burst_m),0.86,0.09)
	_decals(spot+flat_aim()*1.43)


func wall() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.67):
		_point(at,float(cfg.wall_m),0.81,float(cfg.arm_s))
		_decals(at)


func nova() -> void:
	super()
	_decals(feet_point())


func raise() -> void:
	super()
	if not marks.is_empty():
		_decals(marks[0].at)


func rune() -> void:
	super()
	if not trap.is_empty():
		_decals(trap.at)


func imbue() -> void:
	super()
	_tease(feet_point())


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,frac: float,_frozen: bool) -> bool:
	if not _live_foe(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return false
	if spec.form=="burst":
		# The fan expands from the same foot point as the field.
		# A reaching wand may already be past the nearer face.
		var ahead := (at-burst_origin).slide(UP)
		if not ahead.is_zero_approx() and ahead.angle_to(flat_aim())>deg_to_rad(float(cfg.fan_deg)):
			return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,d,at,"illusion"):
		return false
	var energy := maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.impact)*frac)
	var h := blow(f,p,at,d,energy,"illusion")
	if h==null:
		return false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(spec.power*frac),0.54,1.0))
	var axis := d.slide(UP).normalized()
	var push := minf(Tuning.f("combo.max_push"),float(cfg.push_mps)*sqrt(frac))
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id<=0 else 0
	_watch_section(h,f,p,cells,{"at":h.point,"flat":flat_aim() if axis.is_zero_approx() else axis,"k":frac,"push":push})
	return true


func _arrange(body: Guard) -> void:
	body.hp = Tuning.f("necromancy.skeleton_J")*Tuning.f("combo.payload_share")
	_tease(body.global_position)


func setup_site(q: Dictionary) -> void:
	if spec.form=="burst":
		q.end = age+0.17
		if not told.has("ward"):
			rouse(q.at)
			_tease(q.at)
	else:
		super(q)


func _new_shade(at: Vector3,stock: Dictionary,origin: Vector3,index: int) -> void:
	if not at.is_finite() or Fingers.buried(self,at):
		return
	var foot := ground(at)
	if not foot.is_finite() or not sees(origin+UP*0.51,foot+UP*0.82) or not sees(foot+UP*0.11,foot+UP*1.53):
		return
	for other: Shade in shades:
		if foot.distance_to(other.global_position)<float(cfg.pile_m):
			return
	var actor := Shade.new()
	actor.born = age
	actor.end = age+float(cfg.echo_s)
	actor.face = flat_aim()
	actor.from_bone = at
	actor.grave = stock
	actor.slot = index
	add_child(actor)
	actor.global_position = foot
	shades.append(actor)
	note("cemetery" if index<0 else "false_launch",actor.get_instance_id())


func _tease(at: Vector3) -> void:
	if lifted or not showing or not at.is_finite() or Reveal.marked(source):
		return
	lifted = true
	var origin := ground(at)
	if not origin.is_finite():
		origin = at
	var radius := Tuning.f("combo.illusion_necro.radius_m")
	var candidates := []
	if spec.form!="imbue":
		for loose: SolidPieces.Piece in court.solid.pieces:
			if loose.cls=="bone" and loose.pos.distance_to(origin)<=radius:
				candidates.append({"piece":loose,"part":null})
		var bodies := Growth.bodies()
		var director := court.get_node_or_null("CreatureDirector") as CreatureDirector
		if director!=null:
			for fallen: Creature in director.fallen:
				if is_instance_valid(fallen) and not bodies.has(fallen):
					bodies.append(fallen)
		for f: Fighter in bodies:
			for p: VoxelPart in f.parts:
				if not is_instance_valid(p) or not court.is_ancestor_of(p) or not (p.severed or (not f.alive and p==f.torso)):
					continue
				if Fingers.has_bone(p):
					candidates.append({"piece":null,"part":p})
	for stock: Dictionary in candidates:
		var pt := Fingers.position(stock)
		if pt.is_finite() and pt.distance_to(origin)<=radius:
			_new_shade(pt,stock,origin,-1)
	for i in 3:
		var offset := flat_aim().rotated(UP,(i+0.54)*TAU/3.0)*float(cfg.spread_m)
		var foot: Vector3 = silhouettes[i] if i<silhouettes.size() else origin+offset
		_new_shade(foot,{},origin,i)
	if not shades.is_empty():
		_offer()
	note("phantoms",shades.size())


func _false_target(origin: Vector3) -> Vector3:
	var result := Vector3.INF
	var nearest := INF
	for a: Shade in shades:
		if a.growth<0.61:
			continue
		var pt := a.global_position+UP*1.043
		if origin.distance_to(pt)<nearest and sees(origin,pt):
			result = pt
			nearest = origin.distance_to(pt)
	return result


func _fade(a: Shade,reason: String) -> void:
	if not is_instance_valid(a) or a not in shades:
		return
	shades.erase(a)
	if not retired:
		splash(a.global_position+UP*0.64,-a.face,9,1.92,0.073,[Fingers.IVORY,HUSH],0.21)
		note(reason,a.get_instance_id())
	a.queue_free()
	if shades.is_empty():
		_withdraw()


func _visible_grave(stock: Dictionary) -> bool:
	if stock.is_empty():
		return true
	var chip: SolidPieces.Piece = stock.get("piece")
	if chip!=null and chip not in court.solid.pieces:
		return false
	var part := stock.get("part") as VoxelPart
	if is_instance_valid(part) and not court.is_ancestor_of(part):
		return false
	var pt := Fingers.position(stock)
	return pt.is_finite() and not Fingers.buried(self,pt)


func _shuffle(a: Shade,dt: float) -> void:
	var feet := a.global_position
	if age>=a.end or Fingers.buried(self,feet) or not _visible_grave(a.grave):
		_fade(a,"expired")
		return
	a.growth = clampf((age-a.born)/float(cfg.rise_s),0.06,1.0)
	var chest := feet+UP*1.07*a.growth
	for p: SolidPieces.Piece in court.solid.pieces:
		if not p.in_flight() or p.caster==source or p.ward_hit:
			continue
		var points := Geometry3D.get_closest_points_between_segments(p.prev,p.pos,feet+UP*0.12,feet+UP*1.52*a.growth)
		if points[0].distance_to(points[1])<float(cfg.ghost_m)+p.radius:
			_fade(a,"touched")
			return
	var goal := Vector3.INF
	var limit := float(cfg.seek_m)
	for f: Fighter in others():
		if not _live_foe(f) or not sees(chest,f.torso.global_position):
			continue
		if brushes(f,chest,float(cfg.ghost_m))!=null:
			_fade(a,"touched")
			return
		var dist := chest.distance_to(f.torso.global_position)
		if dist<limit:
			limit = dist
			goal = f.torso.global_position
	if not goal.is_finite() or a.growth<1.0:
		return
	var offset := (goal-feet).slide(UP)
	if offset.is_zero_approx():
		return
	a.face = offset.normalized()
	var step := float(cfg.step_mps)*dt*(0.71+0.23*cos(a.stride*1.8))
	var landing := ground(feet+a.face*step)
	if landing.is_finite() and absf(landing.y-feet.y)<0.16 and sees(chest,landing+UP):
		a.global_position = landing
		a.stride += step*6.24
		a.curl = clampf(1.0-offset.length()/2.1,0.0,0.73)


func _maintain(dt: float) -> void:
	if showing and Reveal.marked(source):
		_disclose()
	for q: Dictionary in flights.duplicate():
		if age>=float(q.end):
			flights.erase(q)
		else:
			q.at += (q.d as Vector3)*dt*float(cfg.speed_mps)
	for a: Shade in shades.duplicate():
		_shuffle(a,dt)
	if not guards.is_empty() and age>=last_click:
		var body: Guard = guards[0]
		last_click = age+float(cfg.rattle_s)
		cue("bone_click",body.global_position+UP)
		note("rattle",body.get_instance_id())


func _disclose() -> void:
	showing = false
	_clear_shades()
	note("revealed")


func _clear_shades() -> void:
	for a: Shade in shades.duplicate():
		_fade(a,"faded")
	flights.clear()
	silhouettes.clear()
	_withdraw()


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	if retired or not showing:
		return
	if skin==source:
		_disclose()
		return
	for ghost: Shade in shades:
		var pt := ghost.global_position+UP
		if Geometry3D.get_closest_point_to_segment(pt,a,b).distance_to(pt)<=width+float(cfg.ghost_m):
			_disclose()
			return
	for q: Dictionary in flights:
		if Geometry3D.get_closest_point_to_segment(q.at,a,b).distance_to(q.at)<=width+0.11:
			_disclose()
			return
	for at: Vector3 in silhouettes:
		if Geometry3D.get_closest_point_to_segment(at,a,b).distance_to(at)<=width+0.37:
			_disclose()
			return


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired:
		return
	if school=="light":
		lit_segment(at,at+UP*1.04,r,null)
		if showing and brushes(source,at,r)!=null:
			_disclose()
		return
	if school=="life":
		_cancel_receipts(at,r)
		disperse(at,r)
	super(school,at,r,energy,from_)
	for a: Shade in shades.duplicate():
		if a.global_position.distance_to(at)<=r+float(cfg.ghost_m) or (a.global_position+UP).distance_to(at)<=r+float(cfg.ghost_m):
			_fade(a,"touched")


func extra() -> bool:
	return not flights.is_empty() or not shades.is_empty() or super()


func _leave() -> void:
	_clear_shades()
	super()


func paint(out: Array) -> void:
	_real_bones()
	for actor: Shade in shades:
		Anatomy.body(out,actor,0.0 if quiet else age,Anatomy.Role.CATCHER)
	for q: Dictionary in flights:
		_dart(out,q.at,q.d)
	for q: Dictionary in marks+fields:
		_pile(out,q.at,1.02,flat_aim(),0.49 if spec.form=="wall" else 0.09)
	if not trap.is_empty():
		_pile(out,trap.at,1.02,flat_aim(),0.09)
	if not fields.is_empty() or not marks.is_empty() or not trap.is_empty():
		for pt: Vector3 in silhouettes:
			_pile(out,pt,1.02,flat_aim(),0.49 if spec.form=="wall" else 0.09)
	if not jet.is_empty():
		for lane: int in (4 if showing else 1):
			var delta := Vector3.ZERO if lane==0 else _fan(lane-1,0.49)
			var to: Vector3 = jet.to+delta
			_strand(out,jet.from,to,0.079,0.68)
			for i in 9:
				var a: Vector3 = jet.from.lerp(to,fposmod(i/9.0+(0.0 if quiet else age),1.0))
				_dart(out,a,jet.dir)

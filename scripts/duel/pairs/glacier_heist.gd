extends "res://scripts/duel/pairs/bench_drive.gd"
## Ice first, ordinary furniture second. One swept charge spends the
## original mass. A captured wall immediately leaves the old queue.
const Freight := preload("res://scripts/duel/pairs/rime_freight.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const FROST := Color("9bf5ff")
const DEEP := Color("3683df")
var lanes := []
var split := 0


func wake_stock() -> Dictionary:
	var item := Freight.nearest(court,source.torso.global_position)
	if item.is_empty():
		return Stock.nearest(court,source.torso.global_position,false)
	return item


func start() -> void:
	super()
	if prop.is_empty():
		return
	if prop.kind=="ice":
		note("stolen",prop.id)
		if Freight.release_wall(court,prop.id):
			note("freed",prop.id)


func release_look() -> Dictionary:
	return {"chunks":[DEEP,GRAIN,FROST],"sparks":[FROST,STAR],"light":FROST,"n":12}


func _fire() -> void:
	super()
	if not thrown.is_empty():
		var p: SolidPieces.Piece = thrown.back()
		p.g = 0.0
		p.g_after = 0.0
		p.radius = float(cfg.radius_m)
		p.half = Vector3.ZERO


func _scatter(cone: bool) -> void:
	super(cone)
	if cone:
		_chips(feet_point())


func _chips(at: Vector3) -> void:
	if split>=int(cfg.patches) or not at.is_finite():
		return
	var foot := ground(at+UP*0.19)
	if not foot.is_finite() or not sees(at+UP*0.16,foot+UP*0.08):
		return
	for old: Vector3 in lanes:
		if old.distance_to(foot)<0.57:
			return
	if ice==null:
		make_ice(float(cfg.slick_s))
	ice.pour(foot,float(cfg.slick_m))
	lanes.append(foot)
	split += 1
	note("slick",foot)


func _break(at: Vector3,d: Vector3) -> void:
	_chips(at)
	splash(at,d,14,2.43,0.075,[DEEP,FROST,STAR],0.89)
	cue("ice_crack",at)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if spec.form!="raise" or not is_instance_valid(f) or not struck.has(f.get_instance_id()):
		super(f,p,at,d,k)
		return
	# Each pass may reach the same body. Preserve the global spent
	# budget and the first recoil. Ward and control immunity still win.
	if retired or not f.alive or not home.can_hit(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or f==source or DuelDodge.passing(f):
		return
	if (f is Creature and int(f.memory.get("summoner",-1))==source.slot) or (not f is Creature and friend(f)) or warded(f,d,at,"animation"):
		return
	var h := blow(f,p,at,d,budget*(float(cfg.body_k)+float(cfg.launch_k))*k,"ice")
	if h!=null:
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		eats(h,float(cfg.chip_m)*sqrt(k))
		_payload(f,p,at,d,k)
		note("repeat",f.get_instance_id())


func on_arrival(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,_k: float) -> void:
	var secs := float(cfg.lock_s)*clampf(home.room.dazes(f),0.0,1.0)
	if secs>=0.09 and not Knockback.guarded(f) and RuneTrap.claim_control(f,secs):
		var joint := p
		if f is Creature:
			f.stagger = maxf(f.stagger,secs)
		elif p==f.torso:
			var closest := INF
			for part: VoxelPart in f.parts:
				if not is_instance_valid(part) or part==f.torso or part.missing or part.severed:
					continue
				var gap := at.distance_to(part.global_position)
				if gap<closest:
					joint = part
					closest = gap
		freeze(f,[joint],secs,at)
		note("locked",joint)
	_chips(at+d*0.03)


func flame(at: Vector3,r: float) -> void:
	melt(at,r)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and prop.get("kind","")=="ice" and at.distance_to(p.pos)<=r+p.radius and sees(at,p.pos):
			p.state = SolidPieces.GONE
			note("melted",at)
			cue("steam_hiss",at)


func _figurine(t: float,_speed: float,state: Dictionary) -> Array:
	var out := []
	var k := float(state.k)
	if prop.get("kind","")!="ice":
		_draw_chair(out,Vector3.ZERO,Vector3.RIGHT,k,t)
	for i in 5:
		var x := Vector3.RIGHT.rotated(Vector3.FORWARD,TAU*i/5.0+(0.0 if rest else t*3.96))
		var a := x*0.16*k+Vector3.BACK*0.14
		Ink.line(out,a,x*0.13*k+Vector3.FORWARD*0.19,0.151,DEEP if i%2 else FROST,0.78)
		Ink.line(out,a,x*0.069+Vector3.FORWARD*0.31,0.055,STAR,1.17)
	return out


func detail(out: Array) -> void:
	if is_instance_valid(gate) and not gate.broken:
		for i in 13:
			var a := gate.global_position+flat_aim().cross(UP)*float(cfg.wall_half_m)*(i-6)/6.0
			var tip := a+UP*(float(cfg.wall_height_m)+0.21+0.11*sin(i*2.91))
			Ink.line(out,a,tip,0.159,FROST if i%3 else DEEP,0.52)
			out.append(VoxelShape.cube(tip,0.099,STAR,1.21))


func finish_extra() -> void:
	for m: Rime in rimes.duplicate():
		m.thaw()
	rimes.clear()
	if ice!=null:
		ice.let_go()
		ice.cells.clear()
		ice.pours.clear()

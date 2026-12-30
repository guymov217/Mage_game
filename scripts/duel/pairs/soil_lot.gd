extends "res://scripts/duel/pairs/grave_deck.gd"
## A single quoted native spell. The colour of the soil, not another
## projectile, warns the target while the root runs over supported ground.
const Cards := preload("res://scripts/duel/pairs/soil_lots.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const GREEN := Color("89cd57")
const CLAY := Color("b26747")
var road := PackedVector3Array()
var goal := Vector3.INF
var waking := false
var primed := false
var run := 0.0
var due := 0.0
var locked := false
var floor_first := false
var stamp := 0.0


const BlossomArt := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _bloom_contacts := []


func _bloom_landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	BlossomArt.bloom_contact(h,f,p,res,self,_bloom_contacts)


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Cards.TICKET,{})
	if ticket.is_empty() and ev.stroke!=null:
		ticket = ev.stroke.get_meta(Cards.TICKET,{})
	if not ticket.is_empty() and not ticket.get("tickets",[]).is_empty():
		hint = ticket.tickets[0].hint


func release_look() -> Dictionary:
	_seed()
	var hue := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[hue,PINK],"sparks":[hue,hue],"light":hue,"n":14}


func _setup() -> void:
	if not primed:
		super()
		primed = true


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_bloom_landed)
	_seed()
	floor_first = spec.subject=="chaos"
	if not Cards.valid(self,ticket,floor_first):
		retire()
		return
	_setup()
	var a := feet_point()
	if not a.is_finite():
		retire()
		return
	road.append(a)
	var local := spec.form in ["nova","imbue","burst"]
	var to := ev.lock_point if ev.lock_point.is_finite() else a+flat_aim()*4.94
	goal = a if local else a+(to-a).slide(UP).limit_length(float(cfg.span_m))
	var found := ground(goal+UP*0.31,1.03)
	if found.is_finite():
		goal = found
	stamp = age
	due = age+(0.0 if floor_first or spec.form in ["imbue","rune","wall","raise"] else Tuning.f("combo.chaos.ground_tell_s"))
	waking = true
	note("ground",ticket.tile)
	note("soil",ticket.tickets[0].id)
	note("warned",goal)
	if local or spec.form in ["beam","rune","raise","wall"]:
		# Persistent forms keep their own native geometry. They do
		# not wait for another cast or draw on each trigger.
		if due<=age or spec.form=="beam":
			_release_order()


func _event(rolled: SpellSpec,_index: int,_total: int) -> CastEvent:
	var copy := Cards.event(ev,rolled)
	if floor_first:
		copy.set_meta(&"ord_floor_draw",road[0].y)
		if spec.form=="bolt" and road.size()>1:
			var spot := road[maxi(0,road.size()-6)]+UP*0.36
			copy.tip = spot
			copy.aim_dir = spot.direction_to(goal+UP*0.34)
			copy.lock_point = goal+UP*0.34
	return copy


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func _release_order() -> void:
	if retired or not waking:
		return
	waking = false
	if not Cards.valid(self,ticket,floor_first):
		retire()
		return
	stamp = age
	if spec.form=="bolt":
		var f := Cards.target(home,source,ev.aim_dir)
		if is_instance_valid(f) and Garden.opponent(self,f) and DuelWard.covers(f,ev.aim_dir) and sees(ev.tip,f.torso.global_position):
			if warded(f,ev.aim_dir,SpellPhysics.pane(f,ev.tip).at,spec.subject):
				retire()
				return
	super.start()


func _crawl(dt: float) -> void:
	run += dt*float(cfg.race_mps)
	while run>=float(cfg.step_m):
		run -= float(cfg.step_m)
		var a := road[-1]
		var delta := (goal-a).slide(UP)
		if delta.length()<0.065:
			if age>=due:
				_release_order()
			return
		var b := ground(a+delta.limit_length(float(cfg.step_m))+UP*0.035,0.31)
		if not b.is_finite() or absf(b.y-a.y)>0.29 or not sees(a+UP*0.136,b+UP*0.136):
			note("blocked",a)
			retire()
			return
		road.append(b)


func step(dt: float) -> void:
	super(dt)
	if not retired and waking:
		_crawl(dt)


func _near_path(a: Vector3,b: Vector3,r: float) -> Vector3:
	for i in range(1,road.size()):
		var pts := Geometry3D.get_closest_points_between_segments(a,b,road[i-1]+UP*0.067,road[i]+UP*0.067)
		if pts[0].distance_to(pts[1])<=r+0.083:
			return pts[1]
	if not road.is_empty() and road[-1].distance_to(a)<=r+0.24:
		return road[-1]
	return Vector3.INF


func flame(at: Vector3,r: float) -> void:
	if waking and _near_path(at,at+UP*0.043,r).is_finite():
		note("burnt",at)
		retire()
	else:
		super(at,r)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	if waking and _near_path(a,b,r).is_finite():
		note("snipped",a)
		retire()
	else:
		super(a,b,r)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="time" and waking and _near_path(at,at+UP*0.05,r).is_finite():
		if floor_first:
			note("rewound",at)
			retire()
		else:
			locked = true
			note("locked",ticket.tickets[0].id)
		return
	if school=="time" and not floor_first:
		for child: Node in _live_plays():
			if _hit_roll(child,at,r):
				locked = true
				note("locked",ticket.tickets[0].id)
		return
	if school=="fire" and waking:
		flame(at,r)
		return
	super(school,at,r,energy,from)


func over() -> bool:
	return (retired or not waking) and super()


func retire() -> void:
	waking = false
	super()


func _marks(out: Array) -> void:
	_soil_accent(out)
	if retired or road.is_empty() or (not waking and age-stamp>float(cfg.mark_s)):
		return
	var hue := Die.color(ticket.tickets[0].id)
	var at := goal+UP*0.071
	var t := 0.35 if quiet else age*13.2
	for i in range(1,road.size()):
		var a := road[i-1]+UP*0.061
		var b := road[i]+UP*0.061
		Etch.line(out,a,b,0.103,CLAY if not floor_first else PINK,0.39)
		if i%2:
			Etch.line(out,b,b+UP*0.13+flat_aim().cross(UP)*(0.11 if i%4==1 else -0.11),0.067,GREEN)
	if floor_first:
		Etch.line(out,ev.tip,road[0]+UP*0.061,0.063,PINK,0.72)
		at = road[-1]+UP*0.077
	for i in 6:
		var axis := flat_aim().rotated(UP,TAU*i/6.0)
		var side := axis.cross(UP)
		var base := at+axis*0.113
		match "wood" if floor_first else ticket.tile:
			"water":
				for j in 3:
					var point := base+axis*(0.22+0.14*j)+UP*0.029*sin(i+j+t)
					Etch.line(out,point-side*0.14,point+side*0.11,0.067,hue,0.67)
			"wood":
				var top := base+UP*(0.25+0.063*sin(t+i))+axis*0.31
				Etch.line(out,base,top,0.064,GREEN)
				Etch.line(out,top,top+side*0.17+UP*0.086,0.096,hue,0.84)
			"bone":
				var end := base+axis*0.39+UP*(0.12+0.078*sin(t+i))
				Etch.line(out,base,end,0.091,Color("ffeec4"))
				out.append(VoxelShape.cube(end,0.147,hue,1.15))
			_:
				var p := base+axis*0.24-side*0.126
				Etch.line(out,base,p,0.071,hue,0.86)
				Etch.line(out,p,base+axis*0.57+side*0.17,0.054,hue,0.93)


func _soil_accent(out: Array) -> void:
	BlossomArt.bloom(self,out,_bloom_contacts,6,Color("ad5e99"),Color("ffc374"))

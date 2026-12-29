extends "res://scripts/duel/pairs/transmute_cast.gd"
## Alchemy then Necromancy. These hands belong to their particular
## floor tile, spend no summon slots and die when that tile breaks.
const Casing := preload("res://scripts/duel/pairs/bone_casing.gd")
const Fingers := preload("res://scripts/duel/pairs/bone_hands.gd")
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
var chalk := Casing.new()
var clasps := []
var cracked := []
var grabber := 0


func start() -> void:
	chalk.bind(self)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Fingers.IVORY,Bead.GOLD,Fingers.BONE],"sparks":[Casing.GREEN],"light":Bead.GOLD,"n":13}


func _send(goal: Vector3,fraction: float) -> void:
	Bead.cast(self,goal,_arrive,fraction,Casing.GREEN)


func _arrive(piece: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	if piece.cast!=cast_id or piece.caster!=source or piece.has_meta(&"catcher_hold"):
		return
	piece.state = SolidPieces.GONE
	if piece.ward_hit or hit.get("ward",false):
		note("ward")
		return
	var k := 0.64 if spec.form=="burst" else 1.0
	var at: Vector3 = hit.at
	if is_instance_valid(hit.get("fighter")):
		if _impact(hit.fighter,hit.part,at,hit.dir,k,false):
			# TransmuteCast rechecks a floor point when this exact hit settles.
			var below := ground(at)
			if below.is_finite() and sees(at,below+UP*0.12):
				stamps.back()["floor_at"] = below
		return
	elif hit.normal.y<0.53:
		obstacle(SolidPieces.breakable_of(hit.get("collider")),at,hit.normal,hit.dir)
		return
	var foot := ground(at+UP*0.11)
	if foot.is_finite() and sees(at+UP*0.051,foot+UP*0.12):
		_point(foot,Tuning.f("alchemy.disc_m"),k)


func obstacle(b: Breakable,at: Vector3,_n: Vector3,d: Vector3) -> void:
	chalk.panel(b,at,d,true)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var hand: Fighter = null
		if source.grabbed_by is Wizard:
			hand = source.grabbed_by.f
		elif source.grabbed_by is Fighter:
			hand = source.grabbed_by
		if is_instance_valid(hand) and eligible(hand):
			grabber = hand.get_instance_id()
			_reply = coat_grab(hand,source.torso.global_position)
			coat = 0.0
			note("shed")
	super()


func dress(q: Dictionary) -> void:
	if is_instance_valid(q.p) and eligible(q.f):
		chalk.dress(q.f,q.p,q.p.to_global(q.lp),true,q.cell)


func present(q: Dictionary) -> void:
	if Fingers.buried(self,q.at):
		finish(q)
		return
	q["bone_floor"] = true
	note("bleached",q.at)
	cue("bone_click",q.at)
	_reach(q)


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if not read:
		return
	if Fingers.buried(self,q.at):
		finish(q)
		return
	_sweep(q)
	_reach(q)


func _reach(q: Dictionary) -> void:
	for f: Fighter in others():
		if not eligible(f,q.single) or f.in_air() or not mobile(f) or used.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
			continue
		if spec.form=="imbue" and f.get_instance_id()!=grabber:
			continue
		if not struck.has(f.get_instance_id()) or Tuning.i("combo.zone_control_hits")<1:
			continue
		var p := leg(f)
		if spec.form=="imbue":
			p = _wrist(f)
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var at := ground(p.global_position)
		if not at.is_finite() or absf(at.y-q.at.y)>0.32 or not sees(q.at+UP*0.106,p.global_position):
			continue
		if spec.form!="imbue" and p.global_position.y-at.y>1.18:
			continue
		var id := f.get_instance_id()
		used[id] = true
		var strength := clampf(spec.power*Tuning.f("combo.payload_share"),0.24,0.94)
		var span := Tuning.f("combo.ossify.grip_s")*float(home.room.dazes(f))*minf(1.0,sqrt(strength/0.6))
		span = minf(span,float(q.end)-age)
		if span<0.08:
			continue
		var g := hold(f,at,span,{"limbs":[p],"turns":1.27,"width_m":0.061,"colors":[Fingers.IVORY,Fingers.BONE,Casing.GREEN]})
		if g!=null:
			clasps.append({"q":q,"g":g,"p":p,"f":f,"at":at,"born":age})
			note("wrist" if spec.form=="imbue" else "ankle",id)
			cue("bone_click",p.global_position)


func _wrist(f: Fighter) -> VoxelPart:
	if f is Creature:
		return brushes(f,source.torso.global_position,float(cfg.coat_m))
	var best: VoxelPart
	var reach := float(cfg.coat_m)
	for side: String in ["L","R"]:
		var fore: VoxelPart = f.arm[side].fore
		if not is_instance_valid(fore) or fore.missing or fore.severed:
			continue
		var d := fore.global_position.distance_to(source.torso.global_position)
		if d<reach:
			best = fore
			reach = d
	return best


func _loose(q: Dictionary,reason: String) -> void:
	clasps.erase(q)
	if is_instance_valid(q.g) and not q.g.done:
		q.g.release(reason)


func closed(q: Dictionary) -> void:
	for hold_: Dictionary in clasps.duplicate():
		if is_same(hold_.q,q):
			_loose(hold_,"broken")


func _break(at: Vector3,r: float,reason: String) -> void:
	for q: Dictionary in fields.duplicate():
		var high := 1.72 if spec.form in ["wall","raise","imbue"] else 0.42
		if (at-q.at).slide(UP).length()>r+float(q.r) or absf(at.y-q.at.y)>r+high:
			continue
		if not sees(at+UP*0.051,q.at+UP*0.119):
			continue
		finish(q)
		cracked.append({"at":q.at,"born":age,"r":q.r})
		note(reason,q.at)
		cue("bone_crack",q.at)
		splash(q.at+UP*0.13,UP,15,1.94,0.075,[Fingers.IVORY,Fingers.BONE,Casing.GREEN])


func bone_blow(at: Vector3,r: float,energy: float) -> void:
	if retired or energy<float(cfg.fracture_J):
		return
	_break(at,r,"stamped")
	chalk.touch(at,r,"blunt")


func counter(at: Vector3,r: float) -> void:
	chalk.touch(at,r,"undone")


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school!="life":
		return
	_break(at,r,"dust")
	chalk.touch(at,r,"life")
	for q: Dictionary in stamps.duplicate():
		if is_instance_valid(q.p) and q.p.to_global(q.lp).distance_to(at)<=r+0.27:
			stamps.erase(q)
	for q: Dictionary in marks.duplicate():
		if q.at.distance_to(at)<=r+float(q.r):
			marks.erase(q)
			note("dust",q.at)
	if not trap.is_empty() and trap.at.distance_to(at)<=r+float(trap.r):
		trap.clear()
		note("dust",at)


func travel(_dt: float) -> void:
	chalk.tick()
	for row: Dictionary in clasps.duplicate():
		if not is_instance_valid(row.g) or row.g.done or not is_instance_valid(row.p) or row.p.severed or row.p.missing or not eligible(row.f) or row.f.in_air():
			_loose(row,"released")
	while not cracked.is_empty() and age-float(cracked[0].born)>0.4:
		cracked.pop_front()
	if not fields.is_empty():
		for f: Fighter in Growth.bodies():
			if not is_instance_valid(f) or not home.can_hit(f) or f.stomp_at==null or f.kick_timer<=0.0 or f.kick_timer>Fighter.STOMP_CHAMBER or f.in_air():
				continue
			var stomp: Vector3 = f.stomp_at
			if flat_gap(f,stomp)<1.31:
				_break(stomp,0.24,"stamped")


func extra() -> bool:
	return not clasps.is_empty() or chalk.active() or not cracked.is_empty()


func clear_all() -> void:
	for row: Dictionary in clasps.duplicate():
		_loose(row,"clear")
	cracked.clear()
	chalk.clear()


func _tile(out: Array,q: Dictionary,primed: bool) -> void:
	var first := out.size()
	var at: Vector3 = q.at
	var a := flat_aim()
	var side := a.cross(UP)
	var width := minf(0.64,float(q.r)) if spec.form=="wall" else float(q.r)
	var tall := spec.form in ["wall","raise"]
	var fill := 0.23 if primed else clampf((age-float(q.t))/0.22,0.13,1.0)
	var span := width*fill
	# Interlocking lengths of ivory lie across a broken green seam.
	for i in 7:
		var d := a.rotated(UP,(i-3)*0.87)
		var origin := at+UP*0.067+d*span*0.12
		var joint := at+UP*0.065+d*span*0.54
		var tip := at+UP*0.073+d.rotated(UP,0.21)*span*0.91
		Rib.bone(out,origin,joint,0.094,Fingers.BONE)
		Rib.bone(out,joint,tip,0.082,Fingers.IVORY)
		out.append(VoxelShape.cube(joint+UP*0.056,0.071,Casing.GREEN,0.81))
	var t := 0.0 if quiet else age*2.37
	for s: float in [-1.0,1.0]:
		var root := at+side*s*span*0.37+UP*0.05
		var elbow := root+UP*(0.89 if tall else 0.14)*fill-side*s*0.11
		var wrist := elbow+(UP*(0.49 if tall else 0.19)+side*s*0.14)*fill
		var bend := clampf(0.46+0.24*sin(t+s),0.13,0.89)
		Rib.bone(out,root,elbow,0.124)
		Rib.bone(out,elbow,wrist,0.103,Fingers.BONE)
		Fingers.hand(out,wrist,UP,a,1.07*fill,bend,s)
	# Keep the repeated floor bones in half-light beneath the live gold
	# and green strands. The actual gripping hands retain full contrast.
	if spec.form=="beam":
		for index in range(first,out.size()):
			out[index][3] = 0.15


func paint(out: Array) -> void:
	chalk.paint(out)
	for q: Dictionary in marks:
		_tile(out,q,true)
	if not trap.is_empty():
		_tile(out,trap,true)
	for q: Dictionary in fields:
		_tile(out,q,false)
	for row: Dictionary in clasps:
		if not is_instance_valid(row.p):
			continue
		var pt: Vector3 = row.p.global_position
		var k := clampf((age-float(row.born))/0.18,0.0,1.0)
		for s: float in [-1.0,1.0]:
			var across := flat_aim().cross(UP)*s
			var origin: Vector3 = row.at+across*0.36+UP*0.067
			var wrist := origin.lerp(pt+across*0.16-UP*0.09,k)
			Rib.bone(out,origin,wrist,0.086)
			Fingers.hand(out,wrist,UP,-across,0.91,k,s)
	for q: Dictionary in cracked:
		var u := clampf((age-float(q.born))/0.4,0.0,1.0)
		for i in 13:
			var d := flat_aim().rotated(UP,i*2.39)
			var pt: Vector3 = q.at+d*float(q.r)*u+UP*(0.09+0.31*sin(u*PI))
			out.append(VoxelShape.cube(pt,0.12*(1.0-u),Fingers.BONE,0.2))
	if not jet.is_empty():
		Etch.line(out,jet.from,jet.to,0.086,Bead.GOLD)
		Etch.line(out,jet.from+UP*0.08,jet.to+UP*0.08,0.058,Casing.GREEN)
	if coat>0.0 and is_instance_valid(source.torso):
		var p := source.torso.global_position
		for s: float in [-1.0,1.0]:
			Fingers.hand(out,p+flat_aim().cross(UP)*s*0.42+UP*0.16,UP,flat_aim(),0.81,0.61,s)

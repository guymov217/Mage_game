extends "res://scripts/duel/pairs/pair_forms.gd"
## The gate, plate and shared mantle select the actual offending body.
## The two orders have separate motion, counters and contact budgets.
const Hand := preload("res://scripts/duel/pairs/weight_hand.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Glass := preload("res://scripts/duel/pairs/timbre_break.gd")
const CYAN := Color("72ffdd")
const BLUE := Color("509cff")
var fragile := Glass.new()
var jet := {}
var quiet := false
var posts := []
var reply := {}
var next_post := 0.0
var next_ray := 0.0
var requested := {}
var controlled := {}


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return Hand.look()


func valid(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f==source or not home.can_hit(f) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()) or left_for(f)<0.08:
		return false
	return int(f.memory.get("summoner",-1))!=source.slot if f is Creature else not friend(f)


func limb(f: Fighter,point: Vector3,low: bool) -> VoxelPart:
	if low and not f is Creature:
		return leg(f)
	var p := brushes(f,point,1.56)
	return p if is_instance_valid(p) else f.torso


func deliver(_f: Fighter,_p: VoxelPart,_from: Vector3,_k: float) -> void: pass
func advance(_dt: float) -> void: pass
func release_all() -> void: pass
func moving() -> bool: return false


func offer(f: Fighter,a: Vector3,point: Vector3,k := 1.0,low := false) -> bool:
	if not valid(f):
		return false
	var id := f.get_instance_id()
	if requested.has(id) and spec.form not in ["beam","burst"]:
		return false
	var p := limb(f,point,low)
	if not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or not sees(a,p.global_position):
		return false
	var d := a.direction_to(p.global_position)
	if d.is_zero_approx():
		d = flat_aim()
	if warded(f,d,p.global_position,spec.subject):
		return false
	requested[id] = true
	deliver(f,p,a,k)
	return true


func wall() -> void:
	posts = row(5,float(cfg.wall_m))
	next_post = age+float(cfg.arm_s)
	if not posts.is_empty():
		cue("hand_close",posts[0])


func raise() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip,a+UP*0.29):
		posts.append(a)
		next_post = age+float(cfg.arm_s)
		cue("orb_seat",a)


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip,a+UP*0.13):
		set_trap(a,float(cfg.rune_m))
		cue("rune_carve",a)


func imbue() -> void:
	set_coat(_shed)
	cue("palm_runes_seal",ev.tip)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if not is_instance_valid(p) or coat<=0.0 or retired:
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0
	note("shed")


func _sleeve() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for f: Fighter in others():
		if valid(f) and coat_from(f,reply):
			var p := brushes(f,reply.at,float(cfg.reach_m))
			if is_instance_valid(p):
				offer(f,reply.at,p.global_position)
			break
	reply.clear()


func _sites() -> void:
	if age>=spec.duration_s:
		posts.clear()
	if not trap.is_empty() and age>=float(trap.arm):
		var a: Vector3 = trap.at+UP*0.164
		for f: Fighter in others():
			if not valid(f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r):
				continue
			if trap.get("waiting",0)!=f.get_instance_id():
				trap["waiting"] = f.get_instance_id()
				break
			if offer(f,a,a,0.87,true):
				note("sprung",f)
				trap.clear()
			break
	if age<next_post or posts.is_empty():
		return
	next_post = age+float(cfg.read_s)
	for foot: Vector3 in posts:
		var radius := float(cfg.post_m if spec.form=="wall" else cfg.tower_m)
		var a := foot+UP*1.06
		for f: Fighter in others():
			if not valid(f):
				continue
			var p := brushes(f,a,radius)
			if is_instance_valid(p) and offer(f,a,p.global_position,0.89):
				note("post",foot)
				return


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	_sleeve()
	_sites()
	if held>=0.0:
		jet = stream(dt)
		if not jet.is_empty() and age>=next_ray:
			next_ray = age+float(cfg.pulse_s)
			if jet.hit.get("ward",false):
				var defender: Fighter = jet.hit.get("fighter")
				if valid(defender):
					warded(defender,jet.dir,jet.to,spec.subject)
			elif is_instance_valid(jet.hit.get("fighter")):
				offer(jet.hit.fighter,jet.from,jet.to,0.77)
	advance(dt)


func arcane(at: Vector3,r: float) -> void:
	for point: Vector3 in posts.duplicate():
		if point.distance_to(at)<=r+1.04:
			posts.erase(point)
			note("broken",point)
	if not trap.is_empty() and at.distance_to(trap.at)<=r:
		trap.clear()
		note("broken",at)
	if coat>0.0 and source.torso.global_position.distance_to(at)<=r+0.41:
		coat = 0.0
		note("broken",at)


func busy() -> bool:
	return not retired and (not posts.is_empty() or not reply.is_empty() or moving())


func retire() -> void:
	if retired:
		return
	release_all()
	posts.clear()
	trap.clear()
	reply.clear()
	jet.clear()
	held = -1.0
	coat = 0.0
	super()


func _exit_tree() -> void:
	release_all()
	super()


func paint(out: Array) -> void:
	if retired:
		return
	const BeamInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not jet.is_empty():
		var beam_a: Vector3 = jet.from
		var beam_b: Vector3 = jet.to
		for strip in 9:
			BeamInk.line(out,beam_a.lerp(beam_b,strip/9.0),beam_a.lerp(beam_b,(strip+1)/9.0),0.086,Color("e6d9ff"),1.02)
	Hand.seals(self,out)
	_paint_posts(out)


func _paint_posts(out: Array) -> void:
	for foot: Vector3 in posts:
		var x := flat_aim().cross(UP)
		if spec.form=="wall" and spec.subject=="sound" and spec.payload=="telekinesis":
			# A single raised palm on a vibrating fork. Clapstones keeps its opposed palms.
			var wobble := 0.065*sin((0.0 if quiet else age)*16.0+foot.dot(x)*3.0)
			var hub := foot+UP*0.73
			Ink.line(out,foot+UP*0.085,hub,0.118,Hand.LILAC)
			for side: float in [-1.0,1.0]:
				var elbow := hub+x*side*0.34+UP*0.18
				Ink.line(out,hub,elbow,0.082,BLUE)
				Ink.line(out,elbow,elbow+UP*0.86+x*side*wobble,0.087,CYAN,1.08)
			Hand.palm(out,hub+UP*0.64+x*wobble,flat_aim(),0.31,0.67)
			continue
		for sign_: float in [-1.0,1.0]:
			var a := foot+x*sign_*0.29+UP*(1.26+0.067*sin((0.0 if quiet else age)*8.42+foot.x))
			Hand.palm(out,a,-x*sign_,0.26,0.41)
			Ink.line(out,foot+x*sign_*0.11+UP*0.083,a,0.047,Hand.LILAC)

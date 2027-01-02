extends "res://scripts/duel/pairs/relay_light.gd"
## The light that leaves him is late (late_image.gd): for two seconds he draws a fan of pale figures of himself behind him, and a
## shot at where he was still counts, at a third. At the end they fold back into him and nudge him a step on.
## The ray itself is an ordinary light needle. Nothing here touches what anybody sees of the present.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Fan := preload("res://scripts/duel/pairs/late_image.gd")
const WHITE := Color("fffdf4")
const PALE := Color("cfe0ff")
const BLUE := Color("6db4ff")
var fans: Array = []                 # Fan
var threads: Array = []              # {points, born}: a blow running from an old figure to him
var reply := {}
var screen: SolidPieces
var spent := {}                      # casts whose shot has counted once
var quiet := false


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()
	if spec.form == "imbue":
		_open(source)


func release_look() -> Dictionary:
	return {"chunks":[PALE,WHITE],"light":WHITE,"sparks":[BLUE,WHITE],"n":14}


# ------------------------------------------------------------------------------------------------ who draws a fan

func fan_of(f: Fighter) -> Fan:
	for q: Fan in fans:
		if q.f == f and not q.gone:
			return q
	return null


func _open(f: Fighter) -> void:
	if not is_instance_valid(f) or fan_of(f) != null or fans.size() >= int(cfg.men) or told.has("fan_%d" % f.get_instance_id()):
		return
	var few := spec.form in ["burst","nova"] or (spec.form == "imbue" and f != source)
	var secs := float(cfg.few_s if few else cfg.wall_s if spec.form == "wall" else cfg.own_s if f == source else Tuning.f("combo.stale_light.duration_s"))
	var q := Fan.new()
	add_child(q)
	q.follow(self,f,int(cfg.few_n if few else cfg.fan_n),secs,1 if spec.form == "nova" or f == source else int(cfg.strikes),f == source)
	fans.append(q)
	told["fan_%d" % f.get_instance_id()] = true
	note("follows" if f == source else "delayed",f.get_instance_id())
	if screen == null:
		screen = court.solid
		screen.blade_walls.append(self)
	if f == source:
		lasting = true


func focus(hit: Dictionary,_at: Vector3,d: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not is_instance_valid(f) or not is_instance_valid(p) or p.fighter!=f:
		return
	if struck.has(f.get_instance_id()):
		# The ray still holds him: so does his fan, up to its own end.
		var q := fan_of(f)
		if q != null and spec.form == "beam" and age < float(cfg.beam_s):
			q.lasts(0.3)
		return
	if f is Creature:
		if int(f.memory.get("summoner",-1))==source.slot:
			return
	elif friend(f):
		return
	var h := skin_hit(f,p,d,float(cfg.hit_k)*k,WHITE)
	if h==null:
		return
	h.heat = 0.2
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	if spec.form == "rune":
		note("mark",f.get_instance_id())
	_open(f)


## The lamp of the Raise stays where it stands: whoever comes near it draws his way out of it.
func lamp_light(_f: Fighter,_dt: float) -> void:
	if age <= _optic_next:
		return
	_optic_next = age+float(cfg.beat_s)
	for found: Array in near(lamp,float(cfg.hunt_m)):
		var f: Fighter = found[0]
		var q := fan_of(f)
		if q != null:
			q.lasts(0.6)
		elif not struck.has(f.get_instance_id()):
			relay(f,lamp,false)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or not is_instance_valid(p):
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if reply.is_empty():
		return
	for row_: Array in near(reply.at,float(cfg.coat_m)):
		var f: Fighter = row_[0]
		if coat_from(f,reply):
			relay(f,reply.at,false)
			break
	reply.clear()


# ------------------------------------------------------------------------------------------------ a shot at where he was

## Asked by the sweep of every flying body, after whatever stands before it: a wall, a Ward, a man.
func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or not home.live() or p.state!=SolidPieces.FLY or p.ward_hit or p.contacts>0 or p.cast==0 or p.cast==cast_id or spent.has(p.cast) or not is_instance_valid(p.caster):
		return {}
	var best := {}
	for q: Fan in fans:
		if q.gone or p.caster == q.f or (q.own != _foe_of(p.caster)):
			continue
		var hit := q.meets(p.pos,motion,p.radius)
		if not hit.is_empty() and float(hit.fraction) < float(best.get("fraction",INF)) and sees(p.pos,hit.at):
			best = hit
			best["fan"] = q
			best["curtain"] = self
	return best


## Whose shots count: on a foe's fan mine and my friends', on my own fan everybody else's.
func _foe_of(who: Fighter) -> bool:
	return who != source and not friend(who)


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	var q: Fan = cut.fan
	if q.gone or q.strikes <= 0 or p.state!=SolidPieces.FLY:
		return false
	var f := q.f
	var part: VoxelPart = cut.part
	var way := p.vel.normalized()
	var J := p.mass_kg*p.vel.length()
	if p.energy:
		J = maxf(J,Tuning.f("combo.min_body_impact"))
	q.strikes -= 1
	spent[p.cast] = true
	(q.figs[cut.fig] as Dictionary)["lit"] = age
	if q.own:
		note("swallowed",p.cast)
		cue("prism_split",cut.at)
		splash(cut.at,-way,16,2.4,0.06,[WHITE,BLUE,PALE],1.0)
		q.scatter()
	else:
		var line := []
		for i in range(int(cut.fig),q.figs.size()):
			line.append(q.figs[i].at+UP*0.15)
		line.append(f.torso.global_position+UP*0.15)
		threads.append({"points":line,"born":age,"f":f,"way":way})
		splash(cut.at,-way,26,2.8,0.07,[WHITE,BLUE,PALE],1.2)
		cue("prism_split",cut.at)
		if not warded(f,way,part.global_position,"light"):
			var h := blow(f,part,part.to_global(cut.local),way,J*float(cfg.share),p.school,"blunt")
			if h != null:
				h.set_meta(&"bone_safe",true)
				eats(h,float(cfg.pit_m))
				pay_off(f,way,float(cfg.late_mps)*clampf(J/float(cfg.full_J),0.5,1.0)/maxf(0.1,Tuning.f("knockback.gain_hit")),look_of(),"light")
				_jolt(f,way)
				note("late_hit",f.get_instance_id())
				note("late_J",J*float(cfg.share))
	p.pos = cut.at
	p.state = SolidPieces.GONE
	p.outcome = "blocked"
	return true


## Struck out of nothing: nobody is before him, and his own past has just been hit. His back arches the way the shot went, his
## arms fly up and go slack.
func _jolt(f: Fighter,way: Vector3) -> void:
	splash(f.torso.global_position+UP*0.15,way,18,2.6,0.06,[WHITE,BLUE,PALE],1.2)
	if f is Creature or f.state!="stand" or Knockback.guarded(f):
		return
	var flat := way.slide(UP).normalized()
	f.reel(flat*float(cfg.jolt_mps),float(cfg.jolt_s),0.0,UP.cross(flat)*float(cfg.jolt_rad),float(cfg.jolt_s),0.16)
	f.slack_arms(0.12,0.4,0.25)


static func look_of() -> Dictionary:
	return {"kind":"plaster","colors":[WHITE,PALE,BLUE],"cold":[PALE,WHITE],"size":0.048,"fill":0.12,"emit":0.8,"climb_s":0.12,"burn_s":0.18,"linger_s":0.4,"top":0.85}


# ------------------------------------------------------------------------------------------------ its life

func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	super(dt)
	_answer()
	for q: Fan in fans.duplicate():
		q.step(dt)
		if q.gone:
			fans.erase(q)
			q.queue_free()
	threads = threads.filter(func(q): return age-float(q.born) < float(cfg.thread_s))
	if fans.is_empty() and screen != null and spec.form != "raise":
		_unscreen()


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school!="chaos":
		return
	for q: Fan in fans:
		if not is_instance_valid(q.f) or q.gone:
			continue
		var close := q.f.torso.global_position.distance_to(at) <= r+0.3 or q.figs.any(func(g): return (g.at as Vector3).distance_to(at) <= r+0.3)
		if close:
			note("cleared",q.f.get_instance_id())
			cue("bubble_pop",at)
			q.scatter()


func busy() -> bool:
	return super() or not fans.is_empty() or not reply.is_empty() or not threads.is_empty()


func _unscreen() -> void:
	if is_instance_valid(screen):
		screen.blade_walls.erase(self)
	screen = null


func _clean() -> void:
	_unscreen()
	for q: Fan in fans:
		if is_instance_valid(q):
			q._close()
			q.queue_free()
	fans.clear()
	threads.clear()
	reply.clear()


func retire() -> void:
	_clean()
	super()
	held = -1.0
	lamp = Vector3.INF
	halo = Vector3.INF
	coat = 0.0
	posts.clear()
	trap.clear()


func _exit_tree() -> void:
	_clean()
	super()


# The eyes of whoever is struck are his own: these are asked by the view and by the bots, and tell the present.
func old_point(_observer: Fighter,f: Fighter) -> Vector3: return f.torso.global_position
func old_shot(_observer: Fighter,p: SolidPieces.Piece) -> Vector3: return p.pos
func old_pose(_p: VoxelPart,current: Transform3D) -> Transform3D: return current
func old_flight(_p: SolidPieces.Piece,current: Transform3D) -> Transform3D: return current
func old_spell(_c: Node,points: Array) -> Array: return points


# ------------------------------------------------------------------------------------------------ the picture

func glows() -> Array:
	for q: Fan in fans:
		if not q.figs.is_empty() and not q.gone:
			return [{"at":q.figs[q.figs.size()/2].at+UP*0.5,"c":BLUE,"e":0.45,"r":3.2}]
	return super()


## Three little figures, one behind the other: what it does, wherever its light waits.
func _sign(out: Array,a: Vector3,t: float) -> void:
	var side := flat_aim().cross(UP)
	for i in 3:
		var at := a+side*((i-1)*0.2+0.05*sin(t*2.1))
		var size := 0.085-0.018*i
		var hue: Color = [WHITE,PALE,BLUE][i]
		Ink.line(out,at,at+UP*0.26,size,hue,1.0-0.2*i)
		out.append(VoxelShape.cube(at+UP*0.36,size*1.3,hue,1.0-0.2*i))


func paint(out: Array) -> void:
	paint_light(out,WHITE)
	var t := 0.0 if quiet else age
	for p: Vector3 in posts:
		for i in 3:
			Ink.line(out,p-flat_aim()*0.11*i,p-flat_aim()*0.11*i+UP*(2.05-0.2*i),0.05-0.01*i,[WHITE,PALE,BLUE][i],0.85-0.2*i)
	if posts.size() > 1:
		for y: float in [0.05,1.0,1.95]:
			Ink.line(out,posts[0]+UP*y,posts[-1]+UP*y,0.035,PALE,0.7)
	if lamp.is_finite():
		_sign(out,lamp-UP*0.2,t)
		for i in 28:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/28.0+t*0.4)
			var foot := lamp-UP*float(cfg.rise_m)+UP*0.05
			out.append(VoxelShape.cube(foot+d*float(cfg.hunt_m),0.06,PALE if i%2 else BLUE,0.9))
	if not trap.is_empty():
		_sign(out,trap.at+UP*0.1,t)
	if halo.is_finite():
		_sign(out,halo+UP*0.9,t)
	for q: Dictionary in threads:
		var u := (age-float(q.born))/float(cfg.thread_s)
		var line: Array = q.points
		for i in line.size()-1:
			Ink.line(out,line[i],line[i+1],0.11*(1.0-u*u)+0.01,WHITE if i%2 else BLUE,1.6*(1.0-u))
		# The blow itself, a bright lump, runs the line from what he was to what he is; there it bursts in a ring round him.
		var at := clampf(u*3.4,0.0,0.999)*(line.size()-1)
		if u < 0.3:
			for i in 5:
				var back := maxf(0.0,at-i*0.12)
				out.append(VoxelShape.cube((line[int(back)] as Vector3).lerp(line[int(back)+1],back-int(back)),0.27-0.04*i,WHITE if i<2 else BLUE,1.9))
		elif is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			var w := (u-0.3)/0.7
			var mid: Vector3 = q.f.torso.global_position+UP*0.15
			var side: Vector3 = (q.way as Vector3).cross(UP).normalized()
			for i in 30:
				var g := TAU*i/30.0
				out.append(VoxelShape.cube(mid+(side*cos(g)+UP*sin(g))*(0.35+0.75*sqrt(w)),0.085*(1.0-w),WHITE if i%2 else BLUE,1.7*(1.0-w)))

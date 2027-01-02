extends "res://scripts/duel/pairs/transmute_cast.gd"
## A spring is local. Whoever steps onto the pad, on either side, is thrown three metres straight up and hangs at the top for a
## moment (DESIGN, "Springboard"). A foe pays the bead's small blow first (his Ward stops both). A friend, the caster too, goes up
## as he walks or jumps onto it; one who already stood where it opened is not thrown until he moves onto it himself.
## The floor gives under him first (he and it sink a hand's breadth together), then snaps. Each ending has its own height and its
## own number of throws (cfg.pads); the wall gives everything back that slams into it, men, chairs and shots.
const Push := preload("res://scripts/duel/pairs/true_push.gd")
const Room := preload("res://scripts/duel/pairs/loose_room.gd")
const VIOLET := Color("7a50c8")
const PALE := Color("b394f0")
const GOLD := Color("f2c75c")
const Proof := preload("res://scripts/duel/pairs/pod_landing.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const LILAC := Color("ecd6ff")
const STEEL := Color("7f99b9")
const NAVY := Color("37425d")
var proof := Proof.new()
var springs := {}
var flights := {}
var footings := {}
var current_pad := {}
var soles := false
var hops := 0             # jumps left in the worn soles
var sinks := {}           # who the floor is giving under: {f, q, willing, fire}
var again := {}           # when a pad may throw him once more
var banked := {}          # what the wall gave back, and when
var dents := []           # {at, born}: where the wall was struck


func start() -> void:
	court.hits.landed.connect(proof.confirm)
	court.hits.landed.connect(_fit)
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _send(goal: Vector3,fraction: float) -> void:
	Bead.cast(self,goal,_arrive,fraction,LILAC)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func imbue() -> void:
	super()
	coat = float(cfg.soles_s)
	soles = source.on_ground and source.jump_t<=0.0
	hops = int(cfg.soles_n)


## Each ending's own pads: how high, how many throws, how wide.
func _plan() -> Array:
	return (cfg.pads as Dictionary).get(spec.form,[Tuning.f("combo.springboard.rise_m"),2,0.75])


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	super(at,r if single!=0 or spec.form in ["wall","rune"] else float(_plan()[2]),k,wait,single)


func nova() -> void:
	for a: Vector3 in ring(int(cfg.ring_n),float(cfg.ring_m)):
		_point(a,0.0,0.83,0.13)
	# Whoever is already on him has the floor turned under his own feet.
	_close_in.call_deferred()


func _close_in() -> void:
	if not retired:
		_sweep({"at":feet_point(),"r":float(cfg.nova_m),"k":0.83,"single":0,"t":age,"seen":{},"frozen":false,"bare":true})


func _etch_lane(origin: Vector3,where: Vector3,stance: Vector3) -> void:
	var point := ground(where)
	if not point.is_finite():
		return
	var run := (point-stance).slide(UP)
	var gap := float(cfg.path_m)
	for i in mini(int(cfg.path_n),maxi(1,floori(run.length()/gap))):
		var a := ground(point-run.normalized()*gap*i)
		if not a.is_finite() or not sees(origin,a+UP*0.42):
			break
		_point(a,0.0,0.85,0.057)


func _supported(a: Vector3) -> bool:
	var floor_ := ground(a+UP*0.06,0.31)
	return floor_.is_finite() and absf(floor_.y-a.y)<0.13


func _open(q: Dictionary) -> void:
	if _supported(q.at):
		super(q)


func present(q: Dictionary) -> void:
	q.end = age+Tuning.f("combo.springboard.life_s")
	q["until"] = q.end
	q["pressed"] = -2.0
	q["sent"] = {}
	q["stood"] = {}
	q["uses"] = int(_plan()[1])
	q["rise"] = float(_plan()[0]) if q.single==0 else float(cfg.grab_rise_m)
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and is_instance_valid(w.f) and is_instance_valid(w.f.torso) and friend(w.f) and flat_gap(w.f,q.at)<=float(q.r):
			q.stood[w.f.get_instance_id()] = true
	note("pad",q.at)


func _sweep(q: Dictionary) -> void:
	current_pad = q if not q.has("bare") else {}
	super(q)
	current_pad = {}


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if not read:
		return
	if not _supported(q.at):
		finish(q)
		return
	if spec.form=="raise" and not q.has("post") and not q.has("plain"):
		_plant(q)
		if q.has("post"):
			# It shoots up out of a floor that is rubber for that moment: who stands beside it is tossed too, once.
			_sweep({"at":q.at,"r":float(cfg.raise_m),"k":0.83,"single":0,"t":age,"seen":{},"frozen":false,"bare":true})
	_sweep(q)
	if q.single!=0 or q.get("pinned",false):
		return
	# A foe who comes later than the first blow is thrown as well, once his two seconds are over.
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) and spec.form!="wall" and eligible(f) and f.on_ground and flat_gap(f,q.at)<=float(q.r) and _on_top(f,q):
			_launch(f,q,false)
	for w: Wizard in court.wizards:
		if not is_instance_valid(w) or not is_instance_valid(w.f) or not is_instance_valid(w.f.torso) or not friend(w.f):
			continue
		if flat_gap(w.f,q.at)>float(q.r):
			q.stood.erase(w.f.get_instance_id())
		elif (_asks(w.f) or _steps_on(w.f,q)) and _on_top(w.f,q):
			_launch(w.f,q,true)


## The raised pad stands on a post: to use it he has to be up there.
func _on_top(f: Fighter,q: Dictionary) -> bool:
	return not q.has("post") or f.torso.global_position.y>q.at.y+float(cfg.post_m)+0.55*f.S


## A solid stub of a pillar with the pad on top. It waits until nobody stands where it comes up.
func _plant(q: Dictionary) -> void:
	for f: Fighter in Growth.bodies():
		if is_instance_valid(f) and is_instance_valid(f.torso) and flat_gap(f,q.at)<0.75:
			return
	var box := BoxShape3D.new()
	box.size = Vector3(1.0,float(cfg.post_m),1.0)
	var b := Breakable.make(court,"","stone",q.at,atan2(flat_aim().x,flat_aim().z),box,UP*float(cfg.post_m)*0.5,[],{},false)
	b.has_chunk_model = false
	b.set_meta(&"cover",true)
	b.broke.connect(func(_b: Breakable) -> void:
		if q in fields:
			finish(q))
	q["post"] = b
	cue("impact_stone",q.at)


func _asks(f: Fighter) -> bool:
	return f.alive and f.jump_t>0.72 and not sinks.has(f.get_instance_id()) and not flights.has(f.get_instance_id()) and is_instance_valid(f.torso) and f.torso.linear_velocity.y>0.24


## His feet came onto the pad: walking, running, landing. (The wall is a curtain of spring, not a floor.)
func _steps_on(f: Fighter,q: Dictionary) -> bool:
	return spec.form!="wall" and f.alive and f.on_ground and f.state=="stand" and not q.stood.has(f.get_instance_id()) and not flights.has(f.get_instance_id()) and not sinks.has(f.get_instance_id())


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null:
		var cell := Plate.pick(f,p,h.point,float(cfg.plate_m)*f.S,false)
		if not cell.is_empty() and current_pad.is_empty():
			springs[h.get_instance_id()] = {"f":f,"p":p,"cell":cell,"until":age+0.21}
		var site := {"pad":current_pad,"foot":ground(at),"off":false}
		proof.record(self,h,f,p,before,site)
	return h


func _fit(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	var id := h.get_instance_id()
	if retired or not springs.has(id):
		return
	var q: Dictionary = springs[id]
	springs.erase(id)
	if h.caster_id!=source.slot or age>=float(q.until) or not is_instance_valid(p) or p.fighter!=f or p.freeze or p.stone:
		return
	# A second receipt cannot strand the first lease on another piece.
	if footings.has(f.get_instance_id()) or used.has(f.get_instance_id()):
		return
	if not eligible(f) or q.f!=f or q.p!=p or result.is_empty() or result.get("blocked",false) or result.get("cocoon",false) or result.get("clot",false):
		return
	# A surviving whole fitting can take the transmutation even when
	# it stopped the wound. No fitting gives a free launch.
	if Plate.take(self,q.cell,true):
		q.until = age+Tuning.f("combo.springboard.life_s")
		q["used"] = false
		footings[f.get_instance_id()] = q
		note("spring_plate",p)


func _under(f: Fighter,_p: VoxelPart,site: Dictionary) -> void:
	if site.off or not eligible(f) or footings.has(f.get_instance_id()):
		return
	var q: Dictionary = site.pad
	if q.is_empty():
		var at: Vector3 = site.foot
		if not at.is_finite() or not _supported(at) or not sees(at+UP*0.12,f.torso.global_position):
			return
		# Match the shared field contract so bots see the same edge as the foot sweep.
		var radius := Tuning.f("alchemy.disc_m")
		q = {"at":at,"r":radius,"radius":radius,"k":1.0,"single":0,"t":age,"seen":{},"frozen":false}
		q["plain"] = true
		fields.append(q)
		present(q)
		if spec.form=="raise":
			q.rise = float(cfg.toss_m)
			q.uses = 1
	elif q not in fields:
		return
	_launch(f,q,false)


## His weight goes down with the floor first. One already leaving it by his own jump is thrown at once.
func _launch(f: Fighter,q: Dictionary,willing: bool) -> void:
	var id := f.get_instance_id()
	if sinks.has(id) or flights.has(id):
		return
	if spec.form=="wall" and not willing or not q.has("sent") or _asks(f):
		_throw(f,q,willing)
		return
	if age<float(again.get(id,-9.0)) or int(q.get("uses",1))<=0 or q.get("pinned",false) or not mobile(f) or f.holding!=null or RuneTrap.has_status(f,"rooted") or f.torso.freeze or (not willing and used.has(id)):
		return
	sinks[id] = {"f":f,"q":q,"willing":willing,"fire":age+float(cfg.sink_s)}
	q["sunk"] = age
	for p: VoxelPart in [f.torso]:
		p.apply_central_impulse(Vector3.DOWN*Knockback.body_mass(f)*float(cfg.sink_mps))
	note("sank",id)
	cue("bubble_in",q.at)


func _sinking() -> void:
	for id: int in sinks.keys():
		var s: Dictionary = sinks[id]
		if not is_instance_valid(s.f) or not s.f.alive or not is_instance_valid(s.f.torso) or s.q not in fields:
			sinks.erase(id)
		elif age>=float(s.fire):
			sinks.erase(id)
			_throw(s.f,s.q,s.willing)


func _throw(f: Fighter,q: Dictionary,willing: bool) -> void:
	var id := f.get_instance_id()
	if (used.has(id) and not willing) or age<float(again.get(id,-9.0)) or int(q.get("uses",1))<=0 or q.get("pinned",false) or not mobile(f) or f.holding!=null or RuneTrap.has_status(f,"rooted") or f.has_meta(&"floor_door_cast") or f.torso.freeze:
		return
	var a := f.torso.global_position
	if not _supported(q.at) or flat_gap(f,q.at)>float(q.r)+0.9 or a.y-q.at.y>2.32*f.S or not sees(q.at+UP*0.13,a):
		return
	var vertical := spec.form!="wall" or willing
	var axis := UP if vertical else flat_aim()
	if not vertical and (a-q.at).dot(axis)<0.0:
		axis = -axis
	if not sees(a,a+axis*0.52):
		return
	var span := float(cfg.lift_s)
	if willing:
		if not friend(f):
			return
		used[id] = true
	else:
		if not eligible(f):
			return
		span = control(f,span)
		if span<=0.0:
			return
	var strength := clampf(sqrt(spec.power*float(q.k)),0.56,1.0)*clampf(home.room.yields(f),0.0,1.0)
	var speed := 0.0
	if vertical:
		# The height is the promise, not one shove: his legs, his weight and what he carries all pull at the start of it.
		var rise := float(q.get("rise",Tuning.f("combo.springboard.rise_m")))*strength*strength
		# (measured from where he stands: a jump of his own does not stack on it)
		if f.stance_h>f.ground_level+0.4:
			rise = maxf(rise*0.5,rise-maxf(0.0,a.y-f.stance_h-0.05))
			# (and one whose knees still give under a landing is thrown as high as one who stood)
			rise += clampf(f.stance_h-0.05-a.y,0.0,0.6)
		speed = sqrt(2.0*f.gravity*rise)
		if speed<0.04:
			return
		var up := speed/f.gravity
		if not f is Creature:
			f.jump_t = maxf(f.jump_t,up)
		flights[id] = {"id":id,"f":f,"q":q,"born":age,"end":age+up*float(cfg.rise_slack)+float(cfg.apex_s),"willing":willing,"peak":-1.0,"top":a.y+rise}
		# Straight up: most of his run stays on the pad, enough of it to carry him over a low cover.
		_kick(f,-f.torso.linear_velocity.slide(UP)*(1.0-float(cfg.carry_k)))
		if spec.form=="rune":
			_kick(f,flat_aim()*float(cfg.arrow_mps))
	else:
		var cap := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
		speed = clampf(Tuning.f("combo.springboard.launch")*strength-f.torso.linear_velocity.dot(axis),0.0,cap)
		if speed<0.04:
			return
		_kick(f,axis*speed)
	if q.has("sent"):
		q.sent[id] = age
		q.uses = int(q.uses)-1
		again[id] = age+Tuning.f("defense.cc_immunity_s")
		if int(q.uses)<=0:
			q.end = minf(float(q.end),age+0.5)
			q["until"] = q.end
	q.pressed = age
	note("spring_jump" if willing else ("pad_up" if vertical else "wall_bank"),speed)
	cue("bubble_out",a)


func _kick(f: Fighter,dv: Vector3) -> void:
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.freeze and not p.severed and p.fighter==f:
			p.apply_central_impulse(p.mass*dv)


## He who used the pad of his own will comes down on his feet: the spring lets him down no faster than a jump of
## his own would, and he holds himself as in one.
func _let_down(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	if age>float(q.down) or not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.freeze or f.on_ground:
		flights.erase(q.id)
		return
	f.jump_t = maxf(f.jump_t,0.2)
	var vy := f.torso.linear_velocity.y
	if vy<-float(cfg.soft_mps):
		_kick(f,UP*minf(-float(cfg.soft_mps)-vy,float(cfg.spring_mps2)*dt))


func _float(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	if q.has("down"):
		_let_down(q,dt)
		return
	if age>=float(q.end) or not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.freeze or not mobile(f) or f.holding!=null or q.q.get("pinned",false) or RuneTrap.has_status(f,"rooted") or not _supported(q.q.at) or (friend(f) if q.willing else eligible(f))==false:
		flights.erase(q.id)
		return
	var a := f.torso.global_position
	var vy := f.torso.linear_velocity.y
	if not sees(a,a+UP*0.48):
		flights.erase(q.id)     # (a roof: he meets it with what he has)
		return
	if q.peak<0.0:
		var want := sqrt(2.0*f.gravity*maxf(0.0,float(q.top)-a.y))
		if want>float(cfg.apex_mps):
			_kick(f,UP*clampf(want-vy,0.0,float(cfg.spring_mps2)*dt))
			return
		q.peak = age
		note("apex",q.id)
	if age-float(q.peak)>float(cfg.apex_s)*Tuning.f("combo.payload_share"):
		if q.willing:
			q["down"] = age+1.6
		else:
			flights.erase(q.id)
		return
	if q.willing:
		f.jump_t = maxf(f.jump_t,0.2)
	# No weight for a moment: whatever pulls him, up or down, is taken off him.
	_kick(f,UP*clampf(-vy,-float(cfg.spring_mps2)*dt,float(cfg.spring_mps2)*dt))


func _remove(q: Dictionary) -> void:
	Plate.release(self,q.cell)
	for id: int in footings.keys():
		if is_same(footings[id],q):
			footings.erase(id)


func _bounce(q: Dictionary,dt: float) -> void:
	if not Plate.live(self,q.cell) or age>=float(q.until) or not eligible(q.f):
		_remove(q)
		return
	var f: Fighter = q.f
	if q.used or not mobile(f) or RuneTrap.has_status(f,"rooted") or f.holding!=null:
		return
	var p: VoxelPart = q.p
	var v := f.torso.linear_velocity.slide(UP)
	if v.length()<0.82:
		return
	var ray := PhysicsRayQueryParameters3D.create(p.global_position,p.global_position+v.normalized()*(p.half_ext.length()+0.052)+v*dt,MASK)
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	if wall.is_empty() or absf(wall.normal.y)>0.32 or v.dot(wall.normal)>=0.0:
		return
	var cap := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
	var impulse := (v.bounce(wall.normal)-v).limit_length(cap)
	_kick(f,impulse)
	q.used = true
	note("plate_bank",impulse)


func travel(dt: float) -> void:
	proof.step(self,_under)
	_sinking()
	for id: int in again.keys():
		if age>=float(again[id]):
			again.erase(id)
			used.erase(id)
	if soles and coat>0.0 and _asks(source):
		var at := ground(source.torso.global_position)
		if at.is_finite():
			used.erase(source.get_instance_id())
			again.erase(source.get_instance_id())      # (his own boots: no two seconds between his own jumps)
			_throw(source,{"at":at,"r":1.22,"k":1.0,"rise":float(_plan()[0])},true)
			if used.has(source.get_instance_id()):
				hops -= 1
				note("hop",hops)
				if hops<=0:
					soles = false
					coat = 0.0
	if spec.form=="wall" and not fields.is_empty():
		_give_back(dt)
	dents = dents.filter(func(d): return age-float(d.born)<0.7)
	for id: int in springs.keys():
		if age>=float(springs[id].until):
			springs.erase(id)
	for q: Dictionary in flights.values():
		_float(q,dt)
	for q: Dictionary in footings.values():
		_bounce(q,dt)


## The springy wall: what slams into it goes back the way it came, a little faster than it came. It does not ask whose it is.
func _give_back(dt: float) -> void:
	var n := flat_aim()
	var side := n.cross(UP)
	var mid := Vector3.ZERO
	for q: Dictionary in fields:
		if q.get("pinned",false):
			return
		mid += q.at/float(fields.size())
	var half := float(cfg.half_m)+0.15
	var tall := 2.35
	var k := float(cfg.bank_k)
	var most := float(cfg.bank_mps)
	var comes := func(at: Vector3,v: Vector3,r: float) -> bool:
		var gap := (at-mid).dot(n)
		var into := v.dot(n)
		return absf((at-mid).dot(side))<half and at.y>mid.y-0.2 and at.y<mid.y+tall and gap*into<0.0 and absf(gap)<absf(into)*dt*1.5+r
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.freeze or age<float(banked.get(f.get_instance_id(),-9.0)):
			continue
		var v := Knockback.com_velocity(f)
		if absf(v.dot(n))<float(cfg.slam_mps) or not comes.call(f.torso.global_position,v,0.34):
			continue
		banked[f.get_instance_id()] = age+0.6
		var back := v.bounce(n)
		var out := back.normalized()*minf(back.length()*k,most)
		if f.state=="down" and is_instance_valid(Knockback.current) and Knockback.current.flights.has(f.get_instance_id()):
			var fl: Dictionary = Knockback.current.flights[f.get_instance_id()]
			fl.v = out
			fl.launch = out
			fl.approach = fl.age
		Push.kick(f,out-v)
		_dent(f.torso.global_position)
		note("bounced",f.get_instance_id())
	for l: RefCounted in Room.moving:
		if not l.done and l.alive() and l.flying and l.vel.length()>1.5 and comes.call(l.mid(),l.vel,l.box.size.length()*0.35):
			l.vel = l.vel.bounce(n).normalized()*minf(l.vel.length()*k,most)
			l.men.clear()
			_dent(l.mid())
			note("bounced_thing",l.b.kind)
	for b: Variant in Breakable.pieces:
		if is_instance_valid(b) and b is RigidBody3D and not b.freeze and b.linear_velocity.length()>2.0 and comes.call(b.global_position,b.linear_velocity,0.15):
			b.linear_velocity = b.linear_velocity.bounce(n).normalized()*minf(b.linear_velocity.length()*k,most)
			_dent(b.global_position)
	for p: SolidPieces.Piece in court.solid.live():
		if p.state==SolidPieces.FLY and not p.energy and not p.has_meta(&"sprung_back") and comes.call(p.pos,p.vel,p.radius+0.05):
			p.set_meta(&"sprung_back",true)
			Room.turn(self,p,p.vel.bounce(n)*minf(k,1.05),_came_back)
			_dent(p.pos)
			note("bounced_shot",p.id)


func _dent(at: Vector3) -> void:
	dents.append({"at":at,"born":age})
	cue("bubble_out",at)


## A shot given back is blind: it strikes whoever is in its way, once, but never the caster of the wall.
func _came_back(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if not hit.get("first",false) or hit.get("curtain",false) or p.ward_hit or hit.get("ward",false) or not is_instance_valid(hit.get("fighter")):
		return
	var f: Fighter = hit.fighter
	if home.can_hit(f) and f!=source and (f is Creature or not friend(f)):
		var h := strike(f,hit.part,hit.at,hit.dir,minf(budget,maxf(p.p0,p.mass_kg*float(hit.speed))),spec.subject)
		if h!=null:
			h.set_meta(&"school_trial",true)
			h.set_meta(&"bone_safe",true)
		note("bounced_hit",f.get_instance_id())


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired or school!="gravity":
		return
	for q: Dictionary in marks+fields:
		if q.at.distance_to(at)<r+float(q.r) and sees(q.at+UP*0.08,at):
			q["pinned"] = true
			note("pinned",q.at)
	for q: Dictionary in flights.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso) and q.f.torso.global_position.distance_to(at)<r+0.85 and sees(at,q.f.torso.global_position):
			flights.erase(q.id)
			note("grounded",q.id)
	if soles and is_instance_valid(source) and is_instance_valid(source.torso) and source.torso.global_position.distance_to(at)<r+1.08 and sees(at,source.torso.global_position):
		soles = false
		note("grounded",source.slot)
	counter(at,r)


func counter(at: Vector3,r: float) -> void:
	for q: Dictionary in footings.values():
		if is_instance_valid(q.p) and q.p.global_position.distance_to(at)<r+0.37 and sees(at,q.p.global_position):
			_remove(q)
	for id: int in proof.pending.keys():
		var q: Dictionary = proof.pending[id]
		if is_instance_valid(q.p) and q.p.global_position.distance_to(at)<r+0.57 and sees(at,q.p.global_position):
			q.site.off = true
			springs.erase(id)


## A pad unmade under him takes the flight with it. One that merely ran out has already thrown him.
func closed(q: Dictionary) -> void:
	if q.has("post") and is_instance_valid(q.post) and not q.post.broken:
		q.post.away()
	if age<float(q.get("until",INF)):
		q["pinned"] = true


func extra() -> bool:
	return not flights.is_empty() or not footings.is_empty() or not proof.pending.is_empty()


func clear_all() -> void:
	proof.pending.clear()
	springs.clear()
	flights.clear()
	sinks.clear()
	for q: Dictionary in footings.values():
		_remove(q)
	if is_instance_valid(court) and is_instance_valid(court.hits):
		if court.hits.landed.is_connected(proof.confirm):
			court.hits.landed.disconnect(proof.confirm)
		if court.hits.landed.is_connected(_fit):
			court.hits.landed.disconnect(_fit)


## The tiles of the floor themselves, turned to violet rubber with their joints in gold: a soft slab with a rounded edge that goes
## down under a foot, snaps up past level, and ripples out.
func _rubber(out: Array,q: Dictionary) -> void:
	var r := float(q.r)
	var step := 0.105 if spec.form in ["bolt","rune","raise"] else 0.135
	var n := ceili(r/step)
	var born := clampf((age-float(q.t))/0.22,0.0,1.0)
	var dying := clampf((float(q.end)-age)/0.3,0.0,1.0)
	var sunk := age-float(q.get("sunk",-9.0))
	var snap := age-float(q.pressed)
	var base := (float(cfg.post_m) if q.has("post") else 0.0)
	var down := smoothstep(0.0,float(cfg.sink_s),sunk) if sunk<float(cfg.sink_s)+0.05 and snap>0.4 else 0.0
	var pinned: bool = q.get("pinned",false)
	for ix in range(-n,n+1):
		for iz in range(-n,n+1):
			var x := ix*step
			var z := iz*step
			var d := Vector2(x,z).length()/r
			if d>born:
				continue
			var h := 0.15*sqrt(maxf(0.0,1.0-d*d*d*d))*dying                # (a cushion with a rounded lip)
			h -= 0.24*down*(1.0-d*d)
			if snap>=0.0 and snap<1.1 and not quiet:
				h += (0.42*(1.0-d*d)*exp(-snap*7.0)+0.09*exp(-snap*3.4)*sin(d*7.0-snap*26.0)*(1.0-d*0.6))
			var wx := (q.at as Vector3).x+x
			var wz := (q.at as Vector3).z+z
			var joint := absf(fposmod(wx,0.52)-0.26)>0.26-step*0.55 or absf(fposmod(wz,0.52)-0.26)>0.26-step*0.55
			var odd := (int(floorf(wx/0.52))+int(floorf(wz/0.52)))%2==0
			var col := GOLD if joint or d>0.93 else (VIOLET if odd else PALE)
			if pinned:
				col = col.lerp(NAVY,0.7)
			out.append(VoxelShape.cube(Vector3(wx,q.at.y+base+maxf(0.012,h),wz),step*1.04,col,0.75 if joint and not pinned else 0.16,0.7,0.6))
	if q.has("post"):
		for i in 5:
			for j in 5:
				for l in 4:
					if i in [0,4] or j in [0,4]:
						out.append(VoxelShape.cube(q.at+Vector3((i-2)*0.2,0.07+l*float(cfg.post_m)/4.0,(j-2)*0.2).rotated(UP,atan2(flat_aim().x,flat_aim().z)),0.198,STEEL if (i+j+l)%3 else NAVY,0.0))
	# Four gold chevrons that point up over it: it can be read from across the yard which way it throws.
	if not pinned and snap>0.6 and spec.form!="rune":
		for j in 4:
			var way := Vector3.RIGHT.rotated(UP,j*PI*0.5+age*0.8)
			var a: Vector3 = q.at+UP*(base+0.42+0.12*sin(age*3.2))+way*r*0.55
			Etch.line(out,a-way.cross(UP)*0.12,a+UP*0.13,0.05,GOLD,1.0)
			Etch.line(out,a+way.cross(UP)*0.12,a+UP*0.13,0.05,GOLD,1.0)


## One sheet of the same rubber, hung upright, that bellies where it is struck.
func _sheet(out: Array) -> void:
	if fields.is_empty():
		return
	var n := flat_aim()
	var side := n.cross(UP)
	var mid := Vector3.ZERO
	var first: Dictionary = fields[0]
	for q: Dictionary in fields:
		mid += q.at/float(fields.size())
	var half := float(cfg.half_m)+0.1
	var step := 0.17
	var up := clampf((age-float(first.t))/0.28,0.0,1.0)*clampf((float(first.end)-age)/0.3,0.0,1.0)
	var pinned: bool = first.get("pinned",false)
	for i in int(half*2.0/step)+1:
		for j in int(2.3/step):
			var x := -half+i*step
			var y := 0.08+j*step
			if y>2.3*up:
				continue
			var at := mid+side*x+UP*y
			var belly := 0.03*sin(x*3.0+y*2.0+age*2.2) if not quiet else 0.0
			for d: Dictionary in dents:
				var gap := at.distance_to(d.at)
				var u := age-float(d.born)
				belly += 0.55*exp(-gap*gap*3.2)*exp(-u*6.0)*cos(u*24.0)
			var joint := i%4==0 or j%4==0 or absf(x)>half-step*0.7
			var col := GOLD if joint else (VIOLET if (int(i/4.0)+int(j/4.0))%2==0 else PALE)
			out.append(VoxelShape.cube(at+n*belly,step*1.03,col.lerp(NAVY,0.7) if pinned else col,0.7 if joint and not pinned else 0.16,0.7,0.6))


func paint(out: Array) -> void:
	var keep := fields      # (the pads have a picture of their own; the shared one would hang feathers over them)
	fields = []
	Etch.paint(self,out)
	fields = keep
	details(out)


func details(out: Array) -> void:
	if not retired and held>=0.0 and not jet.is_empty():
		var gleam_from: Vector3 = jet.from
		var gleam_to: Vector3 = jet.to
		var gleam_axis := gleam_from.direction_to(gleam_to)
		var gleam_span := gleam_from.distance_to(gleam_to)
		var gleam_side := gleam_axis.cross(UP if absf(gleam_axis.y)<0.97 else Vector3.FORWARD).normalized()
		var gleam_steps := clampi(ceili(gleam_span/0.087),1,268)
		var gleam_phase := 0.0 if quiet else age*2.81
		for facet_ix: int in gleam_steps:
			var facet_u := (facet_ix+0.5)/float(gleam_steps)
			var facet_lit := fposmod(facet_u*7.0-gleam_phase,1.0)<0.21
			var facet_p := gleam_from.lerp(gleam_to,facet_u)
			out.append(VoxelShape.cube(facet_p,0.111 if facet_lit else 0.092,Color("fffac7") if facet_lit else Color("769ef8"),1.39 if facet_lit else 0.81))
		# A stopped ray folds back against the pane. Open air gets no impact burst.
		var gleam_hit: Dictionary = jet.get("hit",{})
		if gleam_hit.get("ward",false) and gleam_span>0.24:
			for fold_side: int in [-1,1]:
				for fold_ix: int in 4:
					var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
					out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
	if spec.form=="wall":
		_sheet(out)
	else:
		for q: Dictionary in fields:
			_rubber(out,q)
	for q: Dictionary in flights.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			var a: Vector3 = q.f.torso.global_position
			for i in 5:
				var d := Vector3.RIGHT.rotated(UP,i*TAU/5.0+(0.0 if quiet else age)*1.18)
				var p := a+d*0.31
				Etch.line(out,p-UP*0.55,p-UP*0.13,0.058,LILAC,1.3)
	for q: Dictionary in footings.values():
		if Plate.live(self,q.cell):
			var point: Vector3 = q.p.to_global(q.cell.lp)
			Etch.line(out,point-UP*0.17,point+UP*0.17,0.072,STEEL,1.07)

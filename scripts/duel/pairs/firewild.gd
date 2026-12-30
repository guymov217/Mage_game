extends "res://scripts/duel/pairs/wildfire.gd"
## Only Fire-first Burst, Beam and Imbue live here. All five original
## endings still use Wildfire. The spark is already in the new shoots.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Forms := preload("res://scripts/duel/pairs/pair_forms.gd")
var receipts := {}
var lash_trace := {}
var _given := {}
var knot: Grip
var return_to := {}
var latched: Fighter


var singed := {}


func strike(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,j: float,school: String,kind := "blunt",hot := 0.0) -> HitEvent:
	if _new_shoot():
		return super(f,p,at,way,j,school,kind,hot)
	if not _live_limb(f,p):
		return null
	var id := f.get_instance_id()
	var left := maxf(0.0,budget-float(_given.get(id,0.0)))
	if left<=0.0:
		return null
	var before: int = int(f.visual.cell_count()) if f is Creature else 0
	var point := p.to_global(p.to_local(at).clamp(-p.half_ext,p.half_ext))
	var h := super(f,p,point,way,minf(left,j),school,kind,hot)
	if h==null:
		return null
	_given[id] = budget-left+h.momentum()
	h.set_meta(&"school_trial",true)
	if spec.form in ["wall","raise"] and not singed.has(id):
		if not court.hits.landed.is_connected(_landed):
			court.hits.landed.connect(_landed)
		receipts[h.get_instance_id()] = {"f":f,"p":p,"d":way,"before":before,"until":age+0.24,"h":h}
	return h


func _scorch_feet() -> void:
	if spec.form!="wall":
		super()
		return
	if roots.burning==0 or retired:
		return
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or not _can_touch(f) or f.in_air() or blocked.has(f.get_instance_id()):
			continue
		if f is Creature and home.room.scorches():
			if int(burnt.get(f.get_instance_id(),0))<int(cfg.licks_max):
				_scorch_beast(f)
			continue
		if singed.has(f.get_instance_id()) or struck.has(f.get_instance_id()):
			continue
		for foot: Vector3 in Growth.feet(f):
			var i := roots.fire_at(foot,float(cfg.lick_m))
			if i<0:
				continue
			var p := brushes(f,foot,0.28)
			if not _live_limb(f,p):
				continue
			var at := p.to_global(p.to_local(foot).clamp(-p.half_ext,p.half_ext))
			var away := (foot-roots.pos[i]).slide(UP).normalized()
			if away.is_zero_approx():
				away = flat_aim()
			var d := (away+UP*1.16).normalized()
			if warded(f,d,at,"fire"):
				break
			var hit := strike(f,p,at,d,budget*float(cfg.fire_k)/float(cfg.licks_max),"fire","burn",float(cfg.lick_heat)*float(share.get("fire",0.0)))
			if hit!=null:
				# The first real spark can singe the contacted toe. The
				# hopping reaction adds no second hit or knockdown.
				hit.set_meta(&"bone_safe",true)
				Forms.eats(hit,0.046)
				burnt[f.get_instance_id()] = 1
				note("licked",burnt.size())
			break


func _new_shoot() -> bool:
	return spec.form in ["burst","beam","imbue"]


func _can_touch(f: Fighter) -> bool:
	return not retired and Garden.opponent(self,f) and f.alive and not f.is_queued_for_deletion() and is_instance_valid(f.torso) and court.is_ancestor_of(f)


func _live_limb(f: Fighter,p: VoxelPart) -> bool:
	return _can_touch(f) and is_instance_valid(p) and p.fighter==f and p.is_inside_tree() and not p.missing and not p.severed and not p.stone and not p.freeze


func _paid(res: Dictionary) -> bool:
	return not res.is_empty() and not res.get("stone",false) and not res.get("blocked",false) and not res.get("clot",false) and not res.get("stopped",false) and not res.get("cocoon",false) and not res.get("stone",false) and not res.get("deflected",false)


func _thorn(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,share_k: float) -> void:
	if not _live_limb(f,p) or struck.has(f.get_instance_id()) or warded(f,d,at,"fire"):
		return
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := strike(f,p,at,d,budget*share_k*(0.57 if p==f.head else 1.0),"fire","stab",heat*share_k)
	if h==null:
		return
	_given[f.get_instance_id()] = h.momentum()
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	Forms.eats(h,minf(0.076,_girth()*0.47))
	receipts[h.get_instance_id()] = {"f":f,"p":p,"d":d,"before":before,"until":age+0.24,"h":h}
	if spec.form=="imbue" and not f is Creature and is_instance_valid(court.solid):
		court.solid.after_strike(h,p,{"mat":"wood_stake","school":"nature","form":"imbue","cast":cast_id,"caster":source,
			"owner_id":get_instance_id(),"kind":"point","size_m":0.124,"thick_m":0.046,"mass_kg":minf(0.074,h.mass_kg),
			"cubes":[VoxelShape.cube(Vector3.ZERO,0.066,Color("743223"),0.0),VoxelShape.cube(Vector3.BACK*0.059,0.048,Color("f86119"),1.46),
			VoxelShape.cube(Vector3(0.029,0.02,0.086),0.035,Color("ffca51"),2.4),VoxelShape.cube(Vector3.FORWARD*0.05,0.042,Color("36211e"),0.0)]})
	note("contact",p)


func _landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or not receipts.has(h.get_instance_id()) or f is Creature:
		return
	var q: Dictionary = receipts[h.get_instance_id()]
	receipts.erase(h.get_instance_id())
	if q.f==f and q.p==p and _paid(res):
		_answer(q)


func _answer(q: Dictionary) -> void:
	if age>float(q.until) or not is_instance_valid(q.f) or not is_instance_valid(q.p) or not _live_limb(q.f,q.p) or q.h.caster_id!=source.slot:
		return
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var dir: Vector3 = q.d
	var recoil := float(cfg.recoil_mps)
	if not _new_shoot():
		var id := f.get_instance_id()
		if singed.has(id):
			return
		singed[id] = true
		recoil = minf(recoil*0.59,2.25)
		note("hot_foot" if spec.form=="wall" else "log_recoil",p.part_name)
	if spec.form=="beam":
		recoil *= 0.25
		if not whip.is_empty() and latched==f and not f is Creature and not DuelWard.covers(f,dir):
			knot = hold(f,p.global_position,float(cfg.grip_burn_s),_knot([p]))
			if knot!=null:
				knot.burn()
				note("gripped",f)
	elif spec.form=="imbue":
		note("returned",f.get_instance_id())
	var fire := {"kind":"flame","climb_s":float(cfg.climb_s),"burn_s":float(cfg.robe_burn_s),"linger_s":float(cfg.robe_char_s)}
	pay_off_at(f,dir,recoil,fire,"fire",p,q.h.point)
	note("pressure",f.get_instance_id())
	cue("wildfire_blast",p.global_position)


func _resolve() -> void:
	for key: int in receipts.keys():
		var q: Dictionary = receipts[key]
		if age>float(q.until) or not is_instance_valid(q.f) or not _can_touch(q.f):
			receipts.erase(key)
		elif q.f is Creature and trial_id>0 and q.f.last_spell_id==trial_id and q.f.visual.cell_count()<int(q.before):
			receipts.erase(key)
			_answer(q)


## Each billowing seed grows on a visible, dry tile. The crown has
## gaps by stairs, behind cover and on wet boards. No persistent trap.
func burst() -> void:
	court.hits.landed.connect(_landed)
	var start_at := source.torso.global_position
	var center := ground(start_at+(ev.lock_point-start_at).slide(UP).limit_length(float(cfg.burst_reach_m)))
	if not center.is_finite() or not sees(start_at,center+UP*0.11):
		return
	var radius := spec.radius_m*float(cfg.burst_k)
	var heart := roots.add(center+UP*0.035,-1,_girth())
	if not roots.ignite(heart):
		note("damp")
		return
	for branch in 13:
		var a := TAU*float(branch)/13.0
		var d := Vector3(cos(a),0,sin(a))
		var prev := heart
		for k in 4:
			var u := float(k+1)*0.25
			var floor_at := ground(center+d.rotated(UP,0.37*u)*radius*u,0.36)
			if not floor_at.is_finite() or absf(floor_at.y-center.y)>float(cfg.step_up_m) or not sees(center+UP*0.12,floor_at+UP*0.12):
				break
			prev = roots.add(floor_at+UP*0.04,prev,_girth()*(1.0-0.42*u))
			if not roots.ignite(prev):
				break
			if k==3:
				var barbed := roots.pos[prev]+UP*(0.23+0.1*cos(4.0*a))-d*0.11
				if sees(roots.pos[prev],barbed):
					roots.ignite(roots.add(barbed,prev,_girth()*0.48))
	cue("root_burst",center)
	note("crown",center)
	for f: Fighter in others():
		if not _can_touch(f) or f.in_air():
			continue
		var p := Growth.lowest(f)
		if not _live_limb(f,p):
			continue
		var foot := ground(p.global_position)
		if not foot.is_finite() or absf(foot.y-center.y)>float(cfg.step_up_m) or home.soaked(foot):
			continue
		var offset := (foot-center).slide(UP)
		if offset.length()>radius or not sees(center+UP*0.12,foot+UP*0.12) or not sees(foot+UP*0.05,p.global_position):
			continue
		var outward := offset.normalized() if offset.length()>0.20 else flat_aim()
		if warded(f,flat_aim(),p.global_position,"fire"):
			continue
		var seed := roots.add(foot+UP*0.052,heart,_girth())
		if roots.ignite(seed):
			var way := (outward+UP*float(cfg.heave_up)).normalized()
			_thorn(f,p,p.global_position,way,float(cfg.fire_k))


## Wildfire makes a live whip and a travelling fuse. Fire first starts
## alight. Its tip cannot use beam_contact's extra search margin as reach.
func beam() -> void:
	court.hits.landed.connect(_landed)
	super()
	fuse.clear()
	for i: int in roots.pos.size():
		if not roots.ignite(i):
			_drop_vine("wet")
			return


func _drop_vine(reason: String) -> void:
	lash_trace.clear()
	if is_instance_valid(knot) and not knot.done:
		knot.release(reason)
	if not whip.is_empty():
		whip.clear()
		roots.fall(1.2)
		note("slack",reason)


func _swing(dt: float) -> void:
	if retired or not is_instance_valid(source) or not source.alive or age>=spec.duration_s or (ev.held_fn.is_valid() and not ev.held_fn.call()):
		_drop_vine("released")
		return
	var hand := ev.caster.tip()
	var aim := ev.aim_dir
	if ev.aim_fn.is_valid():
		aim = ((ev.aim_fn.call() as Vector3)-hand).normalized()
	if not aim.is_finite() or aim.is_zero_approx():
		_drop_vine("released")
		return
	var full := minf(by_size("whip_m"),float(whip.len)+float(cfg.whip_mps)*dt)
	whip.len = full
	var hit := SpellPhysics.beam_contact(hand,hand+aim*full,source)
	if not hit.is_empty() and hand.distance_to(hit.at)>full+0.001:
		hit.clear()
	var end: Vector3 = hand+aim*full if hit.is_empty() else hit.at
	lash_trace = {"from":hand,"to":end,"hit":hit}
	for i: int in roots.pos.size():
		var u := float(i)/float(roots.pos.size()-1)
		var twist := aim.cross(UP).normalized()*sin(19.0*age-u*7.1)+UP*cos(17.0*age-8.1*u)*0.67
		roots.pos[i] = hand.lerp(end,u)+twist*0.071*sin(u*PI)
		if roots.state[i]!=Growth.BURN:
			_drop_vine("spent")
			return
	var f: Fighter = hit.get("fighter")
	if bool(whip.grip):
		if not is_instance_valid(latched) or f!=latched or not _can_touch(f) or hit.get("ward",false):
			_drop_vine("parted")
		return
	if hit.is_empty():
		return
	if f==null:
		var wood := Growth.fuel_of(hit.collider)
		if wood!=null and court.is_ancestor_of(wood):
			roots._catch(wood,end,roots.pos.size()-1)
			if roots.props_lit.has(wood.pid):
				note("kindling",wood.pid)
				_drop_vine("fuel")
		return
	if not _live_limb(f,hit.part):
		return
	latched = f
	whip.grip = true
	_thorn(f,hit.part,end,aim,float(cfg.fire_k))
	if blocked.has(f.get_instance_id()):
		_drop_vine("ward")


## One real blow or grab breaks a plate. Resolve the return on a later
## tick to avoid re-entering HitQueue, allowing a screen or dodge to win.
func imbue() -> void:
	court.hits.landed.connect(_landed)
	super()
	lasting = true
	coat.left = 1


func _coat_struck(h: HitEvent,f: Fighter,part: VoxelPart,res: Dictionary) -> void:
	if retired or coat.is_empty() or int(coat.left)<=0 or age>float(coat.until) or f!=source or not is_instance_valid(part) or not _paid(res):
		return
	if h.wet>0.4:
		coat.left = 0
		note("damp")
		return
	if h.caster_id==source.slot and int(h.get_meta(&"attacking_creature",0))==0:
		return
	_reserve_reply(Forms.coat_hit(h,part.global_position))


func _reserve_reply(reply: Dictionary) -> void:
	for f: Fighter in others():
		if Forms.coat_from(f,reply) and _can_touch(f):
			coat.left = 0
			return_to = {"f":f,"receipt":reply}
			note("shed",f.get_instance_id())
			return


func _wear(dt: float) -> void:
	if int(coat.left)>0 and age<=float(coat.until) and is_instance_valid(source.grabbed_by):
		# Social owns a Fighter, some controllers report its Wizard.
		# Ignore a stale wrapper or a hand currently gripping someone else.
		var holder: Node = source.grabbed_by
		if holder is Wizard:
			var hand := (holder as Wizard).f
			if is_instance_valid(hand) and hand.holding is Dictionary:
				var part: VoxelPart = hand.holding.get("part")
				if is_instance_valid(part) and part.fighter==source and not part.missing and not part.severed:
					holder = hand
		if holder is Fighter:
			_reserve_reply(Forms.coat_grab(holder,source.torso.global_position))
	if int(coat.left)<=0 and is_instance_valid(coat.vox):
		coat.vox.queue_free()
	super(dt)


func _reply() -> void:
	var q := return_to
	return_to = {}
	if not is_instance_valid(q.f) or not Forms.coat_from(q.f,q.receipt) or not _can_touch(q.f):
		return
	var f: Fighter = q.f
	var at := source.torso.global_position
	var target := brushes(f,at,by_size("whip_m")) if f is Creature else f.torso
	if not _live_limb(f,target):
		return
	var toward := target.global_position-at
	if toward.length()<0.02 or toward.length()>by_size("whip_m"):
		return
	var hit := SpellPhysics.beam_contact(at,at+toward,source)
	if hit.get("fighter")!=f or not _live_limb(f,hit.part) or at.distance_to(hit.at)>by_size("whip_m"):
		return
	var d := toward.normalized()
	cue("root_snap",at)
	var parent_node := -1
	for i in 12:
		var point := at.lerp(hit.at,float(i)/11.0)
		parent_node = roots.add(point,parent_node,_girth()*0.52)
		if not roots.ignite(parent_node):
			roots.fall(0.5)
			return
	roots.fall(0.5)
	_thorn(f,hit.part,hit.at,d,float(cfg.coat_k))


func step(dt: float) -> void:
	if not _new_shoot():
		_resolve()
		super(dt)
		return
	if retired or not is_instance_valid(source) or not source.alive:
		if not retired:
			retire()
		roots.tick(dt)
		return
	_resolve()
	if not return_to.is_empty():
		_reply()
	if not whip.is_empty():
		_swing(dt)
	if not coat.is_empty():
		_wear(dt)
	roots.tick(dt)
	if not _withered and whip.is_empty() and coat.is_empty() and roots.burning==0 and age>float(cfg.wither_s):
		_wither()


func water(at: Vector3,r: float) -> void:
	if not _new_shoot():
		super(at,r)
		return
	if r<=0.0:
		return
	if roots.douse(at,r)>0:
		note("doused",roots.doused)
		_drop_vine("wet")
		cue("steam_hiss",at)
	if spec.form=="imbue" and is_instance_valid(source) and is_instance_valid(source.torso) and source.torso.global_position.distance_to(at)<=r+0.22:
		if not coat.is_empty():
			coat.left = 0
		return_to.clear()
		note("damp")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	if not _new_shoot():
		super(a,b,r)
		return
	if roots.cut(a,b,r)>0:
		_drop_vine("cut")
		note("cut",roots.cut_n)
		cue("root_snap",b)


func retire() -> void:
	if _new_shoot():
		if is_instance_valid(court) and is_instance_valid(court.hits):
			if court.hits.landed.is_connected(_landed):
				court.hits.landed.disconnect(_landed)
			if court.hits.landed.is_connected(_coat_struck):
				court.hits.landed.disconnect(_coat_struck)
		_drop_vine("retired")
		receipts.clear()
		return_to.clear()
		if not coat.is_empty() and is_instance_valid(coat.vox):
			coat.vox.queue_free()
		coat.clear()
	super()


func over() -> bool:
	if _new_shoot() and (not receipts.is_empty() or not return_to.is_empty() or (is_instance_valid(knot) and not knot.done)):
		return false
	return super()

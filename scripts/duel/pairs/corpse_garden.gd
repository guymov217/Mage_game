extends "res://scripts/duel/pairs/marrow_cast.gd"
## A bloom spends an identified severed limb or the torso of an actual
## corpse. The same source cannot pay for a second flower. Pollen uses
## the local smoke mask and its ownership-aware clean-up.
const Bank := preload("res://scripts/duel/pairs/powder_bank.gd")
const Mask := preload("res://scripts/duel/pairs/mist_glass.gd")
const LIME := Color("caef43")
const VIOLET := Color("975ddb")
const PETAL := Color("edb7ee")
const MOSS := Color("598532")
var clouds := []
var veils := {}
var veiled := {}
var poisoned := {}
var snares := []
var grabbed := 0
var scan_at := 0.0


func start() -> void:
	rig_role = 3
	tint = VIOLET if spec.subject=="necromancy" else MOSS
	super()


func release_look() -> Dictionary:
	return {"chunks":[Fingers.IVORY,MOSS,VIOLET],"sparks":[LIME,PETAL],"light":LIME,"n":13}


func _open(q: Dictionary) -> void:
	q.t = age
	q["end"] = age+float(cfg.zone_s)
	q["measure"] = 1.0
	q["peak"] = float(q.r)
	fields.append(q)
	_stage(q)
	_sweep(q)
	setup_site(q)
	note("landed",q.at)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var f: Fighter = null
		if source.grabbed_by is Wizard:
			f = source.grabbed_by.f
		elif source.grabbed_by is Fighter:
			f = source.grabbed_by
		if _live_foe(f):
			grabbed = f.get_instance_id()
			_reply = coat_grab(f,source.torso.global_position)
			coat = 0.0
			note("shed")
	super()


func stock_along(a: Vector3,b: Vector3,r: float) -> Array:
	var bodies := Growth.bodies()
	var director := court.get_node_or_null("CreatureDirector") as CreatureDirector
	if director!=null:
		for dead: Creature in director.fallen:
			if is_instance_valid(dead) and dead not in bodies:
				bodies.append(dead)
	var choices := []
	for f: Fighter in bodies:
		if not is_instance_valid(f):
			continue
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or not court.is_ancestor_of(p) or (not p.severed and (f.alive or p!=f.torso)):
				continue
			var token := {"part":p,"piece":null}
			var at := Fingers.position(token)
			if not at.is_finite() or Fingers.buried(self,at):
				continue
			var nearest := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(at,a,b)
			var distance := at.distance_to(nearest)
			if distance>r or not sees(nearest+UP*0.11,at+UP*0.081):
				continue
			token["at"] = at
			token["gap"] = distance
			token["along"] = nearest
			choices.append(token)
	choices.sort_custom(func(x: Dictionary,y: Dictionary):return x.gap<y.gap)
	return choices


func _snare(f: Fighter,p: VoxelPart,anchor: Vector3,span: float,host: Guard=null) -> bool:
	if not _live_foe(f) or used.has(f.get_instance_id()) or not mobile(f) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return false
	if not anchor.is_finite() or Tuning.i("combo.summon_control_hits" if host!=null else "combo.zone_control_hits")<1:
		return false
	span *= clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.057:
		return false
	used[f.get_instance_id()] = true
	var g := hold(f,anchor,span,{"limbs":[p],"colors":[MOSS,VIOLET,PETAL],"turns":2.14,"width_m":0.061})
	if g==null:
		return false
	snares.append({"g":g,"p":p,"f":f,"at":anchor,"born":age,"host":host})
	if host!=null:
		host.chain = g
	note("caught",f.get_instance_id())
	cue("root_grab",p.global_position)
	return true


func _release(q: Dictionary,reason: String) -> void:
	snares.erase(q)
	if is_instance_valid(q.g) and not q.g.done:
		q.g.release(reason)


func _puff(at: Vector3,r: float,span: float,only := 0) -> Dictionary:
	var q := {"at":at,"r":r,"born":age,"end":age+span,"clear":false,"only":only}
	clouds.append(q)
	cue("steam_hiss",at)
	return q


func _clear_cloud(q: Dictionary,reason: String) -> void:
	q.clear = true
	clouds.erase(q)
	Bank.release(self)
	note(reason,q.at)


func _toxin(q: Dictionary,f: Fighter) -> void:
	# Give the cloud a visible first breath. The poison must never be
	# coalesced with the spear's pending hit in the same physics tick.
	if q.only==0 and age-float(q.born)<float(cfg.pollen_s):
		return
	if not _live_foe(f) or (q.only!=0 and q.only!=f.get_instance_id()) or not Bank.overlap(self,q,skin_at(f,q.at),0.0):
		return
	var id := f.get_instance_id()
	var receipt: Dictionary = poisoned.get(id,{"next":0.0,"count":0})
	if age<float(receipt.next) or int(receipt.count)>=(1 if q.only!=0 else int(cfg.ticks)):
		return
	var p := brushes(f,q.at,q.r)
	if not is_instance_valid(p):
		return
	var at := p.to_global(p.to_local(q.at).clamp(-p.half_ext,p.half_ext))
	if not Bank.overlap(self,q,at,0.0):
		return
	var d: Vector3 = (at-q.at).slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	var h := blow(f,p,at,d,budget*float(cfg.toxin_k),"nature","blunt")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.toxin_m))
	receipt.next = age+float(cfg.tick_s)
	receipt.count += 1
	poisoned[id] = receipt
	if receipt.count==1:
		Bank._dim(self,f)
		if veils.has(id) and is_instance_valid(veils[id].veil):
			(veils[id].veil.material_override as ShaderMaterial).set_shader_parameter("rime",LIME)
		if not told.has("pressure") or told.pressure!=id:
			pay_off(f,d,0.68/maxf(0.1,Tuning.f("knockback.gain_hit")),Anatomy.print_of(),"nature")
	note("poisoned",id)
	note("ticks",receipt.count)


func _after_guard(dt: float) -> void:
	for q: Dictionary in snares.duplicate():
		if not is_instance_valid(q.g) or q.g.done or not _live_foe(q.f) or not is_instance_valid(q.p) or q.p.severed or q.p.missing:
			_release(q,"lost")
	for q: Dictionary in clouds.duplicate():
		if age>=float(q.end):
			_clear_cloud(q,"settled")
	if not clouds.is_empty() and age>=scan_at:
		scan_at = age+float(cfg.read_s)
		for q: Dictionary in clouds:
			for f: Fighter in others():
				_toxin(q,f)
	Bank.release(self)
	grow(dt)


func grow(_dt: float) -> void: pass
func uproot() -> void: pass


func extra() -> bool:
	return not snares.is_empty() or not clouds.is_empty() or not veils.is_empty() or super()


func _leave() -> void:
	for q: Dictionary in snares.duplicate():
		_release(q,"retired")
	clouds.clear()
	Mask.release(self,true)
	uproot()


func gust(at: Vector3,r: float) -> void:
	if not retired:
		for q: Dictionary in clouds.duplicate():
			if Bank.overlap(self,q,at,r):
				_clear_cloud(q,"scattered")


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in clouds.duplicate():
		if Bank.overlap(self,q,at,r):
			_clear_cloud(q,"burnt")
	for q: Dictionary in snares.duplicate():
		if q.at.distance_to(at)<=r+0.34 or (is_instance_valid(q.p) and at.distance_to(q.p.global_position)<=r+0.17):
			_release(q,"burnt")
	disperse(at,r)


func head(out: Array,at: Vector3,k: float,closed: float,light: Color,teeth: bool) -> void:
	if k<0.005:
		return
	var side := flat_aim().cross(UP)
	for i in 9:
		var d := side.rotated(UP,TAU*i/9.0)
		var root := at+d*0.087*k
		var bend := root+(d*(0.232-0.104*closed)+UP*(0.082+0.148*closed))*k
		var tip := bend+(d*(0.184-0.369*closed)+UP*(0.114+closed*0.091))*k
		Anatomy.bone(out,root,bend,0.143*k,VIOLET)
		Anatomy.bone(out,bend,tip,0.136*k,light)
		if teeth:
			Anatomy.bone(out,tip,tip+(UP-d)*0.094*k,0.055*k,Fingers.IVORY)
		else:
			out.append(VoxelShape.cube(bend+UP*0.108*k,0.096*k,LIME,0.9))
	out.append(VoxelShape.cube(at+UP*0.086*k,0.232*k,LIME if not teeth else Color("982e62"),0.42))


func _extras(out: Array) -> void:
	for q: Dictionary in clouds:
		var phase := clampf((age-float(q.born))/0.27,0.06,1.0)
		var fade := clampf((float(q.end)-age)/0.24,0.0,1.0)
		for i in 54:
			var a := i*2.39+(0.0 if quiet else age*0.31)
			var y := fposmod(i*0.417+(0.0 if quiet else age*0.18),1.0)
			var d := Vector3(cos(a),y-0.39,sin(a))
			var p: Vector3 = q.at+d*float(q.r)*phase*(0.21+0.67*rnd(i,5))
			out.append(VoxelShape.cube(p,(0.049 if i%3 else 0.143)*fade,LIME if i%3 else MOSS,0.43))
	for q: Dictionary in snares:
		if is_instance_valid(q.p):
			Anatomy.bone(out,q.at,q.p.global_position,0.107,MOSS)

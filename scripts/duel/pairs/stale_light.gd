extends "res://scripts/duel/pairs/relay_light.gd"
## Only rendering and AI observations consult the buffer. Physics, aim,
## the viewer's own body and spells, camera, HUD and sound stay current.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffbe0")
const GOLD := Color("ffb643")
const BLUE := Color("73d5e7")
const KEY := &"stale_viewer"
const LIMB := &"stale_limb"
const SOLID := &"stale_solid"
const SPELL := &"stale_spell"
var viewers := {}
var tape := {}
var marked := {}
var shown := {}
var reply := {}
var local: Fighter
var next_sample := 0.0
var quiet := false


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[GOLD,WHITE],"light":GOLD,"sparks":[BLUE,WHITE],"n":14}


func _claim(f: Fighter) -> void:
	if f.has_meta(KEY) or f.state!="stand" or is_instance_valid(f.grabbed_by) or Knockback.guarded(f):
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var span := Tuning.f("combo.stale_light.duration_s")*clampf(home.room.dazes(f),0.0,1.0)
	if span<Tuning.f("combo.stale_light.lag_s") or not RuneTrap.claim_control(f,span):
		return
	f.set_meta(KEY,self)
	viewers[f.get_instance_id()] = {"f":f,"end":age+span}
	if is_instance_valid(court.caster) and is_instance_valid(court.caster.wizard) and court.caster.wizard.f==f and not quiet:
		local = f
		court.solid.set_meta(SOLID,self)
		court.set_meta(SPELL,self)
	note("delayed",f.get_instance_id())


func focus(hit: Dictionary,_at: Vector3,d: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not is_instance_valid(f) or not is_instance_valid(p) or p.fighter!=f or struck.has(f.get_instance_id()):
		return
	if f is Creature:
		if int(f.memory.get("summoner",-1))==source.slot:
			return
	elif friend(f):
		return
	var h := skin_hit(f,p,d,float(cfg.hit_k)*k,GOLD)
	if h==null:
		return
	h.heat = 0.2
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	_claim(f)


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


func _save(key: String,value: Variant) -> void:
	if not tape.has(key) and tape.size()>=int(cfg.tracks):
		return
	var frames: Array = tape.get(key,[])
	if frames.is_empty() or age-float(frames.back().t)>=float(cfg.read_s)-0.00001:
		frames.append({"t":age,"value":value})
		tape[key] = frames
	while frames.size()>1 and float(frames[1].t)<=age-Tuning.f("combo.stale_light.lag_s"):
		frames.pop_front()


func _read(key: String,fallback: Variant) -> Variant:
	var frames: Array = tape.get(key,[])
	return fallback if frames.is_empty() else frames[0].value


func old_point(observer: Fighter,f: Fighter) -> Vector3:
	var at := f.torso.global_position
	if observer==f or not viewers.has(observer.get_instance_id()):
		return at
	var old: Vector3 = _read("f%d"%f.get_instance_id(),at)
	if old.distance_to(at)>float(cfg.warp_m) or not sees(observer.torso.global_position,old) or not sees(observer.torso.global_position,at):
		return at
	return old


func old_shot(observer: Fighter,p: SolidPieces.Piece) -> Vector3:
	if p.caster==observer or not viewers.has(observer.get_instance_id()):
		return p.pos
	var xf: Transform3D = _read("p%d"%p.id,Transform3D(p.basis,p.pos))
	return xf.origin


func _viewer_current() -> bool:
	if retired or not is_instance_valid(local) or not local.alive or not viewers.has(local.get_instance_id()):
		return false
	if not is_instance_valid(court) or not is_instance_valid(court.caster):
		return false
	var seat: CasterInput = court.caster
	if not is_instance_valid(seat.wizard) or seat.wizard.f!=local or not is_instance_valid(seat.cam):
		return false
	# A spectator or replay camera can take the same viewport before
	# the mark expires. No other viewer should inherit this delay.
	return seat.cam.current and seat.cam.wizard==seat.wizard and not (is_instance_valid(court.hud) and court.hud.reduce_motion)


func old_pose(p: VoxelPart,current: Transform3D) -> Transform3D:
	if not _viewer_current() or not is_instance_valid(local.torso) or p.fighter==local or not is_instance_valid(p.fighter) or p.severed or p.missing:
		return current
	var xf: Transform3D = _read("l%d"%p.get_instance_id(),current)
	if not shown.has(p.fighter.get_instance_id()) or xf.origin.distance_to(current.origin)>float(cfg.warp_m):
		return current
	return xf


func old_flight(p: SolidPieces.Piece,current: Transform3D) -> Transform3D:
	if not _viewer_current() or p.caster==local or not is_instance_valid(local.torso):
		return current
	var xf: Transform3D = _read("p%d"%p.id,current)
	if not sees(local.torso.global_position,current.origin) or not sees(local.torso.global_position,xf.origin):
		return current
	return xf


func old_spell(c: Node,points: Array) -> Array:
	if not _viewer_current() or c.source==local or c==self or points.size()>int(cfg.max_cells):
		return points
	var key := "s%d"%c.get_instance_id()
	var saved: Array = tape.get(key,[])
	if saved.is_empty() or age-float(saved.back().t)>=float(cfg.read_s):
		_save(key,points.duplicate())
	return _read(key,points)


func _record() -> void:
	shown.clear()
	for key: String in tape.keys():
		if age-float(tape[key].back().t)>Tuning.f("combo.stale_light.lag_s")+0.15:
			tape.erase(key)
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or not is_instance_valid(f.torso) or not court.is_ancestor_of(f.torso):
			continue
		_save("f%d"%f.get_instance_id(),f.torso.global_position)
		if f==local or not is_instance_valid(local) or not is_instance_valid(local.torso):
			continue
		# Per-rig sight checks run at the sampling cadence. Limb drawing
		# can then use the same decision across every display frame.
		var at := local.torso.global_position
		var old: Vector3 = _read("f%d"%f.get_instance_id(),f.torso.global_position)
		if not sees(at,old) or not sees(at,f.torso.global_position):
			continue
		shown[f.get_instance_id()] = true
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing:
				p.set_meta(LIMB,self)
				marked[p.get_instance_id()] = p
				_save("l%d"%p.get_instance_id(),p.global_transform)
	for p: SolidPieces.Piece in court.solid.pieces:
		if p.in_flight():
			_save("p%d"%p.id,court.solid.world_xform(p,false))


func _erase(item: Variant,key: StringName) -> void:
	if is_instance_valid(item) and item.has_meta(key) and item.get_meta(key)==self:
		item.remove_meta(key)


func _restore() -> void:
	for p: VoxelPart in marked.values():
		_erase(p,LIMB)
	marked.clear()
	shown.clear()
	if is_instance_valid(court):
		_erase(court.solid,SOLID)
		_erase(court,SPELL)
	local = null


func _clear(id: int) -> void:
	var q: Dictionary = viewers[id]
	_erase(q.f,KEY)
	if not is_instance_valid(local) or q.f==local:
		_restore()
	viewers.erase(id)
	if viewers.is_empty():
		tape.clear()


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	super(dt)
	_answer()
	for id: int in viewers.keys():
		var q: Dictionary = viewers[id]
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.f.torso):
			_clear(id)
	if not viewers.is_empty() and age>=next_sample:
		_record()
		next_sample = age+float(cfg.read_s)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school!="chaos":
		return
	for id: int in viewers.keys():
		var q: Dictionary = viewers[id]
		if is_instance_valid(q.f) and is_instance_valid(brushes(q.f,at,r)) and sees(q.f.torso.global_position,at):
			_clear(id)
			note("cleared",id)


func busy() -> bool:
	return super() or not viewers.is_empty() or not reply.is_empty()


func _clean() -> void:
	for id: int in viewers.keys():
		_clear(id)
	_restore()
	reply.clear()
	tape.clear()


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


func _dial(out: Array,a: Vector3,t: float) -> void:
	var front := flat_aim()
	for i in 12:
		var d := UP.rotated(front,TAU*i/12.0)
		out.append(VoxelShape.cube(a+d*0.26,0.068,WHITE if i%3==0 else GOLD,1.17))
	for i in 2:
		var arm := UP.rotated(front,TAU*(t-i*Tuning.f("combo.stale_light.lag_s")))
		Ink.line(out,a,a+arm*0.21,0.064,BLUE if i else GOLD,1.17)


func paint(out: Array) -> void:
	paint_light(out,GOLD)
	var t := 0.0 if quiet else age
	for p: Vector3 in posts:
		_dial(out,p+UP*1.14,t)
		Ink.line(out,p,p+UP*2.05,0.056,GOLD,0.78)
	if lamp.is_finite():
		_dial(out,lamp,t)
	if not trap.is_empty():
		_dial(out,trap.at+UP*0.34,t)
	if halo.is_finite():
		_dial(out,halo,t)
	if coat>0.0 and is_instance_valid(source):
		_dial(out,source.torso.global_position+flat_aim().cross(UP)*0.46,t)
	for q: Dictionary in viewers.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			_dial(out,q.f.torso.global_position+UP*0.87,t)

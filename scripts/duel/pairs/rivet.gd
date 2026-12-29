extends "res://scripts/duel/pairs/pair_forms.gd"
## Ice + Telekinesis. The fingers press the tail of a shard, never the
## victim. A flush white rivet is vulnerable only to a blow on that part.
const Seal := preload("res://scripts/duel/pairs/rivet_seal.gd")
const Art := preload("res://scripts/duel/pairs/rivet_art.gd")
var seals: Array[Seal] = []
var pending: Array[Dictionary] = []
var panels: Array[Dictionary] = []
var post := Vector3.INF
var jet := {}
var tails: Array[Dictionary] = []
var _next := 0.0
var _fan_taken := false
var _line: Seal
var _one := false
var _answer := {}


func start() -> void:
	court.hits.landed.connect(_landed)
	court.solid.contacted.connect(_monster_contact)
	super()


func release_look() -> Dictionary:
	return {"chunks":Art.ICE,"sparks":[Art.WHITE,Art.CYAN],"light":Art.CYAN,"n":15}


func busy() -> bool:
	return not _answer.is_empty() or not seals.is_empty() or not pending.is_empty() or not panels.is_empty() or post.is_finite() or not tails.is_empty()


func _launch(at: Vector3, dir: Vector3, share_k: float) -> void:
	if dir.is_zero_approx():
		return
	var p := throw_body("ice",budget*float(cfg.carrier_k)*share_k,_contact,Art.dart,at,dir,float(cfg.shard_mps))
	if p != null:
		p.can_sever = false
		p.kind = "stab"
	cue("ice_grow",at)


func bolt() -> void:
	_launch(ev.tip,ev.aim_dir,1.0)


func burst() -> void:
	for i in range(-1,2):
		_launch(ev.tip,ev.aim_dir.rotated(UP,i*deg_to_rad(float(cfg.fan_deg))),1.0/3.0)


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if f != null and (spec.form != "burst" or not _fan_taken):
		_fan_taken = _drive(f,hit.part,hit.at,hit.dir)
	else:
		cue("ice_crack",hit.at)
		splash(hit.at,hit.get("normal",UP),12,2.9,0.071,Art.ICE,0.63,1.0)


func beam() -> void:
	super()
	cue("ice_grow",ev.tip)


## Additional teeth go into the same wound, in one row. They neither
## renew its expiry nor add another delayed burst to the victim.
func _stitch() -> void:
	if jet.is_empty() or jet.hit.is_empty() or held < _next:
		return
	var f: Fighter = jet.hit.get("fighter")
	var p: VoxelPart = jet.hit.get("part")
	if f == null or p == null or not home.can_hit(f) or friend(f) or DuelDodge.passing(f):
		return
	_next = held+float(cfg.beam_every_s)
	if warded(f,jet.dir,jet.to,"ice"):
		return
	if not _one:
		if _drive(f,p,jet.to,jet.dir,0.66):
			_line = seals.back()
			_one = true
		return
	if _line == null or not _line.holds() or _line.part != p or _line.pins >= int(cfg.beam_n) or _line.flush:
		return
	var t := _line.on.frame()
	var at := t.origin+t.basis.x*(0.053*_line.pins)
	_stab(f,p,at,jet.dir,0.34/maxi(1,int(cfg.beam_n)-1))
	_line.pins += 1
	note("row",_line.pins)


func _nearest_part(f: Fighter, at: Vector3, kind: String) -> VoxelPart:
	if f is Creature:
		return brushes(f,at,99.0)
	var nearest: VoxelPart
	var best := INF
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		var name_ := String(p.part_name)
		if kind == "hand" and not name_.begins_with("forearm"):
			continue
		if kind == "calf" and not name_.begins_with("shin"):
			continue
		if kind == "wound" and p.bleed+p.artery <= 0.0:
			continue
		var d := p.global_position.distance_squared_to(at)
		if d < best and sees(at,p.global_position):
			best = d
			nearest = p
	return nearest


func _prick(f: Fighter, p: VoxelPart, from: Vector3) -> bool:
	if p == null or not sees(from,skin_at(f,from) if f is Creature else p.global_position):
		return false
	var at := skin_at(f,from) if f is Creature else p.global_position
	var way := from.direction_to(at)
	if way.is_zero_approx():
		way = flat_aim()
	if not f is Creature:
		at = _comes_in(p,at,way)
	return _drive(f,p,at,way)


func nova() -> void:
	var origin := source.torso.global_position
	for q: Array in near(origin,float(cfg.nova_m)):
		var f: Fighter = q[0]
		var p := _nearest_part(f,origin,"wound")
		if p == null:
			p = q[2]
		if _prick(f,p,origin):
			note("found",String(p.part_name))
	splash(origin,UP,22,3.25,0.104,Art.ICE,0.51,1.0)
	cue("ice_grow",origin)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at,minf(spec.radius_m,float(cfg.rune_m)))
		cue("ice_grow",at)


func raise() -> void:
	post = spot_ahead()
	if post.is_finite():
		lasting = true
		cue("ice_grow",post)


func _fire_post() -> void:
	var tip := post+UP*float(cfg.post_y)
	var best := float(cfg.post_m)
	var aim := Vector3.INF
	for f: Fighter in others():
		var at := skin_at(f,tip)
		var d := tip.distance_to(at)
		if not friend(f) and d < best and sees(tip,at):
			best = d
			aim = at
	if not aim.is_finite():
		return
	var dir := tip.direction_to(aim)
	if dir.is_zero_approx():
		dir = flat_aim()
	_launch(tip,dir,1.0)
	post = Vector3.INF
	note("fired",tip)


func wall() -> void:
	lasting = true
	var width := 2.0*float(cfg.wall_half_m)/(int(cfg.wall_n)-1)
	for foot: Vector3 in row(int(cfg.wall_n),float(cfg.wall_half_m)):
		var b := StaticBody3D.new()
		b.collision_layer = VoxelPart.LAYER_WORLD
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(width,float(cfg.wall_tall_m),0.20)
		cs.shape = shape
		b.add_child(cs)
		add_child(b)
		b.global_transform = Transform3D(Basis.looking_at(flat_aim(),UP),foot+UP*shape.size.y*0.5)
		panels.append({"body":b,"at":b.global_position,"size":shape.size})
	if not panels.is_empty():
		cue("ice_grow",panels[0].at)


func _clear_panel(b: Dictionary) -> void:
	b.body.collision_layer = 0
	b.body.queue_free()
	panels.erase(b)


func _studs() -> void:
	for f: Fighter in others():
		if friend(f) or struck.has(f.get_instance_id()) or DuelDodge.passing(f):
			continue
		for b: Dictionary in panels.duplicate():
			var mid: Vector3 = b.at
			var a := skin_at(f,mid)
			var local: Vector3 = b.body.to_local(a)
			if absf(local.x) > float(b.size.x)*0.5 or absf(local.z) > float(cfg.touch_m) or absf(local.y) > float(b.size.y)*0.5:
				continue
			var way := flat_aim()
			if (f.torso.global_position-mid).dot(way) < 0.0:
				way = -way
			var from := mid+way*0.14
			# Open this panel before testing the hand, even for the creature
			# already touching the post. Other walls keep their collision.
			var ray := PhysicsRayQueryParameters3D.create(from,a,MASK)
			ray.exclude = [b.body.get_rid()]
			if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				continue
			_clear_panel(b)
			var hand := _nearest_part(f,from,"hand")
			if hand != null and (f is Creature or hand.global_position.distance_to(from) < float(cfg.touch_m)+0.45):
				_prick(f,hand,from)
			splash(from,way,11,1.8,0.093,Art.ICE,0.4,1.0)
			break


func imbue() -> void:
	set_coat(func(h: HitEvent, p: VoxelPart) -> void:
		if retired:
			return
		coat = 0.0
		note("shed")
		cue("ice_crack",p.global_position)
		splash(p.global_position,-h.velocity.normalized(),11,3.0,0.089,Art.ICE,0.54,1.0)
		for f: Fighter in others():
			if f.slot != h.caster_id or friend(f):
				continue
			var hand := _nearest_part(f,p.global_position,"hand")
			if hand != null and hand.global_position.distance_to(p.global_position) < float(cfg.coat_m):
				_answer = {"f":f,"p":hand,"at":p.global_position}
			break)
	cue("ice_grow",ev.tip)


func _stab(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float) -> bool:
	var h := blow(f,p,at,dir,budget*float(cfg.stab_k)*k,"ice","stab")
	if h == null:
		return false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"rivet",cast_id)
	h.set_meta(&"wsz",0.62)
	KnockbackModel.set_push(h,0.22)
	eats(h,float(cfg.point_m))
	if not f is Creature:
		ClothLayer.frost(f,p,at,0.74)
	return true


func _drive(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k := 1.0) -> bool:
	if not is_instance_valid(f) or not f.alive or not home.can_hit(f) or friend(f) or DuelDodge.passing(f):
		return false
	if not is_instance_valid(p) or p.severed or p.missing or struck.has(f.get_instance_id()):
		return false
	var dir := way.normalized() if way.length() > 0.001 else flat_aim()
	if warded(f,dir,at,"ice") or not _stab(f,p,at,dir,k):
		return false
	note("stabbed",String(p.part_name))
	var out := dir.slide(UP).normalized()
	pay_off(f,out if not out.is_zero_approx() else flat_aim(),float(cfg.recoil_mps),
		{"kind":"frost","climb_s":0.17,"burn_s":0.31,"linger_s":1.28,"top":0.61},"ice")
	if p.has_meta(Seal.MARK):
		return false
	var s := Seal.new(f,p,at,-dir)
	seals.append(s)
	lasting = true
	note("lodged",String(p.part_name))
	cue("hand_close",at)
	return true


func _unseal(s: Seal, reason: String) -> void:
	if s.done:
		return
	if s.holds():
		var at := s.on.at()
		splash(at,s.on.out(),9,1.65,0.057,Art.ICE,0.48,1.0)
		cue("steam_hiss" if reason == "melted" else "hand_out",at)
	s.end(false,reason == "healed")
	seals.erase(s)
	note(reason,String(s.part.part_name) if is_instance_valid(s.part) else "")


func _snap(s: Seal) -> void:
	s.close()
	var at := s.on.at()
	var out := s.on.out()
	tails.append({"at":at+out*0.19,"vel":out*1.34+UP*1.43,"dir":out,"t":0.0})
	cue("ice_crack",at)
	splash(at,out,8,1.6,0.052,Art.ICE,0.84,1.0)
	note("sealed",String(s.part.part_name))


## HitQueue drains synchronously. Save the burst until the next physics
## step, after the triggering blow, and close the trigger immediately.
func _trigger(s: Seal, J: float) -> void:
	if not s.flush or not s.holds() or J <= 0.0:
		return
	var at := s.on.at()
	var out := s.on.out()
	s.end(true)
	seals.erase(s)
	pending.append({"f":s.f,"part":s.part,"local":s.part.to_local(at),"n":s.part.global_basis.inverse()*out,"J":J})
	note("burst",String(s.part.part_name))


func _landed(h: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary) -> void:
	if retired or h.get_meta(&"rivet",-1) == cast_id:
		return
	for s: Seal in seals.duplicate():
		if s.f != f or s.part != part or not s.live():
			continue
		if h.school == "fire" or h.heat > 0.0:
			_unseal(s,"melted")
		elif h.school == "life" and SpellHits.teammate(h.caster_id,f):
			_unseal(s,"healed")
		elif h.kind == "blunt" and not res.get("clot",false):
			_trigger(s,h.momentum())


## A story projectile uses the director's creature lane, not HitQueue.
func _monster_contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or p.ward_hit or not hit.get("first",false) or not hit.get("fighter") is Creature:
		return
	for s: Seal in seals.duplicate():
		if s.f == hit.fighter and s.part == hit.part and s.live():
			if p.school == "fire":
				_unseal(s,"melted")
			elif p.kind == "blunt":
				_trigger(s,float(hit.get("J",0.0)))


func _splinter(e: Dictionary) -> void:
	if not is_instance_valid(e.f) or not e.f.alive or not home.can_hit(e.f) or not is_instance_valid(e.part) or e.part.severed or e.part.missing:
		return
	var p: VoxelPart = e.part
	var at := p.to_global(e.local)
	var out: Vector3 = p.global_basis*e.n
	var J := minf(float(cfg.burst_k)*budget,float(e.J)*float(cfg.burst_mult))
	var h := blow(e.f,p,at,-out,J,"ice","stab")
	if h != null:
		h.set_meta(&"rivet",cast_id)
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		h.set_meta(&"wsz",0.74)
		eats(h,float(cfg.burst_m)*sqrt(clampf(J/maxf(0.1,budget*float(cfg.burst_k)),0.0,1.0)))
		note("splintered",J)
	splash(at,out,25,4.1,0.073,Art.ICE,1.08,1.0)
	if p.bleed > 0.0:
		splash(at,out,7,2.8,0.045,Art.RED)
	cue("ice_crack",at)


func _cleanup() -> void:
	for s: Seal in seals:
		s.end()
	seals.clear()
	pending.clear()
	_answer = {}


func _exit_tree() -> void:
	_cleanup()
	super()


func work(dt: float) -> void:
	if retired or not is_instance_valid(source) or not source.alive:
		_cleanup()
		retired = true
		coat = 0.0
		held = -1.0
		trap = {}
	if retired or age > spec.duration_s:
		post = Vector3.INF
		for b: Dictionary in panels.duplicate():
			_clear_panel(b)
	if not _answer.is_empty():
		if is_instance_valid(_answer.f) and is_instance_valid(_answer.p):
			_prick(_answer.f,_answer.p,_answer.at)
		_answer = {}
	for e: Dictionary in pending.duplicate():
		pending.erase(e)
		_splinter(e)
	jet = stream(dt)
	if not jet.is_empty():
		_stitch()
	if age >= float(cfg.arm_s):
		if post.is_finite():
			_fire_post()
		if not panels.is_empty():
			_studs()
		if not trap.is_empty():
			var victim := sprung()
			if victim != null:
				var at: Vector3 = trap.at+UP*0.13
				_prick(victim,_nearest_part(victim,at,"calf"),at)
				splash(at,UP,12,2.4,0.078,Art.ICE,0.76,1.0)
				trap = {}
	for s: Seal in seals.duplicate():
		if not s.holds() or not home.can_hit(s.f):
			_unseal(s,"loose")
			continue
		s.t += dt
		if not s.flush and s.t >= float(cfg.clamp_s):
			_snap(s)
		if s.t >= float(cfg.clamp_s)+float(cfg.plug_s):
			_unseal(s,"expired")
	for q: Dictionary in tails.duplicate():
		q.t += dt
		q.vel -= UP*9.8*dt
		q.at += q.vel*dt
		if float(q.t) > 0.51:
			tails.erase(q)


func arcane(at: Vector3, r: float) -> void:
	for s: Seal in seals.duplicate():
		if not s.flush and s.holds() and s.on.at().distance_to(at) < r+0.32 and sees(at,s.on.at()):
			_unseal(s,"interrupted")


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) < r+p.radius and sees(at,p.pos):
			p.state = SolidPieces.GONE
			note("thawed",p.pos)
			splash(p.pos,UP,14,1.8,0.073,Art.ICE,0.25,1.0)
	for s: Seal in seals.duplicate():
		if s.holds() and s.on.at().distance_to(at) < r+0.13 and sees(at,s.on.at()):
			_unseal(s,"melted")
	for b: Dictionary in panels.duplicate():
		if (b.at as Vector3).distance_to(at) < r+0.45:
			_clear_panel(b)
	if post.is_finite() and near_flat(post,at,r+0.24):
		post = Vector3.INF
	if not trap.is_empty() and near_flat(trap.at,at,r+float(trap.r)):
		trap = {}


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at,at,trap.r):
		return trap.at
	for b: Dictionary in panels:
		if near_flat(b.at,at,float(cfg.touch_m)):
			return b.at
	return post if post.is_finite() and near_flat(post,at,float(cfg.post_m)) else Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self,out)
	if not retired and held>=0.0 and not jet.is_empty():
		const IceLine := preload("res://scripts/duel/pairs/wing_etch.gd")
		var frost_tip: Vector3 = jet.from
		var frost_mark: Vector3 = jet.to
		for segment in 9:
			IceLine.line(out,frost_tip.lerp(frost_mark,segment/9.0),frost_tip.lerp(frost_mark,(segment+1)/9.0),0.082,Color("a2eaff"),1.09)


func glows() -> Array:
	for s: Seal in seals:
		if s.live() and s.on.holds():
			return [{"at":s.on.at(),"c":Art.WHITE if s.flush else Art.CYAN,"e":0.61 if s.flush else 1.1,"r":1.8}]
	return []

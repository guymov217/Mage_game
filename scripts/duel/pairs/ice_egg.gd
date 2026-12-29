extends "res://scripts/duel/pairs/bound_ice.gd"
## The wound is the incubator. A wizard's egg is an actual spent socket,
## a creature's is a live deforming cell. Neither survives a lost anchor.
const Runner := preload("res://scripts/duel/pairs/field_runner.gd")
const Cover := preload("res://scripts/duel/pairs/fold_cover.gd")
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const SHELL := Color("69e5f7")
const EYE := Color("ffbd58")
const WING := Color("31445c")
var eggs := []
var checks := []
var nests := []
var pets := []
var opened := {}
var reply := {}
var cover: Cover
var burst_no := 0
var quiet := false


const Arrival := preload("res://scripts/duel/pairs/forge_contact.gd")


# Validate a reserved Story impact again when the room resolves it.
# The impulse was budgeted at launch. Do not charge it a second time.
func eligible(f: Fighter) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not f.alive or f.untouchable:
		return false
	return Arrival.other_side(self,f) and home.can_hit(f) and not DuelDodge.passing(f) and not blocked.has(f.get_instance_id())


func _trial_section(h: HitEvent,f: Fighter) -> VoxelPart:
	var stamp: Dictionary = h.get_meta(&"forge_arrival",{})
	if trial_id<=0 or stamp.get("trial")!=trial_id or stamp.get("target")!=f.get_instance_id() or int(stamp.get("status",0))<=0:
		return null
	var limb := stamp.get("receiver") as VoxelPart
	if not is_instance_valid(limb) or limb.fighter!=f or limb.severed or limb.missing or not Arrival.other_side(self,f):
		return null
	return limb


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	cover = Cover.new(self)
	super()


func _allowed(f: Fighter) -> bool:
	return is_instance_valid(f) and f.alive and super(f) and (not f is Creature or int(f.memory.get("summoner",-1))!=source.slot)


func _launch(dir: Vector3,k: float) -> void:
	var p := throw_body("ice",budget*k,_impact.bind(k),_shell_flight,ev.tip,dir,float(cfg.bolt_mps))
	if p==null:
		return
	p.hits = p.bounces+1
	p.g = 0.0
	p.g_after = 0.0
	p.kind = "stab"
	p.mass_kg = float(cfg.body_kg)*k
	p.heat = -1.0
	p.can_sever = false
	p.set_meta(&"bound_share",k)


func _shell_flight(t: float,speed: float) -> Array:
	var out := Art.flight(t,speed,true,quiet)
	for i in 7:
		var v := UP.rotated(Vector3.FORWARD,TAU*i/8.0+(0.0 if quiet else t*3.7))
		out.append(VoxelShape.cube(Vector3.BACK*0.27+v*0.197,0.125,EYE if i==0 else WING,0.46))
	return out


func can_bite(f: Fighter,single := 0) -> bool:
	return _allowed(f) and (single==0 or single==f.get_instance_id()) and left_for(f)>0.08


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,post := {}) -> bool:
	if not super(f,p,at,d,k,post):
		return false
	note("pressure",f.get_instance_id())
	return true


func _wand(f: Fighter) -> int:
	if f is Creature:
		return -1
	var hand: Caster = home.room.hand(f.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.input) or not is_instance_valid(hand.wizard) or hand.wizard.f!=f:
		return -1
	# A bare off-hand from a lost wand can cast. It did not actually
	# take the weapon and must not spend the manual tear.
	var wand := hand.wizard.held_wand()
	if not is_instance_valid(wand) or wand!=hand.wizard._wand or wand.holder!=f:
		return -1
	return hand.input.wand_hand()


func _sliver(scale: float) -> Array:
	var out := []
	for j in 7:
		var a := Vector3.BACK*(j-3)*0.032*scale
		for i in range(-1,2):
			var r := (0.011+0.006*j)*scale
			out.append(VoxelShape.cube(a+Vector3.RIGHT*i*r,maxf(0.032*scale,r),WING if i==0 and j in [3,4] else SHELL,0.48))
		out.append(VoxelShape.cube(a+UP*0.036*scale,0.023*scale,Art.WHITE,0.91))
	return out


func bind_part(f: Fighter,p: VoxelPart,h: HitEvent,_post: Dictionary) -> void:
	if not _live(p) or p.fighter!=f:
		return
	if f is Creature:
		if trial_id>0:
			h.set_meta(&"gauge_body",true)
			Arrival.ticket(self,h,f,p)
			checks.append({"f":f,"p":p,"h":h,"until":age+0.26})
		return
	var scale := 0.79 if spec.form=="burst" else 1.0
	var opts := {"mat":"ice_shard","school":"ice","form":spec.form,"cast":cast_id,"caster":source,"owner_id":get_instance_id(),
		"kind":"stab","size_m":0.202*scale,"thick_m":0.053*scale,"mass_kg":0.067*scale,"cubes":_sliver(scale)}
	var direction := h.velocity.normalized()
	var side := direction.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var other := direction.cross(side)
	var piece: SolidPieces.Piece
	for shift: Vector3 in [Vector3.ZERO,side*0.037,-side*0.037,other*0.038,-other*0.038]:
		piece = court.solid.embed_spent(opts,p,h.point+shift,direction)
		if piece!=null:
			break
	if piece==null:
		note("empty_wound",p)
		return
	# The paid hatch clock replaces ordinary ice's passive melting clock.
	# Physical shake-out, eviction, limb loss and a hand swap remain valid.
	piece.out_at = INF
	piece.set_meta(&"egg_owner",get_instance_id())
	_store(f,p,piece,null)


func _store(f: Fighter,p: VoxelPart,piece: SolidPieces.Piece,link: Lodged) -> void:
	ClothLayer.frost(f,p,p.global_position,0.32)
	var delay := Tuning.f("combo.ice_egg.hatch_s")
	if spec.form=="burst":
		delay += burst_no*float(cfg.extra_s)
		burst_no += 1
	var q := {"f":f,"p":p,"piece":piece,"link":link,"hand":_wand(f),"born":age,"due":age+delay,
		"hot":false,"cold":spec.form=="beam","until":age+delay+float(cfg.grace_s)}
	eggs.append(q)
	note("egg",p)
	cue("ice_grow",p.global_position)


func _fixed(q: Dictionary) -> bool:
	if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or not _live(q.p) or q.p.fighter!=q.f or not court.is_ancestor_of(q.p):
		return false
	if q.link!=null:
		return q.link.holds()
	var p: SolidPieces.Piece = q.piece
	return p in court.solid.pieces and p.state==SolidPieces.LODGED and p.part==q.p and p.fighter==q.f and p.get_meta(&"egg_owner",-1)==get_instance_id()


func _point(q: Dictionary) -> Vector3:
	return q.link.at() if q.link!=null else court.solid.world_xform(q.piece).origin


func _remove(q: Dictionary,loose := false) -> void:
	eggs.erase(q)
	if q.link!=null:
		q.link.gone = true
		return
	var piece: SolidPieces.Piece = q.piece
	if piece.get_meta(&"egg_owner",-1)!=get_instance_id():
		return
	piece.remove_meta(&"egg_owner")
	if piece.state!=SolidPieces.LODGED:
		return
	if loose and _live(piece.part) and piece.part.is_inside_tree():
		court.solid._fall_out(piece,true)
	else:
		piece.state = SolidPieces.GONE


func _pull(q: Dictionary) -> void:
	var at := _point(q)
	var outward: Vector3 = court.solid.world_xform(q.piece).basis.z
	_remove(q,true)
	var h := blow(q.f,q.p,at,outward,budget*float(cfg.tear_k),"ice","cut")
	if h!=null:
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.tear_m))
		note("torn",q.p)
	cue("ice_crack",at)
	note("pulled",at)


func _hatch(at: Vector3,id: int,hot: bool,anchor: VoxelPart = null) -> bool:
	var foot := ground(at)
	if not foot.is_finite() or not sees(foot+UP*0.116,at):
		return false
	var body := Runner.new()
	var hp := float(cfg.hp)*Tuning.f("combo.payload_share")*(float(cfg.warm_k) if hot else 1.0)
	if not body.unfold(self,foot,flat_aim(),float(cfg.pet_s),id,spec.form=="burst",hp):
		body.free()
		return false
	body.mode = "pounce"
	body.route = {"hot":hot,"limb":anchor}
	if is_instance_valid(anchor):
		# Unfold at this wound, not at today's nearest opponent.
		var mouth := at-flat_aim()*0.195-UP*0.27
		if body.clear_line(at,mouth+UP*0.27):
			body.global_position = mouth
		body.ready_at = age
	body.direction = flat_aim()
	splash(at,UP,16,2.75,0.073,Art.COLD,0.56)
	cue("ice_crack",at)
	note("hatched",body.get_instance_id())
	note("health",body.hp)
	return true


func _incubate() -> void:
	for w: Dictionary in checks.duplicate():
		if age>w.until or not is_instance_valid(w.f) or not is_instance_valid(w.p) or not _allowed(w.f) or not _live(w.p):
			checks.erase(w)
			continue
		var beast := w.f as Creature
		var limb := _trial_section(w.h,beast)
		if limb==null:
			continue
		checks.erase(w)
		var link := Lodged.new(beast,limb,w.h.point,w.h.normal)
		if link.holds():
			_store(beast,link.part,null,link)
	for q: Dictionary in eggs.duplicate():
		if not _fixed(q):
			_remove(q)
			note("lost")
			continue
		var hand := _wand(q.f)
		if int(q.hand)>=0 and hand>=0 and hand!=int(q.hand):
			_pull(q)
			continue
		if q.cold:
			if held>=0.0 and not q.hot:
				continue
			q.cold = false
			q.due = age
			q.until = age+float(cfg.grace_s)
		if age<q.due:
			continue
		if age>=q.until:
			_remove(q,true)
			note("unhatched")
		elif can_bite(q.f) and Runner.Slots.enough(self) and _hatch(_point(q),q.f.get_instance_id(),q.hot,q.p):
			_remove(q)


func _nest(at: Vector3,r: float,wall_: bool) -> void:
	if not at.is_finite() or not sees(ev.tip,at+UP*0.32):
		return
	nests.append({"at":at,"r":r,"due":age+float(cfg.arm_s),"hot":false,"wall":wall_,"built":false,
		"body":null,"until":age+float(cfg.nest_s),"open":false})


func wall() -> void:
	for at: Vector3 in row(int(cfg.post_n),float(cfg.half_m)):
		_nest(at,float(cfg.wall_reach_m),true)


func raise() -> void:
	_nest(spot_ahead(),float(cfg.raise_m),true)


func nova() -> void:
	for a: Vector3 in ring(7,float(cfg.ring_m)):
		_nest(a,float(cfg.nova_m),false)


func _spring() -> void:
	if trap.is_empty() or age<trap.arm:
		return
	for f: Fighter in others():
		if not can_bite(f) or f.in_air() or flat_gap(f,trap.at)>trap.r or not sees(trap.at+UP*0.127,skin_at(f,trap.at)):
			continue
		if trap.get("step",0)!=f.get_instance_id():
			trap["step"] = f.get_instance_id()
			return
		if _hatch(trap.at+UP*0.138,f.get_instance_id(),false):
			note("sprung",f)
			trap.clear()
		return
	trap.erase("step")


func _guards() -> void:
	var lost := cover.step()
	for q: Dictionary in nests.duplicate():
		if age>q.until:
			nests.erase(q)
			continue
		if age<q.due:
			continue
		if q.wall and not q.built:
			q.built = true
			var h := 1.72 if spec.form=="raise" else 1.18
			q.body = cover.plant(q.at,Vector3(0.68,h,0.68),true)
		if q.at in lost:
			q.open = true
		var id := 0
		var best := float(q.r)
		for f: Fighter in others():
			if not can_bite(f) or opened.has(f.get_instance_id()) or f.in_air():
				continue
			var dist := flat_gap(f,q.at)
			if dist>best:
				continue
			var axis := ((skin_at(f,q.at) as Vector3)-(q.at as Vector3)).slide(UP).normalized()
			var start: Vector3 = q.at+UP*0.213+axis*(0.491 if is_instance_valid(q.body) else 0.0)
			if sees(start,skin_at(f,start)):
				best = dist
				id = f.get_instance_id()
		if not q.open and id==0:
			continue
		if not Runner.Slots.enough(self):
			continue
		for entry: Dictionary in cover.blocks.duplicate():
			if entry.b==q.body:
				cover.dismiss(entry)
				q.open = true
				note("cracked",q.at)
				break
		if _hatch(q.at+UP*0.21,id,q.hot):
			if id!=0:
				opened[id] = true
			nests.erase(q)


func glacier_cover() -> bool:
	return cover!=null and cover.active()


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if coat>0.0 and not retired and h.kind!="burn" and h.momentum()>0.0:
		coat = 0.0
		note("shed")
		reply = coat_hit(h,p.global_position if is_instance_valid(p) else source.torso.global_position)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Wizard or source.grabbed_by is Fighter):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for f: Fighter in others():
		if not can_bite(f) or not coat_from(f,reply):
			continue
		var p := brushes(f,reply.at,float(cfg.coat_m))
		if p!=null and sees(reply.at,p.global_position):
			_hatch(p.global_position,f.get_instance_id(),false,p)
		break
	reply.clear()


func _bite(body: Runner,q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not can_bite(f,body.prey) or not _live(p) or p.fighter!=f:
		return
	if warded(f,body.face,q.at,"ice"):
		body.retire("repelled")
		return
	var power := Tuning.f("combo.payload_share")*(float(cfg.warm_k) if body.route.hot else 1.0)
	var h := blow(f,p,q.at,body.face,budget*float(cfg.bite_k)*power,"ice","cut")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.bite_mouth)*sqrt(clampf(spec.power,0.37,1.32)))
	pay_off(f,body.face,float(cfg.kick_mps)*power/maxf(0.1,Tuning.f("knockback.gain_hit")),Art.pay(true),"ice")
	note("bite",p)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	body.snap = age
	body.mode = "spent"
	body.until = age+0.286


func _chase(body: Runner,dt: float) -> void:
	if body.mode=="spent" or age<body.ready_at:
		return
	var p: VoxelPart = body.route.limb if is_instance_valid(body.route.limb) else null
	if _live(p) and is_instance_valid(p.fighter) and can_bite(p.fighter,body.prey):
		var at := body.global_position+UP*0.27
		var point := p.to_global(p.to_local(at).clamp(-p.half_ext,p.half_ext))
		if point.distance_to(at)<float(cfg.bite_m) and body.clear_line(at,point):
			_bite(body,{"f":p.fighter,"p":p,"at":point})
			return
	var q := body.target(float(cfg.seek_m),true)
	if q.is_empty():
		return
	if q.gap<=float(cfg.bite_m):
		_bite(body,q)
		return
	var delta := ((q.at as Vector3)-body.global_position).slide(UP)
	body.face = delta.normalized()
	var end := body.floor_at(body.global_position+delta.limit_length(dt*float(cfg.pounce_mps)))
	if end.is_finite():
		body.move_and_collide(end-body.global_position)


func tend(dt: float) -> void:
	_answer()
	_incubate()
	_guards()
	for body: Runner in pets.duplicate():
		if age>=body.until:
			body.retire("expired")
		else:
			_chase(body,dt)


func repel(body: Runner) -> void:
	body.retire("scared")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="psychic":
		return
	for body: Runner in pets.duplicate():
		if body.global_position.distance_to(at)<=r and body.clear_line(body.global_position+UP*0.23,at):
			repel(body)


func dissolve(at: Vector3,r: float,fire: bool) -> void:
	for q: Dictionary in eggs.duplicate():
		if not _fixed(q) or (_point(q).distance_to(at)>r and brushes(q.f,at,r)==null):
			continue
		if fire:
			q.hot = true
			q.due = age
			q.until = age+float(cfg.grace_s)
			note("early",q.p)
		else:
			_remove(q,true)
	for q: Dictionary in nests:
		if fire and q.at.distance_to(at)<r+0.89:
			q.hot = true
			q.open = true


func waiting() -> bool:
	return not eggs.is_empty() or not checks.is_empty() or not nests.is_empty() or not pets.is_empty() or not reply.is_empty() or glacier_cover()


func retire() -> void:
	if retired:
		return
	super()
	for q: Dictionary in eggs.duplicate():
		_remove(q,true)
	for body: Runner in pets.duplicate():
		if is_instance_valid(body):
			body.retire()
	nests.clear()
	checks.clear()
	reply.clear()
	if cover!=null:
		cover.close()


func _exit_tree() -> void:
	retire()
	super()


func _shell(out: Array,a: Vector3,k: float,opening: float) -> void:
	for i in 8:
		var v := Vector3.RIGHT.rotated(UP,TAU*i/8.0)
		var mid := a+v*(0.081+opening*0.033)*k
		Line.line(out,mid,a+UP*0.142*k+v*opening*0.07*k,0.044*k,SHELL if i%2 else Art.WHITE,0.79)
		Line.line(out,mid,a-UP*0.083*k,0.041*k,Art.BLUE,0.56)
	out.append(VoxelShape.cube(a,0.129*k,WING,0.0))
	out.append(VoxelShape.cube(a+UP*0.075*k,0.054*k,EYE,1.34))


func paint(out: Array) -> void:
	super(out)
	cover.paint(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in eggs:
		if _fixed(q):
			_shell(out,_point(q),1.18,clampf(1.0-(float(q.due)-age),0.0,1.0))
	for q: Dictionary in nests:
		var at: Vector3 = q.at+UP*0.185
		if is_instance_valid(q.body):
			at += UP*0.61-flat_aim()*0.321
		_shell(out,at,1.81,0.22+0.19*sin(t*6.0))
	for body: Runner in pets:
		var a := body.global_position+UP*0.264
		var d := body.face
		var side := d.cross(UP)
		out.append(VoxelShape.cube(a,0.279,WING,0.0))
		for s: float in [-1.0,1.0]:
			out.append(VoxelShape.cube(a+d*0.135+side*0.087*s+UP*0.067,0.069,EYE,1.04))
			for j in 4:
				var root := a-d*j*0.053
				var tip := root+side*s*(0.16+0.063*j)+UP*(0.071*j+0.08*sin(t*17.3))
				Line.line(out,root,tip,0.067,SHELL if j%2 else Art.WHITE,0.43)
			Line.line(out,a+side*s*0.093,a+d*0.319-UP*0.053+side*s*0.039,0.059,Art.WHITE,0.72)

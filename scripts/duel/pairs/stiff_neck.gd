extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Psychic then Ice. The body turns like a statue and exposes a visible
## neck joint. Camera, pen, Ward, spell direction and movement intent
## remain the player's. No stored turn or kick on release.
const Art := preload("res://scripts/duel/pairs/frost_ruff.gd")
const Seam := preload("res://scripts/duel/pairs/frost_seam.gd")
const TURN := &"frost_turn_rps"
const OWNER := &"frost_turn_owner"
var collars := {}
var chips := []


func start() -> void:
	court.hits.landed.connect(_follow_up)
	super()


func core() -> Color:
	return Art.RIME


func flight(t: float, speed: float) -> Array:
	var out := super(t,speed)
	Art.flight(out,t)
	return out


static func _live(q: Dictionary) -> bool:
	return is_instance_valid(q.f) and q.f.alive and is_instance_valid(q.p) and not q.p.missing and not q.p.severed


static func _hot(p: VoxelPart) -> bool:
	return p.spots.any(func(s): return s.kind == "fire" and float(s.t) > 0.0)


static func _site(f: Fighter, p: VoxelPart) -> Vector3:
	if f is Creature:
		return p.global_position.lerp(f.torso.global_position,0.28)
	return p.to_global(p.ca)


func _drill(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	var id := f.get_instance_id()
	if not collars.has(id):
		return
	var q: Dictionary = collars[id]
	if not _live(q) or q.p != p or age >= q.end or age < q.next or q.beats >= int(cfg.beam_limit):
		return
	q.next = age + float(cfg.beat_s)
	var d := Sight.point(source).direction_to(at)
	var h := blow(f,p,at,d,budget * float(cfg.beam_k),"ice","stab")
	if h == null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"mind_cast",cast_id)
	h.set_meta(&"wsz",0.31)
	eats(h,float(cfg.ice_m))
	KnockbackModel.set_push(h,0.085)
	if is_instance_valid(Matter.current):
		Matter.current.add_part(p,"cold",float(cfg.frost) * 0.084)
	q.beats += 1
	note("chipped",q.beats)


func gazed(f: Fighter, brow: VoxelPart, at: Vector3, first: bool) -> void:
	if not first:
		_drill(f,brow,at)
		return
	if _hot(brow):
		note("thawed",brow)
		cue("steam_hiss",at)
		return
	var span := float(cfg.neck_s) * clampf(sqrt(spec.power),0.68,1.0) * float(home.room.dazes(f))
	if f is Creature:
		span *= float(cfg.beast_k)
	var point := _site(f,brow)
	var cold_k := float(cfg.frost) * Tuning.f("combo.payload_share") * minf(1.0,spec.power)
	if is_instance_valid(Matter.current):
		Matter.current.add_part(brow,"cold",cold_k)
	if not f is Creature:
		ClothLayer.frost(f,brow,point,cold_k)
	if f.has_meta(TURN) or f.torso.freeze or span <= 0.0 or Knockback.guarded(f) or (not f is Creature and f.state != "stand") or not RuneTrap.claim_control(f,span):
		note("resisted",brow)
		return
	var old := brow.frozen_until
	var deadline := old
	if not f is Creature:
		deadline = maxf(old,VoxelPart.clock() + span)
		brow.frozen_until = deadline
	# One duration per viewer, including a beam grazing him again.
	f.set_meta(TURN,deg_to_rad(float(cfg.turn_deg_s)))
	f.set_meta(OWNER,get_instance_id())
	collars[f.get_instance_id()] = {"p":brow,"f":f,"born":age,"end":age+span,"until":deadline,"prior":old,
		"stage":not f is Creature and brow == f.head and brow != f.torso,"beats":0,"next":age+float(cfg.beat_s)}
	note("collar",brow)
	cue("ice_grow",point)


func _free_neck(id: int, why: String) -> void:
	if not collars.has(id):
		return
	var q: Dictionary = collars[id]
	collars.erase(id)
	if is_instance_valid(q.f) and q.f.get_meta(OWNER,-1) == get_instance_id():
		q.f.remove_meta(OWNER)
		if q.f.has_meta(TURN):
			q.f.remove_meta(TURN)
	if q.stage and is_instance_valid(q.p) and is_equal_approx(float(q.p.frozen_until),float(q.until)):
		q.p.frozen_until = float(q.prior) if float(q.prior) > VoxelPart.clock() else 0.0
	if why == "":
		return
	note(why,q.p)
	if _live(q):
		var spot := _site(q.f,q.p)
		chips.append({"at":spot,"born":age})
		if why == "thawed":
			if is_instance_valid(Matter.current):
				Matter.current.wet_part(q.p,0.23)
			cue("steam_hiss",spot)
		elif why == "snapped":
			cue("ice_crack",spot)


## The wizard's neck is the lowest band of the head. The trunk,
## forehead or a nearby arm can never be the target of this break.
func qualifies(h: HitEvent, f: Fighter, p: VoxelPart) -> bool:
	if h.has_meta(&"mind_cast") and h.get_meta(&"mind_cast") == cast_id:
		return false
	if not is_instance_valid(f) or not collars.has(f.get_instance_id()) or h.caster_id == f.slot:
		return false
	var q: Dictionary = collars[f.get_instance_id()]
	if not q.stage or q.p != p or not _live(q) or not home.can_hit(f):
		return false
	if age >= q.end or age - float(q.born) < float(cfg.show_s) or p.frozen_until <= VoxelPart.clock():
		return false
	if not f._in_neck_band(p.to_local(h.point)) or _site(f,p).distance_to(h.point) > float(cfg.collar_m):
		return false
	return Seam.breaks(h, false, true, Tuning.value("lab.frostbite"))


func _follow_up(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if retired or result.is_empty() or result.get("clot",false) or result.get("blocked",false) or not is_instance_valid(f):
		return
	var id := f.get_instance_id()
	if not collars.has(id) or collars[id].p != p:
		return
	if h.heat > 0.0 or h.school == "fire":
		_free_neck(id,"thawed")
		return
	if not qualifies(h,f,p):
		return
	h.set_meta(&"severed_part",String(p.part_name))
	if h.has_meta(&"cast"):
		SpellHits.spell_state(h)["severed_part"] = String(p.part_name)
	var pieces: Dictionary = result if result.has("severed") else {"severed":[],"removed":[]}
	_free_neck(id,"snapped")
	f.detach_limb(p,pieces,true)
	SpellHits.send_off(p,{"dir":h.velocity.normalized(),"axis":SpellHits.edge_line(h,-h.normal)})


func flame(at: Vector3, r: float) -> void:
	for id: int in collars.keys():
		var q: Dictionary = collars[id]
		if not _live(q):
			continue
		var spot := _site(q.f,q.p)
		if spot.distance_to(at) <= r + float(cfg.thaw_m) and sees(at,spot):
			_free_neck(id,"thawed")


func work(dt: float) -> void:
	super(dt)
	chips = chips.filter(func(s): return age - float(s.born) < float(cfg.chip_s))
	for id: int in collars.keys():
		var q: Dictionary = collars[id]
		if not _live(q) or not home.can_hit(q.f) or q.f.get_meta(OWNER,-1) != get_instance_id():
			_free_neck(id,"lost")
			continue
		var p: VoxelPart = q.p
		var f: Fighter = q.f
		if age >= q.end or f.state in ["down","rising"]:
			_free_neck(id,"released")
		elif _hot(p) or (q.stage and p.frozen_until <= VoxelPart.clock()):
			_free_neck(id,"thawed")
		elif q.stage and not p.freeze:
			# Dampen relative twist only. No transform writes, forced
			# camera movement, change to spell direction or injury here.
			var twist := p.angular_velocity.y - f.torso.angular_velocity.y
			p.angular_velocity -= UP * clampf(twist,-6.0,6.0) * minf(1.0,dt*19.0)


func busy() -> bool:
	return super() or not collars.is_empty() or not chips.is_empty()


func retire() -> void:
	super()
	for id: int in collars.keys():
		_free_neck(id,"")


func _exit_tree() -> void:
	for id: int in collars.keys():
		_free_neck(id,"")
	super()


func paint(out: Array) -> void:
	super(out)
	Art.paint(self,out)

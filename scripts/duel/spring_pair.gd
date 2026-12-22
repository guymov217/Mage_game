extends Node
## A spring under the first shoe or across the first runner's path.
## One neutral charge, tied to a real tile in AlchemyFloor's zone ledger.
const Look := preload("res://scripts/duel/spring_pair_art.gd")
const Rules := preload("res://scripts/duel/party_rules.gd")
const UP := Vector3.UP
const WARN_S := 0.45
const LIVE_S := 2.4
const HEIGHT := 1.10
const RADIUS := 0.86
const CHEST := 0.18
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
var lab
var floor_map
var duel: DuelMatch
var solid: SolidPieces
var source: Fighter
var look: Look
var hanging := false
var spent := false
var axis := Vector3.ZERO
var anchor := Vector3.ZERO
var centre := Vector3.ZERO
var strength := 0.0
var starts := 0.0
var expires := 0.0
var previous := {}
var last := {}
var _query: PhysicsShapeQueryParameters3D
var _host := RID()


static func matches(ev: CastEvent) -> bool:
	var s := ev.spec
	if s.subject not in ["alchemy","levitation"] or s.payload not in ["alchemy","levitation"] \
			or s.subject==s.payload or s.form!="bolt" or s.copies!=1 or s.homing or s.bounces!=0 or s.backfire \
			or s.polarity!=RecognitionResult.Polarity.NORMAL or s.quality!=RecognitionResult.Quality.CLEAN \
			or not is_finite(s.power) or s.power<=0.0 or ev.result==null or ev.result.echo or ev.result.glyphs.size()!=2 \
			or Grammar.extras(s).get("echo",false) or ev.blood_debt!=0.0 or ev.mana_before<=ev.mana_after \
			or absf(ev.mana_before-ev.mana_after-s.mana_cost)>0.001:
		return false
	for i in 2:
		var glyph: RecognitionResult.Glyph = ev.result.glyphs[i]
		if glyph.polarity!=RecognitionResult.Polarity.NORMAL or glyph.symbol!=Grammar.school(s.subject if i==0 else s.payload).symbol:
			return false
	return true


func arm(field: Dictionary, order: Dictionary) -> bool:
	floor_map = get_parent()
	lab = floor_map.lab
	duel = lab.duel
	solid = duel.court.solid
	source = field.source
	hanging = order.hanging
	anchor = field.point
	_host = field.host
	axis = order.axis
	strength = order.power
	centre = anchor + UP * HEIGHT
	if hanging:
		if not axis.is_finite() or axis.is_zero_approx():
			return false
		var box := BoxShape3D.new()
		box.size = Vector3(RADIUS*2.0,RADIUS*2.0,0.16)
		_query = PhysicsShapeQueryParameters3D.new()
		_query.shape = box
		_query.collision_mask = MASK
		_query.transform = Transform3D(Basis(axis.cross(UP),UP,-axis),centre)
		if not _fits():
			return false
	starts = duel.clock + WARN_S
	expires = starts + LIVE_S
	last = {"cast":field.cast, "hanging":hanging, "at":anchor, "born":duel.clock, "axis":axis,
		"result":"winding", "slot":-1, "dv":Vector3.ZERO, "budget":order.budget, "returned":0}
	if not duel.headless() and DisplayServer.get_name()!="headless":
		look = Look.new()
		duel.court.add_child(look)
		var hud := duel.court.hud
		look.setup(centre if hanging else anchor,hanging,axis,RADIUS,floor_map.cell,
			is_instance_valid(hud) and hud.reduce_motion)
	floor_map._note("cast.spark",centre if hanging else anchor,0.77 if hanging else 1.18)
	return true


func _fits() -> bool:
	return lab._clear(anchor+UP*0.08,centre) \
		and duel.court.get_world_3d().direct_space_state.intersect_shape(_query,1).is_empty()


func _shoe(f: Fighter) -> Dictionary:
	if not f.on_ground or duel.wizard(f.slot).airborne():
		return {}
	var best := INF
	for foot: Vector3 in RuneTrap.feet_of(f):
		if floor_map.surface(foot).get("cast",-1)==last.cast:
			best = minf(best,foot.distance_squared_to(anchor))
	return {} if is_inf(best) else {"slot":f.slot, "distance":best, "out":UP, "fraction":1.0}


# Test entering either face, not mere proximity to the disc. A body
# already in the plane when it arms can leave without a phantom kick.
func _chest(f: Fighter, here: Vector3) -> Dictionary:
	var before: Vector3 = previous.get(f.slot,here)
	var side := (before-centre).dot(axis)
	if absf(side)<=CHEST or before.distance_to(here)>0.75:
		return {}
	var outward := axis*signf(side)
	var d := (here-centre).dot(outward)
	if d>CHEST:
		return {}
	var u := (absf(side)-CHEST)/(absf(side)-d)
	var hit := before.lerp(here,u)
	var r2 := (hit-centre).slide(axis).length_squared()
	if r2>RADIUS*RADIUS or not lab._clear(centre,here):
		return {}
	var incoming := -Knockback.com_velocity(f).dot(outward)
	if incoming<0.35:
		return {}
	return {"slot":f.slot,"distance":r2,"out":outward,"fraction":u,"incoming":incoming}


func _first(a: Dictionary,b: Dictionary) -> bool:
	if a.fraction!=b.fraction:
		return a.fraction<b.fraction
	return a.distance<b.distance if a.distance!=b.distance else a.slot<b.slot


func tick() -> void:
	if spent:
		return
	if hanging and not _fits():
		_spend("blocked")
		return
	if is_instance_valid(look):
		look.wind(1.0-(starts-duel.clock)/WARN_S)
	if duel.clock<starts:
		return
	if last.result=="winding":
		last.result = "armed"
		if hanging:
			solid.blade_walls.append(self)
	var candidates := []
	for w: Wizard in duel.court.wizards:
		if not is_instance_valid(w) or not lab._live(w.f):
			continue
		var pos := w.f.torso.global_position
		var entry := _chest(w.f,pos) if hanging else _shoe(w.f)
		previous[w.slot] = pos
		if not entry.is_empty():
			candidates.append(entry)
	if not candidates.is_empty():
		candidates.sort_custom(_first)
		_touch(candidates[0])


func _touch(entry: Dictionary) -> void:
	var f := duel.wizard(entry.slot).f
	var outward: Vector3 = entry.out
	last.slot = f.slot
	if f.state!="stand" or f.torso.freeze or is_instance_valid(f.grabbed_by) or Knockback.guarded(f) \
			or DuelDodge.passing(f) or not duel.wizard(f.slot).dash_v.is_zero_approx() \
			or duel.clock<float(lab.ready_at.get(f.slot,-1.0)) or lab.contact.pending.get("f")==f:
		_spend("protected")
		return
	if not hanging:
		var torso := f.torso.global_position
		var shape := CylinderShape3D.new()
		shape.radius = float(Tuning.value("combo.duel").body_width_m) * 0.5
		shape.height = float(Tuning.value("party.spring").body_clearance_m) + pow(float(lab.cfg.lift_mps),2)/(2.0*f.gravity)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.collision_mask = MASK
		q.transform = Transform3D(Basis.IDENTITY,Vector3(torso.x,anchor.y+0.08+shape.height*0.5,torso.z))
		if not lab._clear(anchor+UP*0.08,torso) or not duel.court.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
			_spend("blocked")
			return
	var ward := DuelWard.covers(f,outward) if hanging else Knockback.rune_ward_k(f)<1.0
	if ward:
		DuelWard.take(f,Tuning.f("defense.ward_area_cost")*strength,centre if hanging else anchor,
			"levitation" if hanging else "alchemy")
		_spend("ward")
		return
	# A spring can reverse a walker but cannot accelerate a sprint into
	# a launch. Its tangential component is always zero.
	var speed := float(lab.cfg.dv_mps)*strength
	if hanging:
		speed = minf(speed,float(entry.incoming)*(1.0+Tuning.f("combo.payload_share")))
	else:
		speed = minf(speed,maxf(0.0,float(lab.cfg.lift_mps)-maxf(0.0,Knockback.com_velocity(f).y)))
	var duration := Tuning.f("knockback.reel_s") if hanging else 2.0*speed/f.gravity
	if speed<0.05 or not RuneTrap.claim_control(f,duration):
		_spend("protected")
		return
	lab.ready_at[f.slot] = duel.clock+float(lab.cfg.cooldown_s)
	last.before = Knockback.com_velocity(f)
	last.pos = f.torso.global_position
	last.dv = outward*speed
	Rules._push(f,last.dv)
	_spend("rebound" if hanging else "jump")


# Participate only in the ordinary nearest-intersection sweep. Motion
# has already been clipped against any earlier physical contact.
func crossing(_start: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if spent or not hanging or last.result!="armed" or duel.clock>=expires or not lab._active() \
			or p.form!="bolt" or p.state!=SolidPieces.FLY or p.contacts!=0 or p.ward_hit \
			or p.school not in ["earth","gravity"] or p.has_meta(&"space_crossed") \
			or p.has_meta(&"spring_return") or not lab._live(p.caster) or not lab._live(source):
		return {}
	var d := (p.pos-centre).dot(axis)
	var n := axis*signf(d)
	var travel := -motion.dot(n)
	var room := absf(d)-SolidPieces.reach(p,n)
	if travel<=0.0 or room<0.0 or travel<room:
		return {}
	var u := room/travel
	var at := p.pos+motion*u
	if (at-centre).slide(axis).length()+maxf(p.radius,p.half.length())>RADIUS \
			or not lab._clear(at,centre) or not _fits():
		return {}
	var floor_hit: Dictionary = floor_map._sample(anchor)
	if floor_hit.get("rid",RID())!=_host or (p.school=="earth" and p.mass_kg*p.vel.length()>float(last.budget)+0.001):
		return {}
	return {"curtain":self,"fraction":u,"at":at}


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if spent or not hanging or last.result!="armed" or cut.get("curtain")!=self:
		return false
	if p.school=="gravity":
		_spend("dispelled")
		return false
	# No relaunch, new owner, fresh immunity, or free extra damage.
	p.set_meta(&"spring_return",last.cast)
	p.pos = cut.at
	p.prev = p.pos
	p.vel = -p.vel
	p.basis = SolidPieces.basis_fwd(p.vel)
	p.prev_basis = p.basis
	last.returned = p.get_instance_id()
	_spend("return")
	return true


func _spend(why: String) -> void:
	spent = true
	last.result = why
	last.at_s = duel.clock
	if hanging:
		solid.blade_walls.erase(self)
	if why in ["rebound","jump","return"]:
		if is_instance_valid(look):
			look.released = true
		floor_map._note("spell.earth.impact" if hanging else "spell.air.cast",centre if hanging else anchor,
			0.92 if hanging else 1.48)


func stop(why: String) -> void:
	if not spent:
		last.result = why
	spent = true
	if is_instance_valid(solid):
		solid.blade_walls.erase(self)
	queue_free()

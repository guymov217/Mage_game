extends "res://scripts/duel/pairs/psychic_gaze.gd"
## A bright fork warns the viewer before the jolt. An existing,
## already paid charge fires along the owner’s actual aim, once.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const TINT := Color("fff04a")
var forks := {}
var resolved := {}
var pops := []


func core() -> Color:
	return TINT


func _valid_viewer(f: Fighter) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not f.alive or f==source or not home.can_hit(f) or not is_instance_valid(f.torso):
		return false
	if f is Creature:
		var slot := int(f.memory.get("summoner",-1))
		return slot<0 or (slot!=source.slot and not SpellHits.teammate(slot,source))
	return not friend(f)


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _strike_eye(f: Fighter) -> bool:
	return _valid_viewer(f) and super(f)


func _takes(f: Fighter) -> bool:
	if not _valid_viewer(f) or Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by) or Tuning.i("combo.zone_control_hits")<1:
		return false
	return not f is Creature or (not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0)


func _hand(f: Fighter) -> Caster:
	if f is Creature:
		return null
	var h: Caster = home.room.hand(f.slot)
	if not is_instance_valid(h) or not is_instance_valid(h.wizard) or h.wizard.f!=f:
		return null
	return h


func _mark(f: Fighter) -> void:
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func gazed(f: Fighter,brow: VoxelPart,_at: Vector3,first: bool) -> void:
	if first:
		_mark(f)
	var id := f.get_instance_id()
	if not _takes(f) or forks.has(id) or resolved.has(id):
		return
	var h := _hand(f)
	if not first and (h==null or h.charge==null):
		return
	var charged: CastEvent = h.charge.ev if h!=null and h.charge!=null else null
	var iron := false
	for plate: Dictionary in brow.get_meta(&"armor",[]):
		if ClashSound.is_metal(plate.mat) and not Fighter._cosmetic(plate.id) and 1 in plate.on:
			iron = true
	forks[id] = {"f":f,"id":id,"charged":charged,"iron":iron,"due":age+float(cfg.warn_s)}
	note("armed",id)
	cue("charge_hum_rise",brow.global_position)


func _resolve(q: Dictionary) -> void:
	forks.erase(q.id)
	resolved[q.id] = true
	if not is_instance_valid(q.f) or not _takes(q.f) or not facing(q.f):
		note("averted",q.id)
		return
	var f: Fighter = q.f
	var at := Sight.point(f)
	var d := Sight.point(source).direction_to(at)
	if not at.is_finite() or d.is_zero_approx() or warded(f,d,at,"psychic"):
		return
	var h := _hand(f)
	if q.charged!=null and (h==null or h.charge==null or h.charge.ev!=q.charged):
		note("escaped",q.id)
		return
	var span := Tuning.f("combo.misfire.limp_s")*clampf(home.room.dazes(f),0.0,1.0)
	if q.iron:
		span *= float(cfg.helm_mult)
	if h!=null and h.charge!=null:
		# A refused release cannot spend shared control immunity.
		# Keep Caster.fire authoritative for the actual release.
		var can_fire := is_instance_valid(h.input) and h.input.holds_wand(h.charge.hand) and CastBody.hand_there(h.wizard,CastBody.side_of(h.charge.hand))
		if not can_fire or DuelWard.held(h.wizard) or h.input.trial_guard or not h.input.holds.is_empty():
			note("restrained",q.id)
			return
	if span<0.05 or not RuneTrap.claim_control(f,span):
		return
	if h!=null and h.charge!=null:
		var v: CastEvent = h.charge.ev
		if not h.fire():
			return
		note("misfired",v)
	else:
		f.stagger = maxf(f.stagger,span)
		note("limp",span)
		if q.iron:
			note("conducted",q.id)
	pops.append({"at":at,"born":age})
	cue("fuse_spit",at)
	splash(at,UP,11,2.4,0.057,[TINT,Lens.ROSE])


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	for q: Dictionary in forks.values():
		if age>=float(q.due):
			_resolve(q)
	pops = pops.filter(func(q):return age-float(q.born)<0.23)


func felt(school: String,at: Vector3,r: float,power: float,from_: Vector3) -> void:
	super(school,at,r,power,from_)
	if retired or school not in ["earth","light"]:
		return
	for q: Dictionary in forks.values():
		if not is_instance_valid(q.f):
			continue
		var eye := Sight.point(q.f)
		if eye.is_finite() and eye.distance_to(at)<r+0.26 and sees(at,eye):
			resolved[q.id] = true
			forks.erase(q.id)
			note("insulated",q.id)


func retire() -> void:
	forks.clear()
	resolved.clear()
	pops.clear()
	super()


func busy() -> bool:
	return super() or not forks.is_empty() or not pops.is_empty()


func _fork(out: Array,at: Vector3,span: float) -> void:
	var across := flat_aim().cross(UP)
	for sign_: int in [-1,1]:
		var b := at+UP*0.18+across*span*sign_
		Ink.line(out,at+UP*0.52,b,0.064,TINT,1.33)
		Ink.line(out,b,b+UP*0.18,0.058,Lens.PEARL,1.16)
		Ink.line(out,b+UP*0.18,b+UP*0.31+across*sign_*0.17,0.052,Lens.ROSE,0.97)


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in forks.values():
		if is_instance_valid(q.f):
			var eye := Sight.point(q.f)
			if eye.is_finite():
				var open := clampf((float(q.due)-age)/float(cfg.warn_s),0.0,1.0)
				_fork(out,eye,0.23+open*0.28)
	for p: Dictionary in pops:
		_fork(out,p.at,0.57)

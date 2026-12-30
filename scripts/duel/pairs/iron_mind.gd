extends "res://scripts/duel/pairs/psychic_gaze.gd"
## The mark bends only subsequent physical shots. A missed carrier
## never exchanges the wielder, ownership, range, cost or muzzle.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const TINT := Color("a5c4ef")
const TAG := &"ord_iron_mind"
var minds := {}
var lines := []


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


func gazed(f: Fighter,_brow: VoxelPart,_at: Vector3,first: bool) -> void:
	if not first:
		return
	_mark(f)
	if not _takes(f) or f.has_meta(TAG):
		return
	var span := Tuning.f("combo.iron_mind.s")*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.12 or not RuneTrap.claim_control(f,span):
		return
	var id := f.get_instance_id()
	var q := {"f":f,"id":id,"end":age+span,"next":age,"anchors":[],"old":{},"seen":{}}
	for p: SolidPieces.Piece in court.solid.live():
		if p.caster==f:
			q.old[p.id] = true
	if f is Creature and is_instance_valid(f.director) and is_instance_valid(f.director.projectiles):
		for shot: Dictionary in f.director.projectiles._shots:
			if shot.enemy and shot.beast_id==id:
				shot["iron_before"] = cast_id
	f.set_meta(TAG,self)
	minds[id] = q
	note("magnetic",id)


func _anchors(q: Dictionary) -> Array:
	var sites := []
	if tower.is_finite():
		sites.append({"at":tower})
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or f==q.f or not f.alive or not f.is_inside_tree() or f.get_world_3d()!=get_world_3d() or DuelDodge.passing(f):
			continue
		var p := Iron.armour(f)
		if is_instance_valid(p):
			sites.append({"at":p.global_position})
	for b: Breakable in Breakable.all:
		if is_instance_valid(b) and b.is_inside_tree() and not b.broken and b.kind in Iron.METAL and b.get_world_3d()==get_world_3d():
			sites.append({"at":Growth.box_of(b).get_center(),"prop":b})
	return sites


func _bend(q: Dictionary,at: Vector3,v: Vector3,k: String,dt: float) -> Vector3:
	if v.length_squared()<0.08:
		return v
	var n := v.normalized()
	var limit := deg_to_rad(float(cfg.turn_deg))-float(q.seen.get(k,0.0))
	if limit<=0.0001:
		return v
	var target := Iron.nearest(self,at,_anchors(q),Tuning.f("combo.disarm_max_m"),n)
	if not target.is_finite():
		return v
	var d := at.direction_to(target)
	var axis := n.cross(d)
	if axis.length_squared()<0.000001:
		return v
	var angle := minf(limit,minf(n.angle_to(d),dt*deg_to_rad(float(cfg.turn_deg_s))))
	q.seen[k] = float(q.seen.get(k,0.0))+angle
	if age>=float(q.next):
		q.next = age+float(cfg.flash_s)
		lines.append({"a":at,"b":target,"born":age})
		cue("brand_clang",at)
	note("bent",angle)
	return v.rotated(axis.normalized(),angle)


func _steer(q: Dictionary,dt: float) -> void:
	for p: SolidPieces.Piece in court.solid.live():
		if p.caster!=q.f or q.old.has(p.id) or p.state!=SolidPieces.FLY or p.has_meta(&"catcher_hold") or p.has_meta(&"lightning_bent"):
			continue
		p.vel = _bend(q,p.pos,p.vel,"p%d"%p.id,dt)
	if not q.f is Creature or not is_instance_valid(q.f.director) or not is_instance_valid(q.f.director.projectiles):
		return
	for shot: Dictionary in q.f.director.projectiles._shots:
		if not shot.enemy or shot.beast_id!=q.id or shot.get("iron_before",-1)==cast_id:
			continue
		if not shot.has("iron_label"):
			shot["iron_label"] = "s%d"%int(q.get("serial",0))
			q["serial"] = int(q.get("serial",0))+1
		shot.v = _bend(q,shot.pos,shot.v,shot.iron_label,dt)


func _clear(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(TAG) and q.f.get_meta(TAG)==self:
		q.f.remove_meta(TAG)
	minds.erase(q.id)


func work(dt: float) -> void:
	super(dt)
	lines = lines.filter(func(x):return age-float(x.born)<0.17)
	for q: Dictionary in minds.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not _valid_viewer(q.f) or not q.f.has_meta(TAG) or q.f.get_meta(TAG)!=self:
			_clear(q)
			continue
		_steer(q,dt)


func _dispel(at: Vector3,r: float) -> void:
	for q: Dictionary in minds.values():
		if not is_instance_valid(q.f):
			continue
		var h := _hand(q.f)
		for b: Vector3 in [Sight.point(q.f),h.wizard.tip() if h!=null else q.f.torso.global_position]:
			if b.is_finite() and at.distance_to(b)<=r+0.26 and sees(at,b):
				_clear(q)
				note("cleared",q.id)
				break


func spark(at: Vector3,r: float) -> void:
	_dispel(at,r)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	super(school,at,r,energy,origin)
	if school in ["lightning","light"]:
		_dispel(at,r)


func busy() -> bool:
	return super() or not minds.is_empty() or not lines.is_empty()


func retire() -> void:
	for q: Dictionary in minds.values():
		_clear(q)
	lines.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	if not pane.is_empty():
		var rim_axis: Vector3 = pane.side
		var rim_span := float(pane.r)
		var rim_mid: Vector3 = pane.at
		var rim_age: float = 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
		# A live horseshoe with two pulsing pole faces at the tips.
		for pole: int in [-1,1]:
			var flank := rim_axis*float(pole)
			var bend_at := rim_mid+flank*(rim_span+0.48)
			var flat_at := bend_at-UP*0.65
			var cap_at := bend_at+UP*(0.65+0.12*sin(rim_age*4.5))
			Ink.line(out,flat_at,cap_at,0.23,TINT,0.65)
			Ink.line(out,flat_at,rim_mid+flank*rim_span*0.72-UP*1.05,0.19,TINT,0.79)
			Ink.line(out,rim_mid+flank*rim_span*0.72-UP*1.05,rim_mid-UP*1.05,0.19,TINT,0.79)
			out.append(VoxelShape.cube(cap_at,0.34,Lens.ROSE if pole<0 else Lens.PEARL,1.25))
	super(out)
	for q: Dictionary in minds.values():
		if not is_instance_valid(q.f):
			continue
		var h := _hand(q.f)
		var a := h.wizard.tip() if h!=null else Sight.point(q.f)
		if not a.is_finite():
			continue
		var n := flat_aim().cross(UP)
		Ink.line(out,a-n*0.24+UP*0.17,a+n*0.24+UP*0.17,0.074,TINT,1.03)
		for s: int in [-1,1]:
			Ink.line(out,a+n*s*0.24+UP*0.17,a+n*s*0.24-UP*0.15,0.061,Lens.ROSE,1.24)
	for l: Dictionary in lines:
		var b: Vector3 = l.a.lerp(l.b,0.5)+UP*0.16
		Ink.line(out,l.a,b,0.063,TINT,1.19)
		Ink.line(out,b,l.b,0.053,Lens.ROSE,1.07)

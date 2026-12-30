extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Look away to shorten the ring. The brief reading starts with
## this cast, then locks once the tell resolves. No global audio changes.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const TINT := Color("73ffe3")
var watches := {}
var chimes := {}
var echoes := []
var shattered := {}


func core() -> Color:
	return TINT


func _valid_viewer(f: Fighter) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not f.alive or f==source or not home.can_hit(f) or not is_instance_valid(f.torso):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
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
	if not _takes(f):
		return
	var id := f.get_instance_id()
	var wait := float(cfg.warn_s) if spec.form!="beam" else float(cfg.beam_hold_s)
	chimes[id] = {"f":f,"id":id,"from":age,"due":age+wait}
	note("listening",id)


func _ring_glass(at: Vector3) -> void:
	var r := float(cfg.glass_m)
	for b: Breakable in Breakable.all.duplicate():
		if shattered.size()>=int(cfg.shatter_n):
			return
		if not is_instance_valid(b) or not b.is_inside_tree() or b.get_world_3d()!=get_world_3d() or b.broken or b.kind not in ["ice","glass","crystal"] or shattered.has(b.get_instance_id()):
			continue
		var box := Growth.box_of(b)
		var p := at.clamp(box.position,box.end)
		if box.size[box.size.min_axis_index()]>0.35 or p.distance_to(at)>r:
			continue
		var ray := PhysicsRayQueryParameters3D.create(at,box.get_center(),MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and SolidPieces.breakable_of(hit.collider)!=b:
			continue
		shattered[b.get_instance_id()] = true
		var n := at.direction_to(p)
		b.burst_now(p,n if not n.is_zero_approx() else UP,budget*0.079)
		note("chipped",p)
	for c: Node in home._alive():
		if c==self or c.retired:
			continue
		for ice: Vector3 in c.ice_points():
			if shattered.size()>=int(cfg.shatter_n):
				return
			if not shattered.has(ice) and at.distance_to(ice)<r and sees(at,ice-at.direction_to(ice)*minf(at.distance_to(ice),0.16)):
				shattered[ice] = true
				c.shatter(ice,0.43)
				note("chipped",ice)


func _resolve(q: Dictionary) -> void:
	chimes.erase(q.id)
	if not is_instance_valid(q.f) or not _takes(q.f):
		return
	var f: Fighter = q.f
	var eye := Sight.point(f)
	if not eye.is_finite():
		return
	_ring_glass(eye)
	var stare := float(watches.get(q.id,0.0))
	var weight := clampf(stare/Tuning.f("combo.stare.max_s"),0.0,1.0)
	var span := lerpf(float(cfg.glance_s),float(cfg.ring_s),weight)*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.045 or not RuneTrap.claim_control(f,span):
		return
	f.stagger = maxf(f.stagger,span)
	note("stare",stare)
	note("ring",span)
	cue("brand_clang",eye)
	echoes.append({"a":eye,"born":age,"k":weight})


func work(dt: float) -> void:
	if retired:
		return
	for f: Fighter in others():
		if not _valid_viewer(f):
			continue
		var id := f.get_instance_id()
		if not struck.has(id) or chimes.has(id):
			watches[id] = minf(Tuning.f("combo.stare.max_s"),float(watches.get(id,0.0))+dt) if facing(f) else 0.0
	super(dt)
	if retired:
		return
	for q: Dictionary in chimes.values():
		if age>=float(q.due):
			_resolve(q)
	echoes = echoes.filter(func(e):return age-float(e.born)<0.4)


func gust(at: Vector3,r: float) -> void:
	for q: Dictionary in chimes.values():
		if not is_instance_valid(q.f):
			continue
		var p := Sight.point(q.f)
		if p.is_finite() and p.distance_to(at)<=r+0.21 and sees(at,p):
			chimes.erase(q.id)
			note("quieted",q.id)


func felt(school: String,at: Vector3,r: float,power: float,from_: Vector3) -> void:
	super(school,at,r,power,from_)
	if school in ["light","air"]:
		gust(at,r)


func busy() -> bool:
	return super() or not chimes.is_empty() or not echoes.is_empty()


func retire() -> void:
	chimes.clear()
	watches.clear()
	echoes.clear()
	super()


func _ribs(out: Array,a: Vector3,r: float,k: float) -> void:
	var n := flat_aim().cross(UP)
	for side: int in [-1,1]:
		for i in 3:
			var b := a+n*side*(r+0.097*i)
			var v := 0.09+0.15*k+0.05*i
			for j: int in [-1,1]:
				Ink.line(out,b,b+UP*v*j-n*0.067*side,0.048,TINT if i!=1 else Lens.ROSE,0.97)


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in chimes.values():
		if is_instance_valid(q.f):
			var a := Sight.point(q.f)
			if a.is_finite():
				_ribs(out,a,0.21,float(watches.get(q.id,0.0))/Tuning.f("combo.stare.max_s"))
	for q: Dictionary in echoes:
		_ribs(out,q.a,0.21+1.43*(age-float(q.born)),q.k)

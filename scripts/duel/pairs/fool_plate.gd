extends "res://scripts/duel/pairs/false_lens.gd"
## Fool's gold. The thing it strikes, or the nearest one, turns to heavy shining gold beside three neighbours that only look it,
## and the first hard blow on the true one (yours, his, or a man thrown on it) sets the whole of it off in one fountain of sparks.
## He crouches behind a table: gild it, and the next shot at it goes up in his face. On a man it leaves a brittle patch instead.
const Gilt := preload("res://scripts/duel/pairs/gilt.gd")
const Brass := preload("res://scripts/duel/pairs/pyrite_patch.gd")
const Push := preload("res://scripts/duel/pairs/true_push.gd")
const EDGE_KEY := &"ord_fool_edge"
var patina := Brass.new()
var receipts := {}
var edge := {}
var gilts: Array = []                # every gilded thing of this cast
var wand := {}                       # the Imbue: the wand that struck him, gold until its next spell
var _row_at := 0.0
var flash_ := {}
var _patches: Array = []             # [at, reach] of patches that cracked this step


func start() -> void:
	spare = Brass.GLASS
	ink = Brass.BRASS
	patina.bind(self)
	super()


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source:
		super(p,hit,k)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,amount: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,amount,school,kind,heat)
	if h!=null:
		var first := Brass.Forge.pick(f,p,h.point,float(cfg.plate_m)*f.S,false)
		receipts[f.get_instance_id()] = {"p":p,"lp":p.to_local(h.point),"first":first}
	return h


func deliver(f: Fighter,p: VoxelPart) -> void:
	var id := f.get_instance_id()
	if not receipts.has(id) or receipts[id].p!=p or p.fighter!=f or retired:
		return
	var q: Dictionary = receipts[id]
	receipts.erase(id)
	if spec.form=="imbue" and not f is Creature:
		if _gild_blade(f):
			return
		_gild_wand(f)
	patina.attach(f,p,p.to_global(q.lp),false,q.first)


func _gild_blade(f: Fighter) -> bool:
	if not edge.is_empty() or not is_instance_valid(source.torso):
		return false
	var grip: Vector3 = source.torso.global_position
	var best := float(cfg.grab_m)
	var nearest: Weapon
	var ci := -1
	for w: Weapon in f.weapons.values():
		if not is_instance_valid(w) or w.holder!=f or w.is_shield or w.has_meta(EDGE_KEY):
			continue
		var pts := w.voxel_places()
		for i: int in w.vox.size():
			if w.alive[i] and w.vox[i][4]=="edge" and w.vox[i][3] in ["steel","iron","bronze"]:
				var pt := w.to_global(pts[i]*w.vs)
				var gap := grip.distance_to(pt)
				if gap<best and sees(grip,pt):
					best = gap
					nearest = w
					ci = i
	if ci<0:
		return false
	var places := nearest.voxel_places()
	var cells := {}
	for i: int in nearest.vox.size():
		if not nearest.alive[i] or nearest.vox[i][4]!="edge" or nearest.vox[i][3] not in ["steel","iron","bronze"]:
			continue
		if places[ci].distance_to(places[i])*nearest.vs<=float(cfg.plate_m)*Tuning.f("combo.payload_share"):
			cells[i] = true
	edge = {"w":nearest,"f":f,"cells":cells,"i":ci,"until":age+float(cfg.wear_s)}
	nearest.set_meta(EDGE_KEY,edge)
	note("edge",nearest)
	return true


func _release_blade() -> void:
	if not edge.is_empty() and is_instance_valid(edge.w) and edge.w.has_meta(EDGE_KEY) and is_same(edge.w.get_meta(EDGE_KEY),edge):
		edge.w.remove_meta(EDGE_KEY)
	edge = {}


func advance(dt: float) -> void:
	if coat>0.0 and reply.is_empty() and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		var f := source.grabbed_by as Fighter
		if _allowed(f) and (f is Creature or not friend(f)):
			reply = coat_grab(f,source.torso.global_position)
			coat = 0.0
			note("shed",source.torso)
	super(dt)
	patina.tick()
	for g: Gilt in gilts.duplicate():
		g.step(dt)
		if g.gone:
			gilts.erase(g)
			g.queue_free()
	while not _patches.is_empty():
		var q: Array = _patches.pop_back()
		_fan(q[0], UP, q[1], null)
	_watch_wand()
	if not flash_.is_empty() and age - float(flash_.t) > 0.5:
		flash_ = {}
	if not edge.is_empty() and (age>=float(edge.until) or not is_instance_valid(edge.f) or not edge.f.alive or not is_instance_valid(edge.w) or edge.w.holder!=edge.f or not edge.w.has_meta(EDGE_KEY) or not is_same(edge.w.get_meta(EDGE_KEY),edge) or not edge.w.alive[edge.i]):
		_release_blade()


# ------------------------------------------------------------------------------------------------ gilded things

func note(event: String, value: Variant = true) -> void:
	super(event, value)
	if event == "shattered" and value is VoxelPart and is_instance_valid(value):
		_patches.append([(value as VoxelPart).global_position, float(cfg.patch_m)])


## The things of the hall near `at`, nearest first: what stands on its own, is of a size to shoot at, and is nobody's yet.
func _things(at: Vector3, r_: float, sight := Vector3.INF) -> Array:
	var found := []
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or b.masonry or b.has_meta(&"ord_gilt") or b.has_meta(&"transmute_locked") or b.family == "tile" or not b.is_inside_tree() or not court.is_ancestor_of(b):
			continue
		if b.global_position.distance_to(at) > r_ + 2.5:
			continue
		var box := Gilt.box_of(b)
		var mid := b.global_transform * box.get_center()
		var gap := (at - mid).slide(UP).length() - minf(box.size.x, box.size.z) * 0.5
		if gap > r_ or maxf(box.size.x, box.size.z) > float(cfg.big_m) or box.size.length() < 0.35 or absf(mid.y - at.y) > 2.2:
			continue
		if sight.is_finite():
			var q := PhysicsRayQueryParameters3D.create(sight, mid, MASK, [b.get_rid()])
			if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				continue
		found.append([gap, b])
	found.sort_custom(func(x, y): return x[0] < y[0])
	return found.map(func(x): return x[1])


func _gild(b: Breakable, from: Vector3, real: bool, reach: float, own := false, delay := 0.0) -> Gilt:
	var g := Gilt.new()
	add_child(g)
	g.gild(self, b, from, real and not told.has("bared_all"), reach, float(cfg.gilt_s), own, delay)
	gilts.append(g)
	note("gilded" if real else "gilded_false", b)
	if real:
		cue("orb_seat", from)
	return g


## The Bolt: what it struck, or stopped beside, and three neighbours for show.
func stopped(hit: Dictionary) -> void:
	super(hit)
	if spec.form not in ["bolt", "burst"]:
		return
	var at: Vector3 = hit.at
	var first: Breakable = SolidPieces.breakable_of(hit.collider) if hit.get("collider") != null else null
	if first == null or first.broken or first.has_meta(&"ord_gilt") or first.family == "tile":
		var close := _things(at, float(cfg.beside_m))
		first = close[0] if not close.is_empty() else null
	if spec.form == "burst" or first == null:
		return
	_gild(first, at, true, float(cfg.fan_m))
	var more := _things(at, float(cfg.show_m), at + UP * 0.5)
	for i in mini(3, more.size()):
		_gild(more[i], (more[i] as Breakable).global_position, false, 0.0, false, 0.08 * (i + 1))


func burst() -> void:
	super()
	var spread := deg_to_rad(float(cfg.cone_deg))
	var n := 0
	for b: Breakable in _things(ev.tip, float(cfg.burst_m), ev.tip):
		if (b.global_position - ev.tip).slide(UP).normalized().angle_to(flat_aim()) > spread or n >= 4:
			continue
		_gild(b, b.global_position, n % 2 == 0, float(cfg.short_fan_m), false, 0.09 * n)
		n += 1


## Along the ray they turn one after another, every second one true.
func line(dt: float) -> void:
	super(dt)
	if ray.is_empty() or age < _row_at or gilts.size() >= 6:
		return
	_row_at = age + float(cfg.row_s)
	var way: Vector3 = ray.to - ray.from
	for i in 12:
		var at: Vector3 = ray.from + way * (i + 0.5) / 12.0
		var close := _things(at, float(cfg.ray_m))
		if not close.is_empty():
			_gild(close[0], at, gilts.size() % 2 == 0, float(cfg.fan_m))
			return


func nova() -> void:
	super()
	var at := feet_point() + UP * 0.8
	var all := _things(at, float(cfg.nova_m), at + UP * 0.6).slice(0, 8)
	var pick := rng.randi_range(0, maxi(0, all.size() - 1))
	for i in all.size():
		_gild(all[i], at, i == pick, float(cfg.fan_m), false, 0.05 * i)


func _cast_metal(at: Vector3, dims: Vector3, real: bool) -> bool:
	var foot := ground(at + UP * 0.3)
	if not foot.is_finite():
		return false
	var shape := BoxShape3D.new()
	shape.size = dims
	var yaw := Basis.looking_at(flat_aim(), UP).get_euler().y
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(UP, yaw), foot + UP * (dims.y * 0.5 + 0.06))
	q.collision_mask = MASK | VoxelPart.LAYER_BODY
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return false
	var b := Breakable.make(self, "", "clay", to_local(foot), yaw, shape, UP * dims.y * 0.5, [], {}, false, 1.0)
	_gild(b, foot, real, float(cfg.fan_m), true)
	return true


## Three gold screens across the way, or four gold pillars: one of them is loaded.
func wall() -> void:
	super()
	var real := rng.randi_range(0, 2)
	var spots := row(3, float(cfg.half_m) - 0.6)
	for i in spots.size():
		_cast_metal(spots[i], Vector3(1.25, float(cfg.screen_m), 0.2), i == real)


func raise() -> void:
	super()
	var at := spot_ahead()
	if not at.is_finite():
		return
	var real := rng.randi_range(0, 3)
	var side := flat_aim().cross(UP)
	for i in 4:
		_cast_metal(at + side * (i - 1.5) * 1.05 + flat_aim() * (0.35 if i % 2 else -0.35), Vector3(0.44, float(cfg.pillar_m), 0.44), i == real)


## The Rune is a gold tile that goes off under the first weight on it and puts him on his back.
func under(f: Fighter, at: Vector3) -> void:
	super(f, at)
	_fan(at + UP * 0.25, UP, float(cfg.short_fan_m), null)
	note("tile", at)
	if not Knockback.guarded(f) and home.room.yields(f) > 0.0 and not f is Creature:
		var down := float(cfg.fall_s) * clampf(float(home.room.dazes(f)), 0.0, 1.0)
		if down > 0.0 and RuneTrap.claim_control(f, down):
			f.fall(down)
			note("felled", f.get_instance_id())


func goes_off(g: Gilt, at: Vector3, way: Vector3) -> void:
	note("went_off", at)
	_fan(at, way, g.reach, g.host if is_instance_valid(g.host) else null, true)
	for other: Gilt in gilts:
		if other != g and not other.gone and other.true_ and other.mid.distance_to(at) <= g.reach:
			other.light_fuse(0.22)


## A fountain of sparks and golden splinters. It asks nobody whose it is: whoever stands too near is in it, he who made it too;
## `whole`: a whole thing went up, and who stood right at it is thrown off his feet.
func _fan(at: Vector3, way: Vector3, reach: float, host: Breakable, whole := false) -> void:
	cue("wildfire_blast", at)
	cue("shard_out", at)
	cue("impact_stone", at)
	flash_ = {"at": at, "t": age, "r": reach}
	var lean := (way.slide(UP).normalized() * 0.35 + UP).normalized()
	splash(at, lean, 46, reach * 2.1, 0.05, Brass.FIRE, 2.4)
	splash(at, UP, 16, reach * 1.3, 0.075, Gilt.GOLD, 0.5, 0.95)
	for i in 20:
		var a := TAU * (i + rnd(i, 7)) / 20.0
		var out := Vector3(cos(a), 0.0, sin(a))
		fling(at + out * 0.2, out * reach * (0.8 + rnd(i, 8)) + UP * (2.2 + 2.6 * rnd(i, 9)), 0.06 + 0.06 * rnd(i, 10), Gilt.GOLD[i % 3], 0.3, float(cfg.lie_s) * (0.8 + 0.2 * rnd(i, 11)), 0.95)
	for f: Fighter in others() + [source]:
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not home.can_hit(f) or DuelDodge.passing(f) or (f != source and friend(f)):
			continue
		var to: Vector3 = f.torso.global_position
		var gap := minf(flat_gap(f, at), at.distance_to(to))
		if gap > reach or absf(to.y - at.y) > 2.0:
			continue
		var q := PhysicsRayQueryParameters3D.create(at, to, MASK)
		if is_instance_valid(host):
			q.exclude = [host.get_rid()]
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		var d := (to - at).normalized()
		var p := brushes(f, at, reach + 0.6) if f is Creature else f.torso
		if not is_instance_valid(p) or p.missing or p.severed or warded(f, d, p.global_position, "alchemy"):
			continue
		var k := 1.0 - clampf(gap / reach, 0.0, 1.0)
		var kept := receipts.duplicate()     # (the shower leaves no second patch)
		# (Sparks and splinters meet his outside: his middle is asked for, and strike() brings it to the face they come in by. A
		# point short of the middle lay INSIDE the chest of a man over the tile, and the shower opened his heart from within.)
		var h := blow(f, p, p.global_position, d, lerpf(float(cfg.rim_J), float(cfg.mid_J), k), "alchemy")
		receipts = kept
		if h == null:
			continue
		h.set_meta(&"bone_safe", true)
		eats(h, float(cfg.gouge_m) * (0.7 + 0.9 * k))
		if not _damp(f, to):
			_singe(f, p, h.point)
		note("showered", f.get_instance_id())
		if f == source:
			note("own_shower")
		var flat := d.slide(UP).normalized()
		if flat.is_zero_approx():
			flat = flat_aim()
		var flies: bool = whole and gap <= float(cfg.throw_m) and not f is Creature and not Knockback.guarded(f) and home.room.yields(f) > 0.0 and RuneTrap.claim_control(f, float(cfg.fall_s))
		if flies:
			flies = Push.launch(self, f, (flat + UP * 0.6).normalized() * float(cfg.throw_mps), float(cfg.fall_s))
		if flies:
			note("thrown", f.get_instance_id())
		pay_off(f, flat, (0.2 if flies else float(cfg.fan_mps) * (0.45 + 0.55 * k)) / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.pay(false), "alchemy")


## The robe catches where the sparks came down; where no cloth is left they burn the skin there, never what lies under it.
func _singe(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	if not f is Creature and ClothLayer.ignite(f, p, at, float(cfg.cloth_s) / maxf(0.1, Tuning.f("cloth.burn_s"))):
		return
	Fire.add_spot(p, "fire", float(cfg.cloth_s), at)


func _damp(f: Fighter, at: Vector3) -> bool:
	return Brass.Arc.wet(self, f) or home.soaked(at)


# ------------------------------------------------------------------------------------------------ the wand that struck him

func _gild_wand(f: Fighter) -> void:
	if not wand.is_empty() or f is Creature:
		return
	for w: Weapon in f.weapons.values():
		if is_instance_valid(w) and w.holder == f and not w.is_shield:
			wand = {"w": w, "f": f, "until": age + float(cfg.gilt_s), "ready": age + float(cfg.safe_s), "had": _his_shots(f)}
			note("gilt_wand", w)
			cue("orb_seat", f.torso.global_position)
			return


func _his_shots(f: Fighter) -> Dictionary:
	var ids := {}
	for p: SolidPieces.Piece in court.solid.live():
		if p.caster == f:
			ids[p.get_instance_id()] = true
	for c: Node in home._alive():
		if c.source == f:
			ids[c.get_instance_id()] = true
	return ids


func _watch_wand() -> void:
	if wand.is_empty():
		return
	var f: Fighter = wand.f if is_instance_valid(wand.f) else null
	if f == null or not f.alive or not is_instance_valid(wand.w) or wand.w.holder != f or age >= float(wand.until):
		wand = {}
		return
	var now := _his_shots(f)
	if age < float(wand.ready):
		wand.had = now
		return
	for id: int in now:
		if not wand.had.has(id):
			var at: Vector3 = wand.w.tip_world()
			wand = {}
			note("wand_off", at)
			_fan(at, f.torso.global_position - at, float(cfg.patch_m), null)
			return


func _expose() -> void:
	super()
	told["bared_all"] = true
	for g: Gilt in gilts:
		if not g.gone and not g.true_:
			g.drop("bared")
	for q: Dictionary in patina.claims:
		q.decoys.clear()


## A shot that stops at what lies on the gold, or at the thing itself: the gold under it has felt it.
func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if energy<=0.0 or retired:
		return
	var J := blow_J(energy,22.0)
	for g: Gilt in gilts:
		if not g.gone and is_instance_valid(g.host) and g.box.grow(float(cfg.lying_m)).has_point(g.host.to_local(at)):
			g._struck(g.host,at,J,(at-from).normalized() if from.is_finite() else UP)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	if opened or retired:
		return
	for g: Gilt in gilts:
		if _crosses(a,b,g.mid,width+g.size.length()*0.5):
			_expose()
			return
	for q: Dictionary in patina.claims:
		if skin==q.f:
			_expose()
			return
		for item: Dictionary in [q]+q.decoys:
			if is_instance_valid(item.p) and _crosses(a,b,item.p.to_global(item.lp),width+0.19):
				_expose()
				return


func unmake(at: Vector3,r: float) -> void:
	if retired:
		return
	patina.revert(at,r)
	for g: Gilt in gilts:
		if not g.gone and at.distance_to(g.mid)<=r+g.size.length()*0.5:
			g.drop("undone")
	if not wand.is_empty() and is_instance_valid(wand.f) and brushes(wand.f,at,r)!=null:
		wand = {}
		note("undone",at)
	if not edge.is_empty() and is_instance_valid(edge.w):
		var w: Weapon = edge.w
		var contact := w.to_global(w.voxel_places()[edge.i]*w.vs)
		if at.distance_to(contact)<=r and sees(at,contact):
			_release_blade()
			note("undone",at)


func active() -> bool:
	return super() or not patina.claims.is_empty() or not edge.is_empty() or not gilts.is_empty() or not wand.is_empty()


func clear_objects() -> void:
	receipts.clear()
	_release_blade()
	patina.clear()
	for g: Gilt in gilts:
		if is_instance_valid(g):
			g.drop()
			g.queue_free()
	gilts.clear()
	wand = {}
	super()


func glows() -> Array:
	if not flash_.is_empty():
		var k := 1.0 - (age - float(flash_.t)) / 0.5
		return [{"at": flash_.at + UP * 0.5, "c": Color("ffb84a"), "e": 9.0 * k * k, "r": 3.0 + float(flash_.r)}]
	for g: Gilt in gilts:
		if g.true_:
			return [{"at": g.mid + UP * (g.size.y * 0.5 + 0.5), "c": Color("ffcf6a"), "e": 0.9, "r": 2.6}]
	return super()


func _orb(out: Array,a: Vector3,d: Vector3,scale_: float) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var t := 0.0 if quiet else age*4.33
	out.append(VoxelShape.cube(a,0.236*scale_,Brass.BRASS,0.92))
	for j in 4:
		var v := side.rotated(d,PI*0.5*j+t)
		var b := a+v*0.161*scale_
		out.append(VoxelShape.cube(b,0.116*scale_,Brass.EDGE,1.04))
		Etch.line(out,b,b-d*0.31*scale_,0.052*scale_,Brass.GLASS,1.1)
		out.append(VoxelShape.cube(a+v*0.077*scale_-d*0.47*scale_,0.049*scale_,Brass.BRASS,1.16))


func picture(out: Array,t: float) -> void:
	super(out,t)
	patina.paint(out)
	for g: Gilt in gilts:
		g.paint(out)
	if not wand.is_empty() and is_instance_valid(wand.w):
		var stick: Weapon = wand.w
		var places := stick.voxel_places()
		for i: int in stick.vox.size():
			if stick.alive[i]:
				out.append(VoxelShape.cube(stick.to_global(places[i]*stick.vs),stick.vs*1.5,Gilt.GOLD[i%3],0.35,0.1,0.95))
	if not edge.is_empty() and is_instance_valid(edge.w):
		var w: Weapon = edge.w
		var pts := w.voxel_places()
		for i: int in edge.cells:
			if w.alive[i]:
				out.append(VoxelShape.cube(w.to_global(pts[i]*w.vs),w.vs*1.3,Brass.EDGE if i%2 else Brass.BRASS,0.94))

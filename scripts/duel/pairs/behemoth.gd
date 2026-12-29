extends "res://scripts/duel/pairs/marrow_scale.gd"
## One heavy walker regardless of how many pieces are piled. The arm
## guards a line. A planted foot has its own windup and recovery.
var flattened := {}
var waves := []
var guard: SolidPieces


func health() -> float:
	return 0.64 + _weight(scale_k) * 0.55


func room_for(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.49,1.71,0.49) * scale_k
	q.shape = box
	q.collision_mask = MASK | VoxelPart.LAYER_BODY
	q.transform = Transform3D(Basis.IDENTITY,at + UP * (box.size.y * 0.5 + 0.035))
	return get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()


func prepared(e: Dictionary) -> void:
	e["mass"] = _weight(e.k)
	e["heavy"] = false
	e["step"] = false
	_resize(e)
	if spec.form == "wall":
		guard = court.solid
		guard.blade_walls.append(self)


func _resize(e: Dictionary) -> void:
	var w: Walker = e.w
	w.shape.size = Vector3(0.48,1.71 * w.growth,0.48) * float(e.k)
	w.shell.position = UP * (w.shape.size.y * 0.5 + 0.024)


func _reach(e: Dictionary) -> float:
	return float(cfg.reach_m) * float(e.k)


func _stomp(e: Dictionary) -> float:
	return float(cfg.stomp_m) * float(e.k)


func reach(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, _e: Dictionary) -> void:
	if spec.form == "beam":
		scale_k = _range(ev.caster.tip().distance_to(at))
	var weight := _weight(scale_k) / Tuning.f("size.max_mass_mult")
	contact(f,p,at,way,float(cfg.hit_k) * maxf(0.44,weight),float(cfg.recoil_mps) * sqrt(weight))


func _accepted_bone(q: Dictionary) -> void:
	var at: Vector3 = q.at
	if q.follow.has("swat"):
		note("swat",q.f.get_instance_id())
		return
	if q.follow.has("stomp"):
		_topple(q.f)
		return
	scale_k = float(q.scale)
	if spec.form == "beam":
		_beam_bone = {"f":q.f, "at":at, "scale":scale_k}
	note("bone_size",scale_k)
	if spec.form in ["bolt","burst","rune"]:
		build(at)


func _advance_giant(e: Dictionary, dt: float) -> void:
	var w: Walker = e.w
	var speed := float(cfg.walk_mps) * sqrt(2.0 / maxf(1.0,float(e.k)))
	var delta := w.face * dt * speed
	var top := float(cfg.step_m) * clampf(float(e.k) * 0.5,0.15,1.0)
	var pos := w.global_position
	var look := pos + delta + w.face * w.shape.size.x * 0.53
	var probe := PhysicsRayQueryParameters3D.create(look + UP * top,look - UP * 0.44,MASK,[w.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(probe)
	if hit.is_empty() or hit.normal.y < 0.75:
		return
	var rise: float = hit.position.y - pos.y
	if rise > 0.033:
		var step := UP * (rise + 0.014)
		var tr := w.global_transform
		tr.origin += step
		if w.test_move(w.global_transform,step) or w.test_move(tr,delta):
			return
		w.move_and_collide(step)
		e.step = true
		note("climbed",rise)
	w.move_and_collide(delta)
	if e.step:
		w.move_and_collide(Vector3.DOWN * (top + 0.05))
		var under := w.floor_at(w.global_position)
		if under.is_finite() and absf(under.y - w.global_position.y) < 0.036:
			e.step = false
	w.air = e.step
	w.stride += pos.distance_to(w.global_position) * 3.7


func actor(e: Dictionary, dt: float) -> void:
	var w: Walker = e.w
	_resize(e)
	if spec.form == "wall" and age < float(cfg.wall_s):
		w.curl = 0.61
		return
	if age < float(e.cool):
		w.recover_hand(dt)
		w.fist = move_toward(w.fist,0.0,dt * 2.86)
		return
	if float(e.wind) > 0.0:
		w.fist = 1.0 - clampf((float(e.wind) - age) / float(cfg.telegraph_s),0.0,1.0)
		if not e.heavy:
			var touched := w.swing_hand(w.fist)
			if not touched.is_empty() and is_instance_valid(e.target):
				_smack(e,e.target,touched)
		if age >= float(e.wind):
			e.wind = 0.0
			if e.heavy:
				_stamp(e)
			e.target = null
			e.cool = age + float(cfg.recover_s)
			e.swings += 1
		return
	var best := float(cfg.notice_m)
	var target: Fighter
	for f: Fighter in others():
		if not eligible(f) or left_for(f) <= 0.05:
			continue
		var gap := flat_gap(f,w.global_position)
		if gap < best and w.clear_to(skin_at(f,w.global_position + UP)):
			target = f
			best = gap
	if not is_instance_valid(target):
		return
	var way := (target.torso.global_position - w.global_position).slide(UP)
	if way.length() > 0.04:
		w.face = way.normalized()
	if best > _reach(e):
		_advance_giant(e,dt)
		return
	e.target = target
	e.wind = age + float(cfg.telegraph_s)
	e.heavy = best <= _stomp(e) and float(e.k) > 1.18
	if not e.heavy:
		w.wind_hand(skin_at(target,w.global_position + UP),_reach(e),float(e.k))
	note("stamping" if e.heavy else "reaching",w.global_position)
	cue("bone_click",w.global_position + UP)


func _smack(e: Dictionary, f: Fighter, touch: Dictionary) -> void:
	var p: VoxelPart = touch.part
	if not eligible(f) or p.fighter != f or flat_gap(f,e.w.global_position) > _reach(e):
		return
	var weight := sqrt(float(e.mass) / Tuning.f("size.max_mass_mult"))
	contact(f,p,touch.at,touch.way,float(cfg.swing_k) * weight,1.88 * weight,true,{"swat":true,"frame":e})


## A rising shin can straddle the floor. The centre is then hidden by
## the ground even if the same limb still has live, exposed cells.
func _shin_point(w: Walker, p: VoxelPart) -> Vector3:
	var centre := p.global_position
	if w.clear_to(centre):
		return centre
	var floor_point := w.floor_at(centre)
	if not floor_point.is_finite() or centre.y > floor_point.y:
		return Vector3.INF
	var best := INF
	var point := Vector3.INF
	for i in p.alive.size():
		if p.alive[i] == 0:
			continue
		var cell := p.world_of(i)
		if cell.y <= floor_point.y:
			continue
		var distance := centre.distance_squared_to(cell)
		if distance < best:
			best = distance
			point = cell
	if point.is_finite() and w.clear_to(point):
		return point
	return Vector3.INF


## The foot comes down beside the planted heel. Reject a missing floor,
## even if the root is still standing on the edge of the platform.
func landing(e: Dictionary) -> Vector3:
	var w: Walker = e.w
	return w.global_position + (w.face.cross(UP) * 0.20 + w.face * 0.14) * float(e.k)


func _stamp(e: Dictionary) -> void:
	var w: Walker = e.w
	var a := w.floor_at(landing(e))
	if not a.is_finite() or w.air:
		return
	var r := _stomp(e)
	waves.append({"at":a,"t":age,"r":r})
	cue("bone_crack",a)
	for f: Fighter in others():
		if not eligible(f) or flat_gap(f,a) > r:
			continue
		# A wide beast may plant one leg by the wave and another much
		# farther away. Resolve the limb and its contact from one box.
		var origin := a + UP * 0.26
		var p := brushes(f, origin, r + 0.95) if f is Creature else leg(f)
		if not is_instance_valid(p):
			continue
		var at := p.to_global(p.to_local(origin).clamp(-p.half_ext, p.half_ext)) if f is Creature else _shin_point(w,p)
		if f is Creature and (at - a).slide(UP).length() > r:
			continue
		if not at.is_finite() or absf(at.y - a.y) > 0.95:
			continue
		if (f is Creature and not w.clear_to(at)) or (not f is Creature and f.in_air()):
			continue
		var way := (at - a).slide(UP).normalized()
		var weight := float(e.mass) / Tuning.f("size.max_mass_mult")
		contact(f,p,at,way,float(cfg.stomp_k) * weight,2.74 * weight,true,{"stomp":true,"frame":e})


func _topple(f: Fighter) -> void:
	var id := f.get_instance_id()
	note("stomp",id)
	if flattened.has(id) or Knockback.guarded(f) or home.room.yields(f) <= 0.0:
		return
	if f is Creature and ((f as Creature).boss or (f as Creature).reactor().guarded()):
		return
	if not f is Creature and (f.state != "stand" or is_instance_valid(f.grabbed_by) or f.holding != null):
		return
	var span := float(cfg.stomp_s) * clampf(float(home.room.dazes(f)),0.0,1.0)
	if not RuneTrap.claim_control(f,span):
		return
	flattened[id] = true
	if f is Creature:
		f.slow(span,0.31)
	else:
		f.fall(span)
	note("toppled",id)


func crossing(_a: Vector3, _motion: Vector3, _kind: String, _r := 0.0) -> Dictionary:
	return {}


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if retired or p.caster == source or p.energy or p.school == "life" or frames.is_empty() or posts.is_empty() or age < float(cfg.arm_s) or motion.is_zero_approx():
		return {}
	if p.has_meta(&"catcher_hold") or (is_instance_valid(p.caster) and not Witness.hostile(self,p.caster)):
		return {}
	var best := {}
	for foot: Vector3 in posts:
		var mid := foot + UP * 0.99
		var u := clampf((mid - p.pos).dot(motion) / motion.length_squared(),0.0,1.0)
		var at := p.pos + motion * u
		if at.distance_to(mid) < 0.53 + p.radius and u < float(best.get("fraction",2.0)) and sees(mid,at):
			best = {"curtain":self,"fraction":u,"at":at}
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if frames.is_empty() or retired or p.has_meta(&"catcher_hold") or (is_instance_valid(p.caster) and not Witness.hostile(self,p.caster)):
		return false
	var w: Walker = frames[0].w
	w.hp -= p.mass_kg * p.vel.length()
	guard.cut_at_curtain(p,cut.at,-p.vel.normalized())
	note("guarded_arm",p.id)
	if w.hp <= 0.0:
		w.retire()
	return true


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school != "size" or retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _still_mine(p) and p.pos.distance_to(at) <= r + p.radius:
			var lens: Dictionary = p.get_meta(&"marrow_size")
			lens["turn"] = float(lens.k) + p.age * 1.9
	for e: Dictionary in frames:
		var w: Walker = e.w
		if w.gap(at) <= r and float(e.k) > Tuning.f("size.min_scale"):
			e.k = Tuning.f("size.min_scale")
			e.mass = _weight(e.k)
			e.heavy = false
			w.hp = minf(w.hp,Tuning.f("necromancy.skeleton_J") * 0.68)
			_resize(e)
			posts.clear()
			note("doll")


func custom(_dt: float) -> void:
	for e: Dictionary in frames:
		if is_instance_valid(e.w) and (e.w.growth < 1.0 or not is_equal_approx(e.w.shape.size.y,1.71 * float(e.k))):
			_resize(e)
	waves = waves.filter(func(q): return age - float(q.t) < 0.36)


func dropped(_e: Dictionary) -> void:
	if is_instance_valid(guard):
		guard.blade_walls.erase(self)
	guard = null
	posts.clear()


func more() -> bool: return not waves.is_empty()


func _exit_tree() -> void:
	dropped({})
	super()

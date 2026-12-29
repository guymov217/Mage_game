extends "res://scripts/duel/pairs/waxing_flight.gd"
## Size owns the moving shell. Only a confirmed receiver gets buoyancy.
const Lift := preload("res://scripts/duel/pairs/sky_lift.gd")
const Silk := preload("res://scripts/duel/pairs/balloon_art.gd")
var director: CreatureDirector


func start() -> void:
	court.hits.landed.connect(_cut)
	if trial_id > 0:
		director = home.room.d
		director.impact_landed.connect(_cut)
	if is_instance_valid(court.knock):
		court.knock.pushed.connect(_pushed)
	super()


func release_look() -> Dictionary:
	return {"chunks":Silk.PALETTE,"sparks":[Silk.GOLD,Silk.PEARL],"light":Silk.LILAC,"n":12}


func _picture(t: float, _speed: float, lens: Dictionary) -> Array:
	var out := []
	Silk.bulb(out,Vector3.ZERO,float(lens.k)*float(cfg.radius_m),0.0 if quiet else t)
	return out


func paint(out: Array) -> void:
	Silk.paint(self,out)


func glows() -> Array:
	var lights := []
	for q: Dictionary in changes.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			lights.append({"at":q.f.torso.global_position,"c":Silk.LILAC,"r":1.6,"e":0.7})
			if lights.size() == 3:
				break
	return lights


func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, frac: float, frozen: bool) -> bool:
	return super(f,p,at,way,frac * load_k(level),frozen)


func _drive_pressure(f: Fighter, p: VoxelPart, at: Vector3, flat: Vector3, k: float, push: float) -> void:
	# pressure_gauge resolves the actual limb, including a rebuilt trial hit.
	# Its own recoil must not count as a second gust.
	super(f,p,at,flat,k,push)
	_inflate(f,p)


func imbue() -> void:
	super()
	_inflate(source,source.torso)


func _inflate(f: Fighter, p: VoxelPart) -> void:
	if retired or not is_instance_valid(f) or not f.alive or (f != source and not eligible(f)):
		return
	var span := Tuning.f("levitation.hang_s") * Tuning.f("combo.payload_share")
	var q := BodyStep.begin(self,f,p,step_k(),span,true)
	if q.is_empty():
		return
	if q.has("skin"):
		q.skin.set_meta(&"balloon_scale",q.factor)
	q["start"] = f.torso.global_position
	q["born"] = age
	q["spent"] = 0.0
	q["last_push"] = -1.0
	q["kick"] = 0.0
	changes[q.id] = q
	note("inflated",q.id)
	cue("charge_hum_rise",q.start)


func on_size(q: Dictionary, dt: float) -> void:
	var f: Fighter = q.f
	if not mobile(f) or not is_instance_valid(f.torso) or f.torso.freeze or (f != source and not home.can_hit(f)) or f.holding != null:
		shrink_back(q)
		return
	var head := f.head if is_instance_valid(f.head) and not f.head.missing and not f.head.severed else f.torso
	var top := head.global_position
	var roof := top + UP * (head.half_ext.y + float(cfg.roof_m))
	var rise := f.torso.global_position.y - float(q.start.y)
	if not sees(top,roof) or rise >= Tuning.f("levitation.max_drift_m"):
		note("roof",q.id)
		shrink_back(q)
		return
	var beat := sin((age - float(q.born)) * TAU * 1.6)
	var speed := float(cfg.rise_mps) + float(cfg.bob_mps) * (beat + float(q.kick))
	q.kick = move_toward(q.kick,0.0,dt * 4.0)
	# Balance gravity for this tick only. Do not overwrite other gravity modifiers.
	Lift._drive(f,speed * float(home.room.yields(f)),dt,true)


func _pushed(f: Fighter, info: Dictionary) -> void:
	if retired or not is_instance_valid(f) or info.get("held",false) or info.get("tk",false) or info.get("warded",false):
		return
	var q: Dictionary = changes.get(f.get_instance_id(),{})
	if q.is_empty() or age == q.born:
		return
	var v: Vector3 = info.get("v",Vector3.ZERO)
	q.last_push = age
	_bob(q,v.slide(UP),v.length())


func _bob(q: Dictionary, flat: Vector3, incoming: float) -> void:
	var f: Fighter = q.f
	if not is_instance_valid(f) or not is_instance_valid(f.torso) or not f.alive or not mobile(f) or DuelDodge.passing(f) or flat.is_zero_approx():
		return
	if f != source and not eligible(f):
		return
	var way := flat.normalized()
	if Knockback.ward_k(f,way) < 1.0 or Brace.braced(f,way,float(cfg.brace_m)):
		return
	var cap := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
	var extra := flat.length() * (Tuning.f("combo.balloon.push_mult") - 1.0)
	var speed := minf(extra,cap - incoming - float(q.spent))
	if speed <= 0.0:
		return
	var bonus := Knockback._cap(f,way * speed).slide(UP).limit_length(speed)
	if bonus.dot(way) <= 0.0:
		return
	for limb: VoxelPart in f.parts:
		if is_instance_valid(limb) and not limb.freeze and not limb.severed and not limb.missing:
			limb.apply_central_impulse(bonus * limb.mass)
	q.spent += bonus.length()
	q.kick = 1.0
	note("bob_mps",q.spent)


# A direct fan may call gust alone. UniquePairs calls felt then gust.
# Queue one direction per step, preferring the incoming path over radial air.
func gust(at: Vector3, r: float) -> void:
	felt("air",at,r,0.0,Vector3.INF)


# A real knockback in the same physics step supersedes the breeze.
func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	if retired:
		return
	if school == "size":
		super(school,at,r,energy,from)
		return
	if school not in ["gravity","air"]:
		return
	for q: Dictionary in changes.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var mid: Vector3 = q.f.torso.global_position
		if mid.distance_to(at) > r + float(cfg.roof_m) or not sees(at,mid):
			continue
		if school == "gravity":
			shrink_back(q)
		elif from.is_finite() or not q.has("wind"):
			var way := (mid - (from if from.is_finite() else at)).slide(UP)
			q["wind"] = flat_aim() if way.is_zero_approx() else way.normalized()
	if school == "gravity":
		disperse(at,r)
		for q: Dictionary in loans.duplicate():
			if Loose.valid(q) and q.body.global_position.distance_to(at) <= r + float(cfg.stock_m):
				give_back(q)


func _cut(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary, _trial := 0) -> void:
	if retired or h.kind != "cut" or not is_instance_valid(f) or not is_instance_valid(p) or p.fighter != f:
		return
	var q: Dictionary = changes.get(f.get_instance_id(),{})
	if q.is_empty() or not robe_contact(result) or result.get("blocked",false) or result.get("cloth_only",false) or result.get("stopped",false):
		return
	if result.get("removed",[]).is_empty() and not result.get("severed",false) and float(result.get("dmg",0.0)) <= 0.0:
		return
	note("cut",q.id)
	shrink_back(q)


func shrink_back(q: Dictionary) -> void:
	if is_instance_valid(q.get("skin")):
		q.skin.remove_meta(&"balloon_scale")
	super(q)
	if not retired and is_instance_valid(q.f) and is_instance_valid(q.f.torso):
		flare(q.f.torso.global_position,q.k)
		note("popped",q.id)


func flare(at: Vector3, k: float) -> void:
	pops.append({"at":at,"k":k,"born":age})
	cue("bubble_pop",at)


func on_surface(hit: Dictionary, _k: float) -> void:
	if spec.form != "burst":
		return
	var body := hit.get("collider") as Node3D
	if is_instance_valid(body) and not Loose.available(self,body):
		body = SolidPieces.breakable_of(body)
	if Loose.available(self,body):
		_float_stock(body)


func _float_stock(body: Node3D) -> void:
	if taken >= int(cfg.stock_n) or not borrow(body,step_k(),float(cfg.zone_s)):
		return
	loans.back()["base"] = body.global_position.y


func setup_site(q: Dictionary) -> void:
	if spec.form == "wall":
		for body: Node3D in Loose.objects(self):
			if body is Breakable.Piece and body.global_position.distance_to(q.at) <= float(cfg.stock_m):
				var start_at: Vector3 = q.at + UP * float(cfg.roof_m)
				var ray := PhysicsRayQueryParameters3D.create(start_at,body.global_position,MASK,[body.get_rid()])
				if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					_float_stock(body)
	elif spec.form == "raise":
		_deck(q)


func upkeep(dt: float) -> void:
	for q: Dictionary in changes.values():
		if q.has("wind"):
			if age - float(q.last_push) > dt * 1.5:
				_bob(q,q.wind * float(cfg.gust_mps),0.0)
			q.erase("wind")
	for q: Dictionary in loans:
		var b := q.body as RigidBody3D
		if b == null or b.freeze:
			continue
		var target := float(q.base) + float(cfg.loft_m) + float(cfg.sway_m) * sin(age * TAU)
		var wanted := clampf((target - b.global_position.y) * 4.0,-float(cfg.rise_mps),float(cfg.rise_mps))
		var dv := (wanted - b.linear_velocity.y) * minf(1.0,dt*Tuning.f("rune.drive_hz"))
		b.sleeping = false
		b.apply_central_impulse(UP * (dv + float(ProjectSettings.get_setting("physics/3d/default_gravity")) * b.gravity_scale * dt) * b.mass)


func _deck(q: Dictionary) -> void:
	if court.solid.live().size() + get_tree().get_nodes_in_group(&"floating_stones").size() >= Tuning.i("duel.loose_pieces_cap"):
		return
	var side := float(cfg.deck_m)
	var height := float(cfg.loft_m) + float(cfg.headroom_m) + float(cfg.sway_m)
	var clearance := BoxShape3D.new()
	var sweep := side + 2.0 * float(cfg.sway_m)
	clearance.size = Vector3(sweep,height,sweep)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = clearance
	query.transform.origin = q.at + UP * (height * 0.5 + 0.04)
	query.collision_mask = MASK
	if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		note("roof",q.at)
		return
	var deck := AnimatableBody3D.new()
	deck.sync_to_physics = false
	deck.collision_layer = VoxelPart.LAYER_WORLD
	deck.collision_mask = 0
	deck.set_meta(&"floating_stone",true)
	var box := BoxShape3D.new()
	box.size = Vector3(side,float(cfg.thick_m),side)
	var hull := CollisionShape3D.new()
	hull.shape = box
	deck.add_child(hull)
	add_child(deck)
	deck.add_to_group(&"floating_stones")
	deck.global_position = q.at - UP * float(cfg.thick_m) * 0.5
	q["deck"] = deck
	note("deck",q.at)


func update_site(q: Dictionary, _dt: float) -> void:
	if not is_instance_valid(q.get("deck")):
		return
	var t := age - float(q.t)
	var ramp := smoothstep(0.0,float(cfg.arm_s),minf(t,float(q.end)-age))
	var drift := float(cfg.sway_m) * sin(t * TAU)
	var height := ramp * (float(cfg.loft_m) + drift) - float(cfg.thick_m) * 0.5
	q.deck.global_position = q.at + UP * height + flat_aim().cross(UP) * (ramp * drift)


func closed(q: Dictionary) -> void:
	if is_instance_valid(q.get("deck")):
		q.deck.queue_free()


func stop_all() -> void:
	if is_instance_valid(court):
		if is_instance_valid(court.hits) and court.hits.landed.is_connected(_cut):
			court.hits.landed.disconnect(_cut)
		if is_instance_valid(court.knock) and court.knock.pushed.is_connected(_pushed):
			court.knock.pushed.disconnect(_pushed)
	if is_instance_valid(director) and director.impact_landed.is_connected(_cut):
		director.impact_landed.disconnect(_cut)

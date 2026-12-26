extends "res://scripts/duel/pairs/pair_forms.gd"
## Fire then Ice. A hot shell full of ice becomes a radial scald, never a
## cloud or a fire. A new patch can be stolen by a hand or refrozen.
const Water := preload("res://scripts/duel/pairs/thaw_water.gd")
const Art := preload("res://scripts/duel/pairs/thaw_splash_art.gd")
var sprays := []
var posts := []
var geyser := Vector3.INF
var jet := {}
var pools := []
var wet := {}
var _next := 0.0
var _wave := 0.0


func release_look() -> Dictionary:
	return {"chunks":[Art.HOT,Art.COPPER],"sparks":[Art.ICE,Art.FOAM],"light":Art.HOT,"n":14}


# Fire and ice cancel at contact. Never deliver a free Fire touch to
# nearby props or evaporate the new pool after the real sweep callback.
func meets() -> bool: return false


func busy() -> bool:
	return not sprays.is_empty() or not posts.is_empty() or geyser.is_finite() or not wet.is_empty() or not pools.is_empty()


func bolt() -> void:
	var p := throw_body("fire",budget,_burst,Art.ball.bind(by_size("ball_m")))
	if p != null:
		p.hits = 1
	cue("steam_boil",ev.tip)


func _burst(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var at: Vector3 = hit.at
	var outward: Vector3 = hit.get("normal",-ev.aim_dir)
	var f: Fighter = hit.get("fighter")
	var b := SolidPieces.breakable_of(hit.collider) if f == null else null
	if is_instance_valid(b) and is_instance_valid(Matter.current):
		Matter.current.contact_prop(b,at,"water")
	_open(at+outward*0.055,by_size("radius_m"),1.0,f)


func burst() -> void:
	var a := source.torso.global_position
	var far := float(cfg.burst_m)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,a+flat_aim()*far,MASK))
	var spot: Vector3 = hit.position-flat_aim()*0.06 if not hit.is_empty() else a+flat_aim()*far
	_open(spot,by_size("radius_m"),0.92)


func wall() -> void:
	lasting = true
	posts = row(int(cfg.wall_n),spec.radius_m*float(cfg.wall_k))
	for foot: Vector3 in posts:
		_warm(foot+UP*0.65,0.7)
	cue("steam_boil",ev.lock_point)


func nova() -> void:
	var spot := source.torso.global_position
	_open(spot,spec.radius_m,0.9)
	_wash(source,spot,spec.radius_m)


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite():
		set_trap(a,spec.radius_m)
		cue("steam_boil",a)


func raise() -> void:
	var a := spot_ahead()
	if a.is_finite():
		lasting = true
		geyser = a
		_next = float(cfg.tell_s)
		cue("steam_boil",a)


func imbue() -> void:
	set_coat(_shed)
	_warm(source.torso.global_position,float(cfg.coat_m))
	_wash(source,source.torso.global_position,float(cfg.coat_m))
	cue("steam_hiss",source.torso.global_position)


func _shed(_h: HitEvent, _p: VoxelPart) -> void:
	if coat <= 0.0 or not is_instance_valid(source):
		return
	coat = 0.0
	note("burst_coat")
	_open(source.torso.global_position,float(cfg.coat_m),0.6)
	_wash(source,source.torso.global_position,float(cfg.coat_m))


func _warm(at: Vector3, r: float) -> void:
	# Limit the thermal reaction to ice-bearing material. It cannot
	# ignite another caster's fuel or dry another player's water.
	for other in home._alive():
		if other == self or other.spec == null:
			continue
		if other.spec.subject == "ice" or other.spec.payload == "ice":
			if other.spec.subject != "fire" and other.spec.payload != "fire":
				other.flame(at,r)


func _wash(f: Fighter, at: Vector3, r: float) -> void:
	if not is_instance_valid(f) or not f.alive:
		return
	for p: VoxelPart in f.parts:
		if not Water.live(p) or at.distance_to(p.global_position) > r+p.half_ext.length() or not sees(at,p.global_position):
			continue
		var added := Water.wash(self,f,p,p.global_position,float(cfg.wet))
		if added > 0.0:
			wet[p] = {"added":added,"away":0.0}
	note("soaked",f.slot)


func _pour(at: Vector3, radius: float) -> void:
	var foot := ground(at)
	if not foot.is_finite() or pools.any(func(q): return (q.at as Vector3).distance_squared_to(foot) < 0.42):
		return
	var pool := Water.pour(self,at,radius)
	if not pool.is_empty():
		pools.append(pool)


func _open(at: Vector3, r: float, k: float, direct: Fighter = null) -> void:
	_warm(at,r)
	_pour(at,minf(r,float(cfg.pool_m)))
	sprays.append({"at":at,"r":r,"t":0.0})
	splash(at,UP,20,3.1,0.068,[Art.FOAM,Art.ICE],0.23,1.0)
	cue("steam_hiss",at)
	note("splash",at)
	for q: Array in near(at,r):
		var f: Fighter = q[0]
		var way := ev.aim_dir if direct == f else (f.torso.global_position-at).normalized()
		var gain := 1.0 if direct == f else 1.0-0.38*float(q[1])/r
		_scald(f,q[2],way,k*gain,at,r)


func _scald(f: Fighter, p: VoxelPart, way: Vector3, k: float, at: Vector3, r: float) -> void:
	var pos := skin_at(f,at)
	if not pos.is_finite():
		return
	# Thaw before the delayed impact reaches the queue, so a frozen
	# shell cannot read the hot water as a separate shattering hit.
	var first_jet := spec.form == "beam" and not struck.has(f.get_instance_id())
	var h := Water.hit(self,f,p,pos,way,k*float(cfg.scald_k),"burn")
	if first_jet:
		# The stream leaves a shallow scald even though the impulse is
		# divided across several beats. No extra heat or impact.
		eats(h,float(cfg.jet_bite_m))
	if h != null:
		h.set_meta(&"bone_safe",true)
		_wash(f,at,r)
		note("scalded",h.momentum())


func _curtain() -> void:
	for f: Fighter in others():
		if struck.has(f.get_instance_id()):
			continue
		for foot: Vector3 in posts:
			if flat_gap(f,foot) > float(cfg.wall_m):
				continue
			var at := foot+UP*0.89
			var p := brushes(f,at,float(cfg.wall_m)) if f is Creature else f.torso
			if p == null or not sees(at,p.global_position) or absf(p.global_position.y-at.y) > float(cfg.wall_h_m)*0.6:
				continue
			_warm(at,1.15)
			_pour(at,float(cfg.wall_m))
			_scald(f,p,flat_aim(),0.9,at,1.2)
			break


func _step_jet() -> void:
	var a: Vector3 = jet.from
	var to: Vector3 = jet.to
	var n := clampi(ceili(a.distance_to(to)/0.85),1,24)
	for i in n:
		_warm(a.lerp(to,float(i+1)/n),0.51)
	if not jet.hit.is_empty():
		_open(to-jet.dir*0.05,float(cfg.beam_r),float(cfg.beat_k),jet.hit.get("fighter"))


func _dry(p: VoxelPart) -> void:
	var added := float(wet[p].added)
	wet.erase(p)
	if Water.live(p) and is_instance_valid(Matter.current):
		Matter.current.add_part(p,"wet",-added)
		if is_instance_valid(p.fighter) and not p.fighter is Creature:
			ClothLayer.soak(p.fighter,p,p.global_position,-added)
		note("dry",p.part_name)


func work(dt: float) -> void:
	for spray: Dictionary in sprays:
		spray.t += dt
	sprays = sprays.filter(func(s): return s.t < cfg.spray_s)
	pools = pools.filter(func(pool): return pool.left > 0.0 and pool.has("zone") and home.water_floor.pools.any(func(q): return is_same(q,pool)))
	for p: Variant in wet.keys():
		if not is_instance_valid(p) or p.severed or not is_instance_valid(p.fighter):
			wet.erase(p)
			continue
		var s: Dictionary = wet[p]
		var foot := ground(p.fighter.torso.global_position)
		if foot.is_finite() and home.soaked(foot):
			s.away = 0.0
		else:
			s.away += dt
		if retired or s.away >= float(cfg.dry_s) or age > spec.duration_s+float(cfg.life_s):
			_dry(p)
	if retired or age >= spec.duration_s:
		posts.clear()
		geyser = Vector3.INF
	if not posts.is_empty():
		_curtain()
	jet = stream(dt)
	if age >= _next and not jet.is_empty():
		_next = age+float(cfg.beat_s)
		_step_jet()
	if geyser.is_finite() and age >= _next:
		_next = age+float(cfg.pulse_s)
		_wave += 1.0
		_open(geyser+UP*0.66,float(cfg.geyser_m),float(cfg.pulse_k))
		if _wave >= float(cfg.pulse_n):
			geyser = Vector3.INF
	var f := sprung()
	if f != null:
		var point: Vector3 = trap.at
		trap.clear()
		_open(point+UP*0.49,spec.radius_m+0.45,1.0,f)


func water(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"turned") and p.pos.distance_to(at) <= r+p.radius and sees(at,p.pos):
			p.set_meta(&"turned",true)
			var side := 1.0 if p.vel.cross(at-p.pos).y <= 0.0 else -1.0
			p.vel = p.vel.rotated(UP,side*float(cfg.bend_rad))*0.8
			splash(p.pos,UP,8,1.7,0.06,[Art.ICE,Art.FOAM])
			note("deflected")


func cold(at: Vector3, r: float) -> void:
	for pool: Dictionary in pools.duplicate():
		if not pool.has("zone") or (pool.at as Vector3).distance_to(at) > r+float(pool.r) or not sees(at+UP*0.08,pool.at+UP*0.08):
			continue
		pools.erase(pool)
		home.water_floor.pools.erase(pool)
		if ice == null:
			make_ice(float(cfg.slick_s))
		ice.pour(pool.at,pool.r)
		note("refrozen",pool.at)


func flame(at: Vector3, r: float) -> void:
	melt(at,r)
	for part: Variant in wet.keys():
		if is_instance_valid(part) and part.global_position.distance_to(at) <= r and sees(at,part.global_position):
			_dry(part)


func hazard(at: Vector3) -> Vector3:
	for foot: Vector3 in posts:
		if near_flat(foot,at,float(cfg.wall_m)):
			return foot
	if not trap.is_empty() and near_flat(trap.at,at,trap.r):
		return trap.at
	if geyser.is_finite() and near_flat(geyser,at,float(cfg.geyser_m)):
		return geyser
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self,out)
	if ice != null:
		ice.paint(out)


func glows() -> Array:
	if geyser.is_finite():
		return [{"at":geyser+UP*0.54,"c":Art.HOT,"e":1.55,"r":2.5}]
	if not sprays.is_empty():
		return [{"at":sprays.back().at,"c":Art.ICE,"e":1.54,"r":2.4}]
	return []

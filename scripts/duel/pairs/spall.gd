extends "res://scripts/duel/pairs/relay_light.gd"
## The side of the wall determines the line of attack, never a homing
## target. A plain floor without stone supports only the pinpoint strike.
const Art := preload("res://scripts/duel/pairs/spall_art.gd")
var faults := []
var primed := {}
var _plates := 0


func release_look() -> Dictionary:
	return {"chunks":[Art.SLATE, Art.PEARL], "sparks":[Art.HEAT, Art.GOLD], "light":Art.HEAT, "n":12}


func busy() -> bool:
	return super() or not faults.is_empty()


static func mineral(col: Object) -> bool:
	if not is_instance_valid(col):
		return false
	var block := SolidPieces.breakable_of(col)
	if block != null:
		return not block.broken and block.kind in ["stone","marble","brick","granite"]
	return String(col.get_meta(&"material",col.get_meta(&"kind",""))) in ["marble","stone","granite","brick","rock","cobble"]


func _face(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a,b,MASK)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h if not h.is_empty() and mineral(h.collider) else {}


func _plate(face: Dictionary, k: float) -> bool:
	if face.is_empty() or not mineral(face.collider) or _plates >= 14 or k <= 0.0:
		return false
	var at: Vector3 = face.position
	var normal: Vector3 = face.normal
	if normal.is_zero_approx() or not sees(at + normal * 0.02,at + normal * 0.18):
		return false
	var speed := Tuning.f("combo.spall.speed")
	var mass := minf(Tuning.f("combo.spall.flake_mass"), k * budget / speed)
	var p := throw_body("earth", mass * speed, _flake, Art.flying, at + normal * float(cfg.grit_m), normal, speed)
	if p == null:
		return false
	p.hits = 1
	p.mass_kg = mass
	p.kind = "blunt"
	p.set_meta(&"flake", normal)
	_plates += 1
	var block := SolidPieces.breakable_of(face.collider)
	if block != null:
		# Breakable owns serialization, voxel chipping and load-bearing limits.
		block.struck(at,maxf(Breakable.J_MIN,float(cfg.quarry_J) * sqrt(k)),normal)
	home.scar.mark(at,float(cfg.flake_m),"char")
	faults.append({"at":at, "n":normal, "born":age})
	splash(at,normal,8,2.2,0.052,[Art.SLATE,Art.PEARL,Art.GOLD],0.75)
	cue("brand_clang",at)
	note("flaked", p)
	return true


func _flake(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if retired:
		return
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if hit.body:
		var f: Fighter = hit.fighter
		var way: Vector3 = hit.dir
		if not is_instance_valid(f) or not home.can_hit(f) or f == source or DuelDodge.passing(f) or (not f is Creature and friend(f)):
			return
		if not warded(f,way,hit.at,"earth"):
			var first := not struck.has(f.get_instance_id())
			var h := blow(f, hit.part, hit.at, way, p.mass_kg * float(hit.speed), "earth")
			if h != null:
				eats(h, float(cfg.pit_m))
				h.set_meta(&"bone_safe",true)
				if first:
					pay_off(f, way, float(cfg.recoil_mps) * 1.34, Art.flash(), "earth")
				note("side_hit", way)
	splash(hit.at, -hit.dir, 13, 2.7, 0.05, [Art.SLATE, Art.GOLD], 0.75)


func focus(hit: Dictionary, at: Vector3, dir: Vector3, k: float) -> void:
	if hit.is_empty():
		return
	if hit.get("fighter") != null:
		var h := skin_hit(hit.fighter,hit.part,dir,k * float(cfg.pebble_k),Art.GOLD,"blunt")
		if h != null:
			splash(at,-dir,7,1.74,0.043,[Art.PEARL,Art.SLATE],0.72)
			note("pebble",at)
		return
	if not _plate({"position":at,"normal":hit.n,"collider":hit.collider}, k):
		splash(at,-dir,5,1.62,0.036,[Art.GOLD,Art.PEARL],0.93)
		note("no_stone",at)


func wall() -> void:
	super()
	for foot: Vector3 in posts:
		var ray := _face(foot + UP * 1.74, foot - UP * 0.11)
		if not ray.is_empty():
			_plate(ray,1.0 / maxi(1,posts.size()))


func crossing(f: Fighter, foot: Vector3) -> void:
	if not struck.has(f.get_instance_id()):
		relay(f,foot + UP * 0.55,true)


func nova() -> void:
	super()
	for foot: Vector3 in ring(int(cfg.ring_n), spec.radius_m * 0.78):
		_plate(_face(foot + UP * 0.42,foot - UP * 0.19),1.0 / float(cfg.ring_n))


func rune() -> void:
	var face := _face(ev.tip,ev.lock_point + ev.aim_dir * 0.3)
	if not face.is_empty():
		primed = face
		var p: Vector3 = face.position + face.normal * 0.44
		var foot := ground(p)
		if foot.is_finite():
			set_trap(foot,spec.radius_m)
			note("primed",face.position)
			return
	super()


func sprung_light(f: Fighter,foot: Vector3) -> void:
	if not primed.is_empty() and is_instance_valid(primed.collider) and sees(primed.position + primed.normal * 0.03,f.torso.global_position):
		_plate(primed,float(cfg.chip_k))
	primed.clear()
	super(f,foot)


func lamp_light(f: Fighter, dt: float) -> void:
	var mark := skin_at(f,lamp)
	var pick := {}
	var best := 0.78
	for i in 8:
		var d := Vector3.RIGHT.rotated(UP, i * TAU / 8.0)
		var face := _face(mark,mark + d * float(cfg.seek_m))
		if not face.is_empty():
			var point: Vector3 = face.position + face.normal * 0.14
			var score: float = (face.normal as Vector3).dot(point.direction_to(mark))
			if score > best and sees(lamp,point):
				pick = face
				best = score
	if pick.is_empty():
		super(f,dt)
		return
	var goal: Vector3 = pick.position + pick.normal * 0.14
	lamp = lamp.move_toward(goal,dt * float(cfg.hunt_mps))
	if lamp.distance_to(goal) < 0.16:
		if strand(lamp,pick.position):
			_plate(pick,1.0)
		lamp = Vector3.INF


func palm(_dt: float, _last: Vector3, tip: Vector3) -> void:
	if age < _optic_next:
		return
	var hand := casting_arm()
	if not is_instance_valid(hand):
		return
	var a := hand.global_position
	var face := _face(a,a + a.direction_to(tip) * float(cfg.palm_m))
	if not face.is_empty() and strand(a,face.position) and _plate(face,1.0):
		coat = 0.0
		note("palm")
	_optic_next = age + 0.073


func work(dt: float) -> void:
	super(dt)
	faults = faults.filter(func(s): return age < float(s.born) + float(cfg.scar_s))
	if trap.is_empty():
		primed.clear()
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")


func felt(school: String, at: Vector3, r: float, _energy: float, away: Vector3) -> void:
	if school != "air":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r and not p.has_meta(&"washed"):
			var lateral := p.vel.normalized().cross(UP)
			if lateral.length_squared() < 0.001:
				lateral = Vector3.RIGHT
			if away.is_finite() and lateral.dot(at - away) < 0.0:
				lateral = -lateral
			p.vel = p.vel * 0.72 + lateral.normalized() * float(cfg.wash_mps)
			p.set_meta(&"washed", true)
			note("blown", at)


func paint(out: Array) -> void:
	paint_light(out, Art.GOLD)
	Art.paint(self,out)


func glows() -> Array:
	if lamp.is_finite():
		return [{"at":lamp,"c":Art.HEAT,"e":0.82,"r":1.67}]
	if not faults.is_empty():
		return [{"at":faults.back().at,"c":Art.HEAT,"e":0.37,"r":1.14}]
	return []

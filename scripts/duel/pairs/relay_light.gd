extends "res://scripts/duel/pairs/needle.gd"
## The five non-projectile forms place visible light sources in the world.
## A trap must really spring, a gate checks each crossing, a lens sees its prey.
var posts := []
var lamp := Vector3.INF
var halo := Vector3.INF
var _optic_next := 0.0
var _pulse_at := {}
var _wand_prev := Vector3.INF


func wall() -> void:
	posts = row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k))
	lasting = true


func nova() -> void:
	halo = source.torso.global_position


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		lamp = at + UP * float(cfg.rise_m)
		lasting = true


func imbue() -> void:
	lasting = true
	set_coat(_shed)
	_wand_prev = ev.tip


func _shed(h: HitEvent, sleeve: VoxelPart) -> void:
	if is_instance_valid(sleeve):
		splash(sleeve.global_position,-h.velocity.normalized(),8,1.4,0.052,[Color("fffbe0"),Color("fca340")],1.4)
		note("shed")


func busy() -> bool:
	return super() or not posts.is_empty() or lamp.is_finite() or halo.is_finite()


func target_part(f: Fighter, from: Vector3, low: bool) -> VoxelPart:
	if low:
		return leg(f)
	if f is Creature:
		return brushes(f, from, float(cfg.hunt_m))
	return f.torso


func relay(f: Fighter, from: Vector3, low: bool, k := 1.0) -> void:
	if not _light_target(f):
		return
	var p := target_part(f,from,low)
	if not is_instance_valid(p) or p.severed or p.missing or not sees(from,p.global_position):
		return
	var d := from.direction_to(p.global_position)
	if d.is_zero_approx():
		d = flat_aim()
	# This synthetic leg does not go through beam_contact. Clip it at
	# the Ward, and let a shadow in front of the pane intercept first.
	var end := p.global_position
	var covered := DuelWard.covers(f, d)
	if covered and not from.is_equal_approx(end):
		end = Geometry3D.get_closest_point_to_segment(SpellPhysics.pane(f, from).at, from, end)
	if not strand(from, end, null if covered else f) or warded(f, d, end, "light"):
		return
	focus({"at":p.global_position,"n":-d,"fighter":f,"part":p,"collider":p},p.global_position,d,k)


func crossing(f: Fighter, foot: Vector3) -> void:
	relay(f,foot + UP * 0.66,false)


func sprung_light(f: Fighter, foot: Vector3) -> void:
	relay(f,foot + UP * 0.12,true)


func halo_light(f: Fighter) -> void:
	relay(f,halo,true)


func palm(_dt: float, _last: Vector3, _tip: Vector3) -> void: pass


func lamp_light(f: Fighter, dt: float) -> void:
	var at := f.torso.global_position
	var next := lamp.move_toward(at,float(cfg.hunt_mps) * dt)
	if sees(lamp,next):
		lamp = next
	if age > _optic_next:
		_optic_next = age + float(cfg.beat_s)
		relay(f,lamp,false)
		if struck.has(f.get_instance_id()):
			lamp = Vector3.INF


func work(dt: float) -> void:
	super(dt)
	if retired or age > spec.duration_s:
		posts.clear()
		lamp = Vector3.INF
	if retired:
		halo = Vector3.INF
		coat = 0.0
		return
	if not posts.is_empty():
		for f: Fighter in others():
			if age < float(_pulse_at.get(f, -1.0)):
				continue
			for foot: Vector3 in posts:
				if flat_gap(f,foot) <= float(cfg.wall_half_m) and absf(f.torso.global_position.y - foot.y) <= float(cfg.wall_high_m):
					_pulse_at[f] = age + float(cfg.beat_s)
					crossing(f,foot)
					break
	if halo.is_finite():
		var u := minf(1.0, age / float(cfg.ring_s))
		for found: Array in near(halo, spec.radius_m * u):
			var f: Fighter = found[0]
			if not struck.has(f.get_instance_id()):
				halo_light(f)
		if u >= 1.0:
			halo = Vector3.INF
	var caught := sprung()
	if caught != null:
		var foot: Vector3 = trap.at
		trap.clear()
		sprung_light(caught,foot)
	if lamp.is_finite() and age >= float(cfg.hunt_s):
		var best := float(cfg.hunt_m)
		var victim: Fighter
		for f: Fighter in others():
			if not home.can_hit(f) or DuelDodge.passing(f):
				continue
			var point := skin_at(f,lamp)
			var gap := lamp.distance_to(point)
			if gap < best and sees(lamp,point):
				best = gap
				victim = f
		if is_instance_valid(victim):
			lamp_light(victim,dt)
	if coat > 0.0:
		var tip := ev.caster.tip()
		palm(dt,_wand_prev,tip)
		_wand_prev = tip


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at,at,float(trap.r)):
		return trap.at
	for foot: Vector3 in posts:
		if near_flat(foot,at,float(cfg.wall_half_m)):
			return foot
	return Vector3.INF

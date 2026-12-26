extends "res://scripts/duel/pairs/pair_forms.gd"
## Air + Telekinesis. A white gust runs past a single joint held by a
## violet hand. Turning and falling spend just one control claim.
const Gale := preload("res://scripts/duel/pairs/gale.gd")
const Pivot := preload("res://scripts/duel/pairs/whiplash_pivot.gd")
const Art := preload("res://scripts/duel/pairs/whiplash_art.gd")
var wind: Gale
var grips: Array[Pivot] = []
var gate: Array[Vector3] = []
var mast := Vector3.INF
var rotating := Vector3.ZERO
var _tick := 0.0
var _broken := false
var _pulse := false


func start() -> void:
	wind = Gale.new(self,float(cfg.wind_mps))
	wind.on_body = _touch_body
	super()


func release_look() -> Dictionary:
	return {"chunks":Art.WHITE,"sparks":Art.WHITE,"light":Art.WHITE[0],"n":13}


func busy() -> bool:
	return not grips.is_empty() or not gate.is_empty() or mast.is_finite() or not wind.gusts.is_empty()


func bolt() -> void:
	wind.blow(ev.tip,ev.aim_dir,float(cfg.fan_deg),float(cfg.range_m),float(cfg.blow_s))
	cue("snow_wind",ev.tip)


func burst() -> void:
	wind.blow(ev.tip,ev.aim_dir,float(cfg.burst_deg),float(cfg.burst_m),float(cfg.blow_s),0.91)
	cue("snow_wind",ev.tip)


func beam() -> void:
	super()
	cue("snow_wind",ev.tip)


func nova() -> void:
	var at := source.torso.global_position
	wind.blow(at,flat_aim(),180.0,float(cfg.nova_m),float(cfg.blow_s),0.84)
	cue("snow_wind",at)


func wall() -> void:
	lasting = true
	for at: Vector3 in row(int(cfg.wall_n),float(cfg.wall_half_m)):
		gate.append(at)
	if not gate.is_empty():
		cue("snow_wind",gate[gate.size()/2])


func raise() -> void:
	mast = spot_ahead()
	if mast.is_finite():
		lasting = true
		rotating = flat_aim()
		cue("snow_wind",mast)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at,minf(spec.radius_m,float(cfg.rune_m)))
		cue("hand_close",at)


func imbue() -> void:
	set_coat(func(h: HitEvent, part: VoxelPart) -> void:
		if retired:
			return
		var dir := (-h.velocity).slide(UP).normalized()
		if dir.is_zero_approx():
			dir = flat_aim()
		var at := part.global_position
		coat = 0.0
		note("shed",age)
		wind.blow(at,dir,58.0,float(cfg.coat_m),float(cfg.blow_s),0.82)
		cue("snow_wind",at))
	cue("hand_close",source.torso.global_position)


func _touch_body(f: Fighter, way: Vector3, k: float, _dt: float, g: Dictionary) -> void:
	if _pulse and spec.form in ["bolt","beam","imbue"]:
		return
	_take(f,g.from,way,k)


## Choose a near joint on the actual body. A trap takes the stepping shin,
## a coat the reaching arm. A creature offers only its exposed surface.
func _joint(f: Fighter, at: Vector3) -> VoxelPart:
	if f is Creature:
		return brushes(f,at,99.0)
	var best := INF
	var found: VoxelPart
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.freeze:
			continue
		var limb := String(p.part_name)
		var arm := limb.begins_with("forearm") or limb.begins_with("upperArm")
		var shin := limb.begins_with("shin")
		if not (arm or shin or limb.begins_with("thigh")):
			continue
		if (spec.form == "rune" and not shin) or (spec.form == "imbue" and not arm):
			continue
		var d := p.global_position.distance_squared_to(at)
		if d < best and sees(at,p.global_position):
			best = d
			found = p
	return found


func _take(f: Fighter, from: Vector3, way: Vector3, k: float) -> void:
	if not is_instance_valid(f) or not f.alive or not home.can_hit(f) or friend(f) or struck.has(f.get_instance_id()) or DuelDodge.passing(f):
		return
	var dir := way.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	var skin := skin_at(f,from)
	if not sees(from,skin) or warded(f,dir,skin,"air"):
		return
	var part := _joint(f,from)
	var chest := part if f is Creature else f.torso
	if not is_instance_valid(chest):
		return
	var low := Pivot.low(f)
	var brace := Pivot.braced(f,dir,float(cfg.brace_m))
	var reduced := low or brace
	var amount := clampf(k,0.49,1.0)*(0.32 if reduced else 1.0)
	var h := blow(f,chest,skin-dir*0.16,dir,budget*float(cfg.hit_k)*amount,"air","blunt")
	if h == null:
		return
	_pulse = true
	h.set_meta("bone_safe",true)
	# The rest of the pressure is the payoff. A braced body only feels
	# the shallow impact. There is no delayed full-strength shove.
	KnockbackModel.set_push(h,0.12 if reduced else 0.35)
	eats(h,float(cfg.bite_m)*minf(1.0,amount*1.6))
	note("struck",f)
	splash(skin,dir,13,2.5,0.082,Art.WHITE)
	if reduced:
		note("braced" if brace else "low",f)
		return
	pay_off(f,dir,float(cfg.recoil_mps)*sqrt(amount),{"kind":"plaster","colors":Art.WHITE,
		"size":0.044,"fill":0.16,"climb_s":0.11,"burn_s":0.16,"linger_s":0.47,"top":0.93},"air")
	if _broken or part == null or f.state != "stand" or Knockback.guarded(f) or (not f is Creature and (f.in_air() or f.jump_t > 0.0)):
		return
	if float(home.room.yields(f)) <= 0.0 or not RuneTrap.claim_control(f,float(cfg.yank_s)+float(cfg.down_s)):
		return
	var g := Pivot.new()
	add_child(g)
	g.begin(f,part,dir,cfg)
	grips.append(g)
	note("held",String(part.part_name))
	cue("hand_close",part.global_position)


func _crossings() -> void:
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) or f.in_air():
			continue
		for foot: Vector3 in gate:
			var at := foot+UP*0.81
			var d := skin_at(f,at)-at
			if absf(d.y) > 1.05 or d.slide(UP).length() > float(cfg.trip_m):
				continue
			var speed := f.torso.linear_velocity.slide(UP)
			var dir := flat_aim()
			if (speed.length() > 0.22 and speed.dot(dir) < 0.0) or (speed.length() <= 0.22 and d.dot(dir) < 0.0):
				dir = -dir
			var from := at-dir*0.35
			if sees(at,from) and sees(from,skin_at(f,from)):
				_take(f,from,dir,0.92)
				break


func _watch(dt: float) -> void:
	if age > spec.duration_s:
		gate.clear()
		mast = Vector3.INF
	if age < float(cfg.arm_s):
		return
	if not trap.is_empty():
		var f := sprung()
		if f != null:
			var at: Vector3 = trap.at+UP*0.17
			var dir := (skin_at(f,at)-at).slide(UP).normalized()
			if dir.is_zero_approx():
				dir = flat_aim()
			_take(f,at,dir,1.0)
			wind.blow(at+UP*0.4,dir,55.0,float(cfg.rune_m),0.23,0.62)
			trap = {}
	if not gate.is_empty():
		_crossings()
	if mast.is_finite():
		rotating = rotating.rotated(UP,dt*3.4)
		if _tick <= 0.0:
			_tick = 0.12
			wind.blow(mast+UP*0.92,rotating,22.0,float(cfg.post_m),0.18,0.9)


func work(dt: float) -> void:
	if retired or not is_instance_valid(source) or not source.alive:
		gate.clear()
		mast = Vector3.INF
		wind.gusts.clear()
		held = -1.0
		coat = 0.0
		trap = {}
		for g: Pivot in grips:
			g.release("gone")
	else:
		_tick -= dt
		_watch(dt)
		var jet := stream(dt)
		if not jet.is_empty() and _tick <= 0.0:
			_tick = 0.11
			wind.blow(jet.from,jet.dir,float(cfg.beam_deg),float(cfg.beam_m),0.15)
		wind.step(dt)
	for g: Pivot in grips.duplicate():
		g.step(self,dt)
		if g.done:
			note("released",g.why)
			grips.erase(g)
			g.queue_free()


## Earth interrupts only gusts it meets, without undoing an earlier hit.
func felt(school: String, at: Vector3, _r: float, _energy: float, _from: Vector3) -> void:
	if school != "earth":
		return
	for g: Dictionary in wind.gusts.duplicate():
		if float(wind.at(g,at)[0]) > 0.0 and sees(g.from,at):
			wind.gusts.erase(g)
			note("stopped",at)


func arcane(at: Vector3, r: float) -> void:
	for g: Pivot in grips:
		if not g.done and not g.dropped and is_instance_valid(g.limb) and g.limb.global_position.distance_to(at) < r+0.3 and sees(at,g.limb.global_position):
			g.release("arcane")
			note("unbound",at)
	for gust_: Dictionary in wind.gusts:
		if float(wind.at(gust_,at)[0]) > 0.0 and sees(gust_.from,at):
			_broken = true


func hazard(at: Vector3) -> Vector3:
	for foot: Vector3 in gate:
		if near_flat(foot,at,float(cfg.trip_m)):
			return foot
	if not trap.is_empty() and near_flat(trap.at,at,trap.r):
		return trap.at
	if mast.is_finite() and near_flat(mast,at,float(cfg.post_m)):
		return mast
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self,out)


func glows() -> Array:
	for g: Pivot in grips:
		if not g.done and not g.dropped and is_instance_valid(g.limb):
			return [{"at":g.limb.global_position,"c":Art.Hand.MAIN,"e":1.35,"r":2.0}]
	return []

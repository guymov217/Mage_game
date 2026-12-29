extends "res://scripts/duel/pairs/ice_lottery.gd"
## An ice shell hides a named payload. The moving core, never a HUD
## icon, settles by physical range. Time can expose it early.
var fixed := false


func start() -> void:
	super()
	if not retired:
		_read_range()


func _fix(at: Vector3) -> void:
	if fixed:
		return
	fixed = true
	note("exposed",true_colour)
	note("core_at",at)
	cue("prism_split",at)


func _read_range() -> void:
	if fixed or retired or true_colour.is_empty():
		return
	var reach := Tuning.f("combo.chaos.core_clear_m")
	var closest := ev.tip
	for p: SolidPieces.Piece in _live_ice():
		if p.pos.distance_squared_to(ev.lock_point)<closest.distance_squared_to(ev.lock_point):
			closest = p.pos
	if closest.distance_to(ev.lock_point)<=reach or spec.form in ["nova","imbue"]:
		_fix(closest)
	elif age>=float(cfg.settle_s) and _live_ice().is_empty():
		_fix(ev.lock_point if ev.lock_point.is_finite() else ev.tip)


func step(dt: float) -> void:
	super(dt)
	_read_range()


func _landed(f: Fighter) -> void:
	super(f)
	if is_instance_valid(f) and told.get("pressure",-1)==f.get_instance_id():
		_fix(f.torso.global_position)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if school=="time":
		if not retired and is_instance_valid(source) and is_instance_valid(actor) and _hit_roll(actor,at,r):
			_fix(at)
			note("time_fixed",true_colour)
		return
	super(school,at,r,energy,from_)


func _shard(out: Array,p: Vector3,d: Vector3,side: Vector3,tint: Color) -> void:
	var v := d.cross(side).normalized()
	var tip := p+d*0.225
	for j in 3:
		var a := j*TAU/3.0+(0.0 if quiet or fixed else 9.7*age)
		var wing := p-d*0.15+(cos(a)*side+sin(a)*v)*0.127
		Etch.line(out,tip,wing,0.038,CYAN,0.66)
		Etch.line(out,wing,p-d*0.11,0.043,RIME,0.5)
	Etch.line(out,p-d*0.115,p+d*0.108,0.087,tint,1.18)


func _marks(out: Array) -> void:
	if true_colour.is_empty() or not is_instance_valid(source):
		return
	var pieces := _live_ice()
	var d := ev.aim_dir.normalized()
	var side := flat_aim().cross(UP)
	var tint := Die.color(true_colour if fixed else hint)
	if not fixed:
		tint = tint.lerp(PINK,0.25 if quiet else 0.32+0.29*sin(31.0*age))
	for p: SolidPieces.Piece in pieces:
		_shard(out,p.pos,d,side,tint)
	if pieces.is_empty() and age<float(cfg.mark_s):
		var q := smoothstep(0.0,float(cfg.mark_s),age)
		_shard(out,ev.tip+d*(0.4+q*0.76)+UP*(0.14*sin(q*PI)),d,side,tint)

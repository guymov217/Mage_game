extends "res://scripts/duel/pairs/wet_freight.gd"
## Animation first. The charge removes actual wet floor matter. Charge,
## freeze and friction disappear with the consumed patch. A frozen
## drink hits with its mass but cannot soak a sleeve or leave a puddle.
var volume := 0.0
var swallowed := []
var released := false
var rail_next := 0.0


func power_k() -> float:
	return float(cfg.dry_k)+amount*float(cfg.heavy_k)


func _add_water(litres: float,at: Vector3) -> void:
	var cap := Tuning.f("combo.drinker.max_load")
	volume = minf(cap,volume+maxf(0.0,litres))
	amount = volume/cap
	note("load_kg",volume)
	if wake_points.size()<9:
		wake_points.append(at)
	splash(at+UP*0.047,UP,7,1.71,0.059,[FOAM,SEA],0.88)


func _drink(foot: Vector3) -> void:
	if iced or released or not foot.is_finite() or (sampled.is_finite() and sampled.distance_to(foot)<0.152):
		return
	sampled = foot
	# Remove entire patches, even after the physical load saturates.
	# RoomWater.take also unwinds legacy slipperiness and old zone art.
	for i: int in int(cfg.per_sample):
		var reach := float(cfg.drink_m)
		var patch := {}
		for pond: Dictionary in home.water_floor.pools:
			var d := foot.distance_to(pond.at)
			if d<reach+float(pond.r) and absf(foot.y-pond.at.y)<0.46 and sees(foot+UP*0.12,pond.at+UP*0.12):
				patch = pond
				break
		# A wide pond touching the lane grants no claim to the
		# smaller, nearer pool whose own edge lies outside it.
		if not patch.is_empty():
			home.water_floor.pools.erase(patch)
			patch.erase("zone")
		else:
			patch = home.water_floor.take(foot,reach)
		if patch.is_empty():
			break
		var area := PI*pow(float(patch.r),2.0)
		_add_water(area*float(cfg.depth_kg),patch.at)
		swallowed.append({"at":patch.at,"charged":float(patch.get("charge",0.0))>0.0,"cold":float(patch.get("chill",0.0))>0.0})
		note("drank",swallowed.size())


func launched(_p: SolidPieces.Piece) -> void:
	if spec.form=="raise":
		released = false
		iced = false
		amount = 0.0
		volume = 0.0
		sampled = Vector3.INF


func traverse(p: SolidPieces.Piece,foot: Vector3) -> void:
	_drink(foot)
	var line: Dictionary = charges[p.id]
	var gain := 1.0+amount*float(cfg.heavy_k)
	if not line.has("mass"):
		line["mass"] = p.mass_kg
	p.mass_kg = float(line.mass)*gain


func sample_at(at: Vector3) -> void:
	_drink(_floor(at))


func scatter(cone: bool) -> void:
	var a := feet_point()
	_drink(a)
	if not cone:
		for i in 9:
			var pt := a+flat_aim().rotated(UP,TAU*i/9.0)*float(cfg.ring_m)
			if sees(a+UP*0.16,pt+UP*0.16):
				_drink(_floor(pt))


func _release(at: Vector3) -> void:
	if released:
		return
	released = true
	if iced:
		note("solid_burst",at)
		return
	var foot := _floor(at)
	if foot.is_finite():
		var radius := float(cfg.splash_m)+amount*float(cfg.gain_m)
		var pool: Dictionary = home.water_floor.lay(foot,radius,float(cfg.pool_s))
		if not pool.is_empty():
			note("released",pool)


func on_arrival(_f: Fighter,_p: VoxelPart,at: Vector3,_d: Vector3,_k: float) -> void:
	if spec.form not in ["burst","nova"]:
		_release(at)


func _break(at: Vector3,d: Vector3) -> void:
	super(at,d)
	_release(at)


func cold(at: Vector3,r: float) -> void:
	if retired or released or iced:
		return
	for point: Vector3 in _points():
		if point.distance_to(at)<=r+0.39 and sees(at,point):
			iced = true
			note("frozen_load",volume)
			cue("ice_crack",point)
			break


func water(at: Vector3,r: float) -> void:
	if not is_instance_valid(gate) or gate.broken or iced or released:
		return
	var gap := gate.global_position+UP*float(cfg.wall_height_m)*0.49
	var side := flat_aim().cross(UP)*float(cfg.wall_half_m)
	var point := Geometry3D.get_closest_point_to_segment(at,gap-side,gap+side)
	if point.distance_to(at)<=r+0.77:
		_add_water(float(cfg.jet_kg),point)
		note("caught_water",volume)


func trail_tick(_dt: float) -> void:
	if not is_instance_valid(gate) or gate.broken or age<rail_next:
		return
	rail_next = age+float(cfg.read_s)
	var side := flat_aim().cross(UP)*float(cfg.wall_half_m)*0.83
	for i in range(-1,2):
		_drink(gate.global_position+side*i+flat_aim()*0.27)


func detail(out: Array) -> void:
	super(out)
	var t := 0.0 if rest else age
	if spec.form=="wall" and is_instance_valid(gate) and not gate.broken:
		# Three open funnels follow the same three intakes sampled by trail_tick.
		# The travelling beads show suction and the liquid level follows the load.
		var span := flat_aim().cross(UP)*float(cfg.wall_half_m)*0.83
		var flow := ICE if iced else FOAM
		for slot in range(-1,2):
			var foot := gate.global_position+span*slot
			var lip := foot+UP*float(cfg.wall_height_m)
			var scale_k := 1.0 if slot else 1.19
			for sign_: float in [-1.0,1.0]:
				var side_way := flat_aim().cross(UP)*sign_
				var bend := lip+(side_way*0.18+UP*0.39)*scale_k
				var rim := lip+(side_way*0.49+UP*0.86)*scale_k
				Ink.line(out,lip,bend,0.135,SEA,0.59)
				Ink.line(out,bend,rim,0.114,flow,1.03)
				Ink.line(out,rim,rim+side_way*0.071-UP*0.14,0.091,BRASS,0.72)
				var y := fposmod(t*1.62+0.21*slot+sign_*0.11,1.0) if not iced else 0.51
				out.append(VoxelShape.cube(rim.lerp(lip,y),0.115,flow,1.36))
			if amount>0.0:
				var wave := 0.0 if iced else sin(t*4.21+slot)*0.035
				var level := lip+UP*scale_k*(0.29+amount*0.44+wave)
				var half := span.normalized()*scale_k*(0.13+amount*0.27)
				Ink.line(out,level-half,level+half,0.108,flow,1.32)
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight():
			continue
		var side := flat_aim().cross(UP)
		for i in 9:
			var d := side.rotated(p.vel.normalized(),TAU*i/9.0+t*4.39)
			var at := p.pos+d*(0.21+0.126*amount)
			Ink.line(out,at,at-p.vel.normalized()*0.19,0.04+amount*0.061,ICE if iced else FOAM,1.28)

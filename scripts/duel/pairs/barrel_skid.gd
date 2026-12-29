extends "res://scripts/duel/pairs/wet_freight.gd"
## Water first. The opening jet can be bent. The barrel that follows
## keeps its heading even when the victim steps out of the way.
var skating := false
var bent := false
var frozen_track := false
var slot_held := false


func wake_stock() -> Dictionary:
	var from := source.torso.global_position
	var stock := Stock.nearest(court,from,false)
	if stock.is_empty() or not Slots.enough(self):
		return {}
	return stock


const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")


func start() -> void:
	super()
	if prop.is_empty():
		return
	note("wet_mass",float(prop.kg)*Tuning.f("combo.water_animation.mass_mult"))
	if spec.form not in ["raise","nova","burst"]:
		post = Post.new()
		post.cast = self
		post.set_meta(&"raised_by",source.get_instance_id())
		court.add_child(post)
		slot_held = true


func _free_post() -> void:
	if slot_held and not retired:
		if is_instance_valid(gate) or not trap.is_empty() or coat>0.0 or held>=0.0 or not backs.is_empty() or not wake.is_empty():
			return
		for p: SolidPieces.Piece in thrown:
			if p.in_flight():
				return
	slot_held = false
	super()


func _charge(from: Vector3,dir: Vector3,k: float) -> void:
	var foot := _floor(from)
	var a := foot+UP*float(cfg.roll_m) if foot.is_finite() else from
	var d := dir.slide(UP).normalized()
	if not sees(from,a) or d.is_zero_approx():
		return
	super(a,d,k)
	note("water_jet",a)


func launched(p: SolidPieces.Piece) -> void:
	skating = true
	p.mass_kg *= Tuning.f("combo.water_animation.mass_mult")
	p.bounces = 0
	p.hits = 1
	note("skate",p.id)


func power_k() -> float:
	return sqrt(Tuning.f("combo.water_animation.mass_mult"))


func _drop(foot: Vector3) -> void:
	if not foot.is_finite() or wake_points.size()>=int(cfg.drops) or (last_drop.is_finite() and foot.distance_to(last_drop)<float(cfg.gap_m)):
		return
	var patch: Dictionary = home.water_floor.lay(foot,float(cfg.wet_m),float(cfg.trail_s))
	if not patch.is_empty():
		wake_points.append(foot)
		last_drop = foot
		note("trail",patch)


func traverse(p: SolidPieces.Piece,foot: Vector3) -> void:
	_drop(foot)
	if p.pos.y-foot.y>float(cfg.roll_m)+0.39:
		return
	var line: Dictionary = charges[p.id]
	if not line.boosted:
		for patch: Dictionary in home.water_floor.pools:
			if float(patch.chill)>0.0 and foot.distance_to(patch.at)<float(patch.r) and sees(foot+UP*0.16,patch.at+UP*0.16):
				line.boosted = true
				frozen_track = true
				note("fast",p.id)
				break
	var speed := by_size("speed_mps")*(float(cfg.skate_k) if line.boosted else 1.0)
	var y := clampf((foot.y+float(cfg.roll_m)-p.pos.y)*7.0,-1.2,1.2)
	p.vel = line.dir*speed+UP*y


func scatter(_cone: bool) -> void:
	_drop(feet_point())


func on_arrival(_f: Fighter,_p: VoxelPart,at: Vector3,_d: Vector3,_k: float) -> void:
	_drop(_floor(at))


func cold(at: Vector3,r: float) -> void:
	if not bent and not wake.is_empty() and Geometry3D.get_closest_point_to_segment(at,ev.tip,wake.from).distance_to(at)<=r+0.21:
		wake.dir = wake.dir.rotated(UP,float(cfg.bend_rad))
		bent = true
		note("bent",wake.dir)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and charges.has(p.id) and p.pos.distance_to(at)<=r+0.31:
			charges[p.id].boosted = true
			frozen_track = true
			note("fast",p.id)


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	if not p.ward_hit and not hit.get("ward",false) and not is_instance_valid(hit.get("fighter")) and p.caster==source:
		var b := SolidPieces.breakable_of(hit.get("collider"))
		if is_instance_valid(b) and not b.broken and b.family!="tile":
			b.burst_now(hit.at,hit.dir,minf(budget,native*Tuning.f("combo.water_animation.mass_mult")))
			note("overshot",hit.at)
	super(p,hit,k,native)


func _points() -> Array:
	var pts := super()
	# During the wetting interval the barrel is still connected to
	# the visible jet. A seizure at either end must cancel the charge.
	if not wake.is_empty() and spec.form in ["bolt","beam"]:
		pts.append(ev.tip)
		pts.append(ev.tip.lerp(wake.from,0.5))
	return pts


func _wall_contacts() -> void:
	if age<float(cfg.arm_s) or not is_instance_valid(gate) or gate.broken:
		return
	var a := gate.global_position
	_remove_wall()
	_charge(a+UP*float(cfg.roll_m),flat_aim(),1.0)
	note("sliding_wall",a)


func work(dt: float) -> void:
	if not retired and not trap.is_empty() and age>=float(trap.arm):
		var stepper := sprung()
		if is_instance_valid(stepper):
			var a: Vector3 = trap.at
			var d := (stepper.torso.global_position-a).slide(UP).normalized()
			if d.is_zero_approx():
				d = flat_aim()
			trap.clear()
			var start_ := a-d*0.66+UP*float(cfg.roll_m)
			if sees(a+UP*0.21,start_):
				_charge(start_,d,1.0)
	super(dt)

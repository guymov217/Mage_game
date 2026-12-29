extends "res://scripts/duel/pairs/living_scale.gd"
## Illusion first. Three apparent velocities are pure projections.
## Only the actual carrier has a swept shape, a shadow and a price.
const Image_ := preload("res://scripts/duel/pairs/parade_image.gd")
const Art := preload("res://scripts/duel/pairs/parade_glass.gd")
var scales := []
var masks := []
var projections := []
var drift := {}
var exposed := false
var real_index := 0
var burst_origin := Vector3.ZERO


func start() -> void:
	scales = Tuning.arr("combo.illusion_size.scales")
	real_index = posmod(cast_id,4)
	for i in 4:
		if i!=real_index:
			masks.append(i)
	super()


func palette() -> Array:
	return Art.LILAC


func _picture(t: float,_v: float,lens: Dictionary) -> Array:
	var out := []
	Art.lens(out,Vector3.ZERO,Vector3.RIGHT,UP,float(lens.k),0.0 if quiet else t)
	return out


func bolt() -> void:
	var p := throw_body("illusion",budget,_arrive,_picture.bind({"k":scales[real_index]}),ev.tip,ev.aim_dir,float(cfg.speed_mps))
	if p!=null:
		p.g = 0.0
		p.g_after = 0.0
		p.hits = p.bounces+1
		p.can_sever = false
		note("lenses",4)


func burst() -> void:
	# Only one of four apparent launches carries the real cone.
	burst_origin = feet_point()
	_point(burst_origin,float(cfg.burst_m),0.86,0.09)
	note("lenses",4)


func setup_site(q: Dictionary) -> void:
	if spec.form=="burst":
		q.end = age+0.18


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if (p.ward_hit or hit.get("ward",false)) and not exposed:
		drift = {"at":p.pos,"born":age}
	super(p,hit)


# The marker and the fan share one origin. A close creature's nearest
# skin can already be behind the wand tip or outside the cone.
func _in_fan(offset: Vector3) -> bool:
	var flat := offset.slide(UP)
	return flat.is_zero_approx() or flat.angle_to(flat_aim()) <= 1.07


func _sweep(q: Dictionary) -> void:
	if spec.form != "burst":
		super(q)
		return
	var eye := burst_origin + UP * 0.58
	for f: Fighter in others():
		if not eligible(f, q.single) or struck.has(f.get_instance_id()) or flat_gap(f, burst_origin) > float(q.r):
			continue
		var best: VoxelPart = null
		var nearest := INF
		var point := Vector3.ZERO
		for part: VoxelPart in f.parts:
			if not is_instance_valid(part) or part.missing or part.severed:
				continue
			var at := part.to_global(part.to_local(eye).clamp(-part.half_ext, part.half_ext))
			var delta := at - eye
			if not _in_fan(delta) or delta.slide(UP).length() > float(q.r) or absf(at.y - burst_origin.y) > 2.28:
				continue
			if delta.length_squared() < nearest and sees(eye, at):
				best = part
				nearest = delta.length_squared()
				point = at
		if best != null:
			_impact(f, best, point, point - source.torso.global_position, q.k, false)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,frac: float,_frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if spec.form=="burst" and not _in_fan(at - burst_origin):
		return false
	if warded(f,d,at,"illusion"):
		return false
	var j := maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.impact)*frac)
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
	var h := blow(f,p,at,d,j,"illusion")
	if h==null:
		return false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*sqrt(frac))
	_watch_section(h, f, p, cells, {"at":h.point, "axis":d.slide(UP).normalized(), "frac":frac})
	return true


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var part := _accepted_section(q)
		var f: Fighter = q.f
		if part == null or f.untouchable or not BodyStep.hostile(self, f):
			continue
		var k := measure(f,part)
		var axis: Vector3 = q.axis
		var push := float(cfg.push_mps)*sqrt(float(q.frac))/maxf(0.1,Tuning.f("knockback.gain_hit"))
		pay_off_at(f,flat_aim() if axis.is_zero_approx() else axis,push,Art.touch(),"illusion",part,q.at)
		note("pressure",f.get_instance_id())
		note("scale_hit",k)
		if spec.form=="imbue":
			note("returned",f.get_instance_id())


# Try nearby visible ground before giving up a blocked projection.
# Preserve the original three slots when available, never stack copies.
func _copy_foot(base: Vector3, axis: Vector3, reach: float) -> Vector3:
	for turn: float in [0.0, 0.46, -0.46, 0.91, -0.91, 1.37, -1.37]:
		var foot := ground(base + axis.rotated(UP, turn) * reach)
		if not foot.is_finite() or not sees(base + UP * 0.72, foot + UP * 0.72):
			continue
		var clear := true
		for image: Node3D in projections:
			if (image.global_position - foot).slide(UP).length() < 0.92:
				clear = false
				break
		if clear:
			return foot
	return Vector3.INF


func imbue() -> void:
	super()
	var base := feet_point()
	for j in masks.size():
		var i: int = masks[j]
		var axis := flat_aim().rotated(UP,(j+1)*TAU/4.0)
		var foot := _copy_foot(base,axis,0.91+float(scales[i])*0.53)
		if not foot.is_finite():
			continue
		var image := Image_.new()
		add_child(image)
		var k := lerpf(1.0,float(scales[i]),0.71)
		var pivot := foot+UP*maxf(0.48,source.torso.global_position.y-base.y)*k
		image.place(source,pivot,coat)
		image.scale = Vector3.ONE*k
		projections.append(image)
	note("copies",projections.size())


func _lift() -> void:
	for image: Node3D in projections:
		if is_instance_valid(image):
			image.hide()
			image.queue_free()
	projections.clear()


func _expose() -> void:
	exposed = true
	_lift()
	drift.clear()
	note("revealed")


func _lights(at: Vector3,r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos)<=r+float(cfg.mask_m) and sees(at,p.pos):
			_expose()
			return
	for q: Dictionary in fields+marks+([] if trap.is_empty() else [trap]):
		if q.at.distance_to(at)<=r+float(q.r):
			_expose()
			return
	for image: Node3D in projections:
		if is_instance_valid(image) and image.global_position.distance_to(at)<=r+0.67 and sees(at,image.global_position):
			_expose()
			return
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso) and source.torso.global_position.distance_to(at)<=r+0.79 and sees(at,source.torso.global_position):
		_expose()
	if not jet.is_empty() and Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to).distance_to(at)<=r+0.71:
		_expose()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if not retired and school=="light":
		_lights(at,r)


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	if retired or exposed:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			_lights(Geometry3D.get_closest_point_to_segment(p.pos,a,b),width)
	for q: Dictionary in fields+marks+([] if trap.is_empty() else [trap]):
		_lights(Geometry3D.get_closest_point_to_segment(q.at,a,b),width)
	# Images have no body to halt a ray. A clipped beam can cross
	# a copy without ending anywhere near the apparent caster.
	if coat>0.0:
		for image: Node3D in projections:
			if is_instance_valid(image):
				var centre := image.global_position
				var nearest := Geometry3D.get_closest_point_to_segment(centre,a,b)
				if nearest.distance_to(centre)<=width+0.67 and sees(nearest,centre):
					_expose()
					return
		if is_instance_valid(source) and is_instance_valid(source.torso):
			var mid := source.torso.global_position
			var closest := Geometry3D.get_closest_point_to_segment(mid,a,b)
			if closest.distance_to(mid)<=width+0.79 and sees(closest,mid):
				_expose()
				return
	_lights(b,width)


func upkeep(_dt: float) -> void:
	if coat<=0.0:
		_lift()
	for image in projections:
		if is_instance_valid(image):
			image.track(coat)
	if not drift.is_empty() and age-float(drift.born)>float(cfg.tail_s):
		drift.clear()


func extra() -> bool:
	return not drift.is_empty()


func stop_all() -> void:
	_lift()
	drift.clear()


func paint(out: Array) -> void:
	Art.show(self,out)

extends "res://scripts/duel/pairs/psychic_gaze.gd"
## The only public event is the existing lens hit. The victim owns a
## private view of this caster. A third mage gets no model or aim shift.
const Marker := &"ord_delusion"
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const View := preload("res://scripts/duel/pairs/private_apparition.gd")
var viewers := {}


func core() -> Color:
	return Color("dda7ff")


func _offer(f: Fighter) -> void:
	if f.has_meta(Marker) and is_instance_valid(f.get_meta(Marker)) or Reveal.marked(f):
		return
	var a := source.torso.global_position
	var b := f.torso.global_position
	var side := a.direction_to(b).slide(UP).normalized().cross(UP)
	var offset := Vector3.ZERO
	for turn: float in [0.0,PI,0.52,-0.52,PI+0.52,PI-0.52]:
		var d := side.rotated(UP,turn)*float(cfg.step_m)
		if sees(a,a+d) and sees(b,a+d) and ground(a+d).is_finite():
			offset = d
			break
	if offset.is_zero_approx():
		return
	var id := f.get_instance_id()
	var span := Tuning.f("combo.delusion.s")*Tuning.f("combo.payload_share")*clampf(spec.power,0.78,1.15)
	var q := {"f":f,"id":id,"end":age+span,"at":a+offset,"offset":offset,"layer":0,"image":null}
	if not f is Creature:
		var image := View.new()
		q.layer = MagisterCam.caster_layer(f.slot)
		q.image = image
		image.mask = q.layer
		add_child(image)
		image.place(source,q.at,span)
	viewers[id] = q
	f.set_meta(Marker,self)
	note("private_view",id)


func gazed(f: Fighter,_brow: VoxelPart,_at: Vector3,first: bool) -> void:
	var id := f.get_instance_id()
	if first:
		note("pressure",id)
		if spec.form=="imbue":
			note("returned",id)
		_offer(f)
	elif viewers.has(id):
		viewers[id].end = maxf(viewers[id].end,age+0.16)


func private_target(f: Fighter,target: Fighter,eye: Vector3) -> Vector3:
	if retired or target!=source or not is_instance_valid(f) or not f.alive or not is_instance_valid(source) or not source.alive:
		return Vector3.INF
	var q: Dictionary = viewers.get(f.get_instance_id(),{})
	if q.is_empty() or age>=float(q.end) or Reveal.marked(f) or not sees(eye,q.at):
		return Vector3.INF
	return q.at


func _lose(q: Dictionary) -> void:
	viewers.erase(q.id)
	if is_instance_valid(q.f) and q.f.has_meta(Marker) and q.f.get_meta(Marker)==self:
		q.f.remove_meta(Marker)
	if is_instance_valid(q.image):
		q.image.hide()
		q.image.queue_free()


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	for q: Dictionary in viewers.values():
		if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.f.torso) or age>=float(q.end) or Reveal.marked(q.f):
			_lose(q)
			continue
		var a := source.torso.global_position
		var at: Vector3 = a+q.offset
		if not sees(q.at,at) or not sees(a,at) or not ground(at).is_finite():
			_lose(q)
			continue
		q.at = at
		if is_instance_valid(q.image):
			q.image.global_position = at
			q.image.track(float(q.end)-age)
			q.image.draw_sign(source,ev.caster,age,is_instance_valid(court.hud) and court.hud.reduce_motion)


func _reveal(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	for q: Dictionary in viewers.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			_lose(q)
			continue
		for pt: Vector3 in [q.at,q.f.torso.global_position,Sight.point(q.f)]:
			if not pt.is_finite():
				continue
			var close := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(pt,a,b)
			if skin==q.f or close.distance_to(pt)<r+0.49 and sees(close,pt):
				_lose(q)
				note("dispelled",q.id)
				break


func lit_segment(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	super(a,b,r,skin)
	_reveal(a,b,r,skin)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if school=="light":
		_reveal(at,at,r,null)


func busy() -> bool:
	return super() or not viewers.is_empty()


func retire() -> void:
	for q: Dictionary in viewers.values():
		_lose(q)
	super()


func _exit_tree() -> void:
	for q: Dictionary in viewers.values():
		_lose(q)
	super()

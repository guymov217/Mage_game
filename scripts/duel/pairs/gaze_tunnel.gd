extends "res://scripts/duel/pairs/door_cast.gd"
## Symmetric private visibility. Only paid Psychic contacts sent by
## the opener get the optical passage. No input, view or damage replay.
const Lane := preload("res://scripts/duel/pairs/gaze_lane.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Face := preload("res://scripts/duel/pairs/tunnel_face.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const PINK := Color("ff83c1")
var links := {}


func exit_vector(at: Vector3) -> Vector3:
	var axis := (source.torso.global_position-at).slide(UP).normalized()
	if axis.is_zero_approx():
		axis = -flat_aim()
	return axis*float(cfg.approach_m)+UP*float(cfg.face_h)


func _watcher(f: Fighter,other: Fighter) -> Face:
	if f is Creature or DisplayServer.get_name()=="headless" or not home.room.mine(f):
		return null
	var view := Face.new()
	view.place(self,f,other)
	return view


func _offer(f: Fighter,a: Vector3,b: Vector3) -> void:
	if not a.is_finite() or not b.is_finite() or f is Creature and f.boss or Knockback.guarded(f):
		return
	var id := f.get_instance_id()
	var owner_id := source.get_instance_id()
	var mine := Lane._links(source)
	var other := Lane._links(f)
	if mine.has(id) or other.has(owner_id):
		return
	var d := (b-a).slide(UP).normalized()
	if d.is_zero_approx():
		return
	var end_eye := b-d*float(cfg.ring_mouth)
	var start_eye := a+d*float(cfg.ring_mouth)
	if not Sight.sees(self,f,end_eye) or not sees(a,start_eye):
		return
	var span := Tuning.f("combo.gaze_tunnel.s")*clampf(home.room.dazes(f),0.0,1.0)
	if span<=0.04 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
		return
	var q := {"f":f,"id":id,"source_id":owner_id,"a":a,"b":b,"axis":d,"end":age+span,"portraits":[]}
	links[id] = q
	mine[id] = self
	other[owner_id] = self
	source.set_meta(Lane.TAG,mine)
	f.set_meta(Lane.TAG,other)
	for window: Variant in [_watcher(source,f),_watcher(f,source)]:
		if is_instance_valid(window):
			q.portraits.append(window)
	note("connected",id)


func _holding(q: Dictionary) -> bool:
	if retired or age>=float(q.end) or not is_instance_valid(q.f) or not is_instance_valid(source) or not source.alive or not eligible(q.f):
		return false
	var a := Sight.point(source)
	var b := Sight.point(q.f)
	if not a.is_finite() or not b.is_finite() or a.distance_to(q.a)>float(cfg.escape_m) or b.distance_to(q.b)>float(cfg.escape_m):
		return false
	var reach := float(cfg.ring_mouth)
	return Sight.sees(self,q.f,b-q.axis*reach) and sees(a,a+q.axis*reach)


func joins(f: Fighter,other: Fighter) -> bool:
	if not is_instance_valid(source) or not is_instance_valid(f) or not is_instance_valid(other) or (f!=source and other!=source):
		return false
	var target := f if other==source else other
	var id := target.get_instance_id()
	return links.has(id) and Lane._links(source).get(id)==self and Lane._links(target).get(source.get_instance_id())==self and _holding(links[id])


func _clear_link(f: Fighter,id: int) -> void:
	var active_ := Lane._links(f)
	if active_.get(id)==self:
		active_.erase(id)
		if active_.is_empty():
			f.remove_meta(Lane.TAG)


func _close(q: Dictionary) -> void:
	links.erase(q.id)
	if is_instance_valid(source):
		_clear_link(source,q.id)
	if is_instance_valid(q.f):
		_clear_link(q.f,q.source_id)
	for window: Variant in q.portraits:
		if is_instance_valid(window):
			window.hide()
			window.queue_free()
	note("disconnected",q.id)


func _open_eyes(q: Dictionary) -> void:
	var from := Sight.point(source)
	if not from.is_finite():
		return
	for f: Fighter in others():
		if not eligible(f,q.single) or struck.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
			continue
		var p := Sight.brow(f)
		var at := Sight.point(f)
		if not is_instance_valid(p) or not at.is_finite() or not Sight.sees(self,f,q.exit):
			continue
		var d: Vector3 = q.exit.direction_to(at)
		if d.is_zero_approx() or warded(f,d,at,"space"):
			continue
		var h := blow(f,p,at,d,maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.hit_k)*float(q.k)),"space")
		if h==null:
			continue
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*sqrt(float(q.k)))
		var flat := d.slide(UP).normalized()
		pay_off(f,flat if not flat.is_zero_approx() else flat_aim(),float(cfg.push_mps)*sqrt(float(q.k)),Lip.mark(false),"space")
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
		_offer(f,from,at)
		cue("snow_glint",at)


func unfold(q: Dictionary) -> void:
	if spec.form in ["wall","raise"]:
		q.end = age+minf(1.67,spec.duration_s)
	_open_eyes(q)


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if read and spec.form in ["wall","raise"]:
		_open_eyes(q)


func after(_dt: float) -> void:
	for q: Dictionary in links.values():
		if not _holding(q):
			_close(q)


func _dispel(at: Vector3,r: float) -> void:
	for q: Dictionary in links.values():
		if not is_instance_valid(source) or not is_instance_valid(q.f):
			_close(q)
			continue
		for f: Fighter in [source,q.f]:
			var eye := Sight.point(f)
			if eye.is_finite() and at.distance_to(eye)<=r+0.53 and sees(eye,at):
				_close(q)
				break


func arcane(at: Vector3,r: float) -> void:
	super(at,r)
	_dispel(at,r)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		_dispel(at,r)


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	for q: Dictionary in links.values():
		if not is_instance_valid(source) or not is_instance_valid(q.f):
			_close(q)
			continue
		for f: Fighter in [source,q.f]:
			var eye := Sight.point(f)
			if eye.is_finite() and Geometry3D.get_closest_point_to_segment(eye,a,b).distance_to(eye)<width+0.38:
				_close(q)
				break


func fold_mouths() -> Array:
	var out := []
	for q: Dictionary in links.values():
		if is_instance_valid(source) and is_instance_valid(q.f):
			out.append(Sight.point(source))
			out.append(Sight.point(q.f))
	return out


func busy() -> bool:
	return super() or not links.is_empty()


func retire() -> void:
	for q: Dictionary in links.values():
		_close(q)
	super()


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("d9acff"),1.02)
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
	for q: Dictionary in links.values():
		if not is_instance_valid(source) or not is_instance_valid(q.f):
			continue
		var a := Sight.point(source)
		var b := Sight.point(q.f)
		if not a.is_finite() or not b.is_finite():
			continue
		a += q.axis*float(cfg.ring_mouth)
		b -= q.axis*float(cfg.ring_mouth)
		Lip.lip(out,a,q.axis,0.31,t,0.87)
		Lip.lip(out,b,-q.axis,0.31,t,0.91)
		for i in 11:
			var u := fposmod(i/11.0+t*0.29,1.0)
			Ink.line(out,a.lerp(b,u),a.lerp(b,minf(1.0,u+0.046)),0.032,PINK,0.81)

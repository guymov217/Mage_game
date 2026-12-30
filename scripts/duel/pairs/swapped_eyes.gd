extends "res://scripts/duel/pairs/psychic_gaze.gd"
## A borrowed render pose only. Neither the gameplay camera nor its
## cursor, orientation, private render mask or control owner ever move.
const Tag := &"ord_swapped_eyes"
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
const SEA := Color("52ebd5")
var viewers := {}
var drawn: Camera3D
var borrowed := Transform3D.IDENTITY
var ready_eye := false


func core() -> Color:
	return SEA


func _can(f: Fighter) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not home.can_hit(f) or f==source:
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _strike_eye(f: Fighter) -> bool:
	return _can(f) and super(f)


func gazed(f: Fighter,_brow: VoxelPart,_at: Vector3,first: bool) -> void:
	if not first:
		return
	var id := f.get_instance_id()
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	if f.has_meta(Tag) or f.has_meta(&"stale_viewer") or not _can(f) or f is Creature and f.boss:
		return
	var span := Tuning.f("combo.swap_eyes.s")*clampf(home.room.dazes(f),0.0,1.0)
	if span<=0.05 or Knockback.guarded(f) or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
		return
	viewers[id] = {"f":f,"id":id,"end":age+span}
	f.set_meta(Tag,self)
	note("swapped",id)
	if DisplayServer.get_name()!="headless" and not RenderingServer.frame_pre_draw.is_connected(_lend):
		RenderingServer.frame_pre_draw.connect(_lend)
		RenderingServer.frame_post_draw.connect(_restore)


func behind_view(f: Fighter,target: Fighter) -> bool:
	return _can(f) and target==source and viewers.has(f.get_instance_id()) and f.has_meta(Tag) and f.get_meta(Tag)==self


func _eye() -> void:
	ready_eye = false
	var centre := Sight.point(source)
	if not centre.is_finite():
		return
	var d := flat_aim()
	if is_instance_valid(duel) and source.slot>=0 and source.slot<duel.inputs.size():
		var input: CasterInput = duel.inputs[source.slot]
		if is_instance_valid(input) and is_instance_valid(input.cam) and is_instance_valid(input.wizard) and input.wizard.f==source:
			d = input.cam.look_dir().normalized()
	var at := centre+d*float(cfg.clear_m)
	if d.cross(UP).length_squared()<0.001 or not sees(centre,at+d*0.09):
		return
	borrowed = Transform3D(Basis.looking_at(d,UP),at)
	ready_eye = true


func _screen() -> Camera3D:
	if retired or not ready_eye or not is_instance_valid(court) or not is_instance_valid(court.caster):
		return null
	if is_instance_valid(court.hud) and court.hud.reduce_motion:
		return null
	var seat: CasterInput = court.caster
	var cam := seat.cam
	if not is_instance_valid(cam) or not cam.current or not is_instance_valid(seat.wizard) or cam.wizard!=seat.wizard:
		return null
	if cam.get_viewport().get_camera_3d()!=cam or not behind_view(seat.wizard.f,source):
		return null
	return cam


func _lend() -> void:
	_restore()
	var cam := _screen()
	if cam==null:
		return
	drawn = cam
	RenderingServer.camera_set_transform(cam.get_camera_rid(),borrowed)


func _restore() -> void:
	if is_instance_valid(drawn) and drawn.is_inside_tree():
		RenderingServer.camera_set_transform(drawn.get_camera_rid(),drawn.get_camera_transform())
	drawn = null


func _close(q: Dictionary) -> void:
	_restore()
	viewers.erase(q.id)
	if is_instance_valid(q.f) and q.f.has_meta(Tag) and q.f.get_meta(Tag)==self:
		q.f.remove_meta(Tag)
	if viewers.is_empty() and RenderingServer.frame_pre_draw.is_connected(_lend):
		RenderingServer.frame_pre_draw.disconnect(_lend)
		RenderingServer.frame_post_draw.disconnect(_restore)


func work(dt: float) -> void:
	super(dt)
	if viewers.is_empty():
		return
	for q: Dictionary in viewers.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not _can(q.f) or not q.f.has_meta(Tag) or q.f.get_meta(Tag)!=self or not is_instance_valid(Sight.brow(q.f)):
			_close(q)
	if not viewers.is_empty():
		_eye()


func arcane(at: Vector3,r: float) -> void:
	for q: Dictionary in viewers.values():
		if not is_instance_valid(q.f):
			_close(q)
			continue
		for f: Fighter in [source,q.f]:
			var eye := Sight.point(f)
			if eye.is_finite() and eye.distance_to(at)<=r+0.41 and sees(eye,at):
				_close(q)
				note("sealed",q.id)
				break


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	super(school,at,r,power,from)
	if school=="light":
		arcane(at,r)


func busy() -> bool:
	return super() or not viewers.is_empty()


func retire() -> void:
	for q: Dictionary in viewers.values():
		_close(q)
	_restore()
	super()


func _exit_tree() -> void:
	if not retired:
		retire()
	super()


func paint(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("f4a6ff"),1.02)
	super(out)
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
	for q: Dictionary in viewers.values():
		if not is_instance_valid(q.f):
			continue
		var eye := Sight.point(q.f)
		var origin := Sight.point(source)
		if eye.is_finite() and origin.is_finite():
			var d := eye.direction_to(origin)
			if d.is_zero_approx():
				continue
			Lip.lip(out,eye+d*0.23,d,0.24,t,0.89)
			Lip.lip(out,origin-d*0.18,-d,0.21,t,0.91)

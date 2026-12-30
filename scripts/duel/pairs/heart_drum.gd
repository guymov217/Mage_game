extends "res://scripts/duel/pairs/scar_dart.gd"
## Tracking is a series of short, shared tells. The real chest, not
## an apparition or the first impact point, emits each subsequent beat.
const Ear := preload("res://scripts/duel/pairs/acoustic_lens.gd")
const PING := Color("91ffeb")
const LUB := &"ord_heart_drum"
var drums := {}
var shattered := {}


func release_look() -> Dictionary:
	return {"chunks":[INK[1],INK[2],PING],"sparks":[INK[3],PING],"light":PING,"n":12}


func _arrow(t: float,speed: float) -> Array:
	var out := super(t,speed)
	for j in 3:
		var a := Vector3.BACK*(0.074*j-0.04)
		var radius := 0.097+j*0.034
		for i in 6:
			var d := UP.rotated(Vector3.BACK,i*PI/3.0+(0.0 if calm else t*3.0))
			Ink.line(out,a+d*radius,a+d.rotated(Vector3.BACK,0.72)*radius,0.027,PING,1.07)
	return out


func _quiet_at(a: Vector3) -> bool:
	for lens: Node in get_tree().get_nodes_in_group(Ear.GROUP):
		if lens.court!=court or lens.retired:
			continue
		for zone: Dictionary in lens.clouds:
			if zone.hush and not zone.has("host") and Ear.live(lens,zone) and Ear.closest(zone,a).distance_to(a)<=float(zone.r):
				return true
	return false


func _split_glass(a: Vector3) -> void:
	var r := float(cfg.split_m)
	for b: Breakable in Breakable.all.duplicate():
		if shattered.size()>=int(cfg.split_n):
			return
		if not is_instance_valid(b) or not b.is_inside_tree() or b.is_queued_for_deletion() or b.broken or b.kind not in ["glass","ice"] or b.get_world_3d()!=get_world_3d() or shattered.has(b.get_instance_id()):
			continue
		var box := Growth.box_of(b)
		var pt := a.clamp(box.position,box.end)
		if box.size[box.size.min_axis_index()]>0.35 or a.distance_to(pt)>r:
			continue
		var query := PhysicsRayQueryParameters3D.create(a,box.get_center(),MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and SolidPieces.breakable_of(hit.collider)!=b:
			continue
		shattered[b.get_instance_id()] = true
		var d := a.direction_to(box.get_center())
		b.burst_now(pt,flat_aim() if d.is_zero_approx() else d,budget*0.08)
		note("broke",pt)
	for other: Node in home._alive():
		if other==self or other.retired:
			continue
		for pt: Vector3 in other.ice_points():
			if shattered.size()>=int(cfg.split_n):
				return
			if not shattered.has(pt) and a.distance_to(pt)<=r and sees(a,pt.move_toward(a,0.17)):
				shattered[pt] = true
				other.shatter(pt,0.47)
				note("broke",pt)


func _shut(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if not eligible(f) or not is_instance_valid(f.torso) or not is_instance_valid(p) or p.fighter!=f or p.stone or p.severed or p.missing:
		return
	var id := f.get_instance_id()
	if checked.has(id):
		return
	checked[id] = true
	if f.has_meta(LUB) and is_instance_valid(f.get_meta(LUB)):
		return
	f.set_meta(LUB,self)
	var q := {"id":id,"f":f,"next":age,"flash":-1.0,"end":age+Tuning.f("combo.blood_sound.pulse_s"),"count":0}
	drums[id] = q
	note("drum",id)
	_strike_note(q)
	if _quiet_at(f.torso.global_position):
		return
	_split_glass(at)
	if Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by) or Tuning.i("combo.zone_control_hits")<1:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var span := float(cfg.falter_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span>0.045 and RuneTrap.claim_control(f,span):
		f.stagger = maxf(f.stagger,span)
		note("stumble",span)


func _strike_note(q: Dictionary) -> void:
	var f: Fighter = q.f
	var loss := 0.0
	for p: VoxelPart in Suture.wounds(f):
		if not p.stone and not p.freeze and not p.has_meta(&"cocoon_dry") and not p.has_meta(&"rime_stump"):
			loss += p.bleed+p.artery
	var gain := clampf(loss/float(cfg.race_at),0.0,1.0)
	q["gap"] = lerpf(float(cfg.slow_s),float(cfg.fast_s),gain)
	q["db"] = lerpf(-11.0,-0.75,gain)
	q.next = age+float(q.gap)
	var a := f.torso.global_position
	if _quiet_at(a):
		_dim(q)
		note("swallowed",a)
		return
	q.count += 1
	q.flash = age+float(cfg.show_s)
	q["beat_at"] = a
	Reveal.mark(self,f)
	note("heard",a)
	if is_instance_valid(court.sound):
		var voice := court.sound.play("body.flesh_hit",a,"drum%d" % q.id,float(q.db)) as AudioStreamPlayer3D
		if is_instance_valid(voice):
			voice.pitch_scale = lerpf(0.58,0.72,gain)


func _dim(q: Dictionary) -> void:
	Reveal.clear(self,q.f)
	q.flash = -1.0


func _unhook(q: Dictionary) -> void:
	_dim(q)
	if is_instance_valid(q.f) and q.f.has_meta(LUB) and q.f.get_meta(LUB)==self:
		q.f.remove_meta(LUB)
	drums.erase(q.id)


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in drums.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not eligible(q.f) or not is_instance_valid(q.f.torso) or not q.f.has_meta(LUB) or q.f.get_meta(LUB)!=self:
			_unhook(q)
			continue
		if float(q.flash)>=0.0 and (age>=float(q.flash) or _quiet_at(q.f.torso.global_position)):
			_dim(q)
		if age>=float(q.next):
			_strike_note(q)


func busy() -> bool:
	return super() or not drums.is_empty()


func retire() -> void:
	for q: Dictionary in drums.values():
		_unhook(q)
	super()


func paint(out: Array) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		for filament: int in 8:
			var thread_a: Vector3 = jet.from.lerp(jet.to,filament/8.0)
			var thread_b: Vector3 = jet.from.lerp(jet.to,(filament+1)/8.0)
			Ink.line(out,thread_a,thread_b,0.092,Color("ffccbe") if filament%3==1 else PING,1.09)
		_paint_heart_drum_contacts(out)
		return
	if spec.form=="wall" and not retired and not line.is_empty():
		var gate_axis := flat_aim().cross(UP)
		var elevation := clampf(age/maxf(0.01,float(cfg.arm_s)),0.13,1.0)
		for site: Dictionary in line:
			var root_point: Vector3 = site.at+UP*0.07
			var wing := gate_axis*clampf(float(site.r),0.69,1.0)
			var sway := 0.0 if calm else sin(age*8.3+root_point.dot(gate_axis)*2.0)
			var pulse_point := root_point+UP*elevation*0.63
			var beat_point := pulse_point-wing*0.48
			for notch: Vector2 in [Vector2(-0.21,0.0),Vector2(-0.13,-0.22),Vector2(0.0,0.65),Vector2(0.11,-0.32),Vector2(0.21,0.0),Vector2(0.48,0.0)]:
				var next_point := pulse_point+wing*notch.x+UP*elevation*notch.y*(1.0+0.21*sway)
				Ink.line(out,beat_point,next_point,0.089,PING,1.07)
				beat_point = next_point
			for sign_i: int in [-1,1]:
				var drum := root_point+wing*sign_i*0.24+UP*elevation*0.16
				Ink.line(out,drum,drum+UP*elevation*(0.12+0.09*sway),0.18,INK[2],0.68)
		_paint_heart_drum_contacts(out)
		return
	super(out)
	_paint_heart_drum_contacts(out)


func _paint_heart_drum_contacts(out: Array) -> void:
	for q: Dictionary in drums.values():
		if age>=float(q.flash) or not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var a: Vector3 = q.f.torso.global_position+UP*0.18
		var u := 0.4 if calm else 1.0-(float(q.flash)-age)/float(cfg.show_s)
		var side := flat_aim().cross(UP)
		var x := 0.8+0.42*u
		for sign_: int in [-1,1]:
			var prev := a
			for step: Vector2 in [Vector2(0.12,0.06),Vector2(0.21,-0.08),Vector2(0.29,0.26),Vector2(0.4,0.0),Vector2(0.65,0.02)]:
				var pt := a+(side*sign_*step.x+UP*step.y)*x
				Ink.line(out,prev,pt,0.062,INK[2],1.04)
				Ink.line(out,prev+UP*0.037,pt+UP*0.037,0.032,PING,1.3)
				prev = pt

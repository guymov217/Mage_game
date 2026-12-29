extends RefCounted
## Every field uses the same footprint for inclusion, drawing and removal.
## Receipt time guards protect a later cast, including from a different ally.
const Lens := preload("res://scripts/duel/pairs/acoustic_lens.gd")
const VeilMask := preload("res://scripts/duel/pairs/veil.gd")
const DEEP := Color("211629")
const INK := Color("382442")
const PEARL := Color("f9efff")
const CYAN := Color("6ffced")
const GOLD := Color("ffc785")
const UP := Vector3.UP


static func near(c: Node, q: Dictionary, at: Vector3, radius := 0.0) -> bool:
	return Lens.live(c,q) and at.distance_to(Lens.closest(q,at)) <= float(q.r)+radius


static func contains(c: Node, at: Vector3) -> bool:
	for q: Dictionary in c.clouds:
		if not q.has("host") and near(c,q,at):
			return true
	return false


static func hides(c: Node, viewer: Wizard, author: Wizard) -> bool:
	if c.retired:
		return false
	for w: Wizard in [viewer,author]:
		if is_instance_valid(w) and is_instance_valid(w.f) and is_instance_valid(w.f.torso) and contains(c,w.f.torso.global_position):
			return true
	return false


static func blocks(c: Node, a: Vector3, b: Vector3, width := 0.0, clear := false) -> bool:
	var hit := false
	for q: Dictionary in c.clouds.duplicate():
		if not Lens.live(c,q):
			continue
		var at: Vector3 = q.at
		var p := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(at,a,b)
		if q.has("b") and not a.is_equal_approx(b) and not at.is_equal_approx(q.b):
			p = Geometry3D.get_closest_points_between_segments(a,b,at,q.b)[0]
		if not near(c,q,p,width):
			continue
		if clear:
			c.clouds.erase(q)
			hit = true
		elif not q.has("host"):
			return true
	if clear and hit:
		release(c)
		c.note("dispersed",a)
	return hit


static func release(c: Node, all := false) -> void:
	for id: int in c.veils.keys():
		var q: Dictionary = c.veils[id]
		if not all and c.age<float(q.end) and is_instance_valid(q.f) and q.f.alive and is_instance_valid(q.f.torso) and contains(c,q.f.torso.global_position):
			continue
		if is_instance_valid(q.f) and q.f.get_meta(&"mist_owner",0)==c.get_instance_id():
			q.f.remove_meta(&"mist_owner")
			if q.f.get_meta(&"pair_blind",-1.0)==q.stamp:
				q.f.remove_meta(&"pair_blind")
		if is_instance_valid(q.veil):
			q.veil.hide()
			q.veil.queue_free()
		c.veils.erase(id)


static func tick(c: Node) -> void:
	for q: Dictionary in c.clouds.duplicate():
		if c.age>=float(q.end) or (q.has("host") and not Lens.live(c,q)):
			c.clouds.erase(q)
	release(c)
	if c.clouds.is_empty() or c.age<c.next_read:
		return
	c.next_read = float(c.age)+0.059
	for f: Fighter in c.others():
		if not c.home.can_hit(f) or not f.alive or f==c.source or DuelDodge.passing(f) or Knockback.guarded(f) or not is_instance_valid(f.torso):
			continue
		if f is Creature:
			if f.boss or int(f.memory.get("summoner",-1))==c.source.slot:
				continue
		elif c.friend(f):
			continue
		var id := f.get_instance_id()
		if c.spec.form=="imbue" and not c.struck.has(id):
			continue
		if c.blocked.has(id) or c.veiled.has(id) or c.home.blinded(f) or not contains(c,f.torso.global_position):
			continue
		var span := float(c.cfg.blind_s)*Tuning.f("combo.payload_share")*clampf(c.spec.power,0.3,1.0)*clampf(c.home.room.dazes(f),0.0,1.0)
		if span < 0.06 or not RuneTrap.claim_control(f,span):
			continue
		c.home.blind(f,span)
		f.set_meta(&"mist_owner",c.get_instance_id())
		c.veiled[id]=true
		var q := {"f":f,"end":float(c.age)+span,"veil":null,"stamp":f.get_meta(&"pair_blind")}
		if not f is Creature and c.home.room.mine(f) and DisplayServer.get_name()!="headless":
			var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
			var v := VeilMask.over(c.home,c.home.room,f,Tuning.value("light.glare"),span,calm)
			v.layers = MagisterCam.caster_layer(f.slot)
			(v.material_override as ShaderMaterial).set_shader_parameter("rime",DEEP)
			q.veil = v
		c.veils[id] = q
		c.note("dim",id)


static func draw(out: Array, c: Node, t: float, mode: int) -> void:
	var tint := CYAN if mode==1 else (GOLD if mode==2 else PEARL)
	var d: Vector3=c.flat_aim()
	var x := d.cross(UP).normalized()
	for q: Dictionary in c.clouds:
		if not Lens.live(c,q):
			continue
		var r := float(q.r)*clampf(minf(c.age-float(q.armed),float(q.end)-c.age)*6.0,0.15,1.0)
		var axis: Vector3=q.get("b",q.at)-q.at
		var n := clampi(24+ceili(axis.length()*3.4),24,54)
		for i: int in n:
			var u := float(i)/float(n-1)
			var a := i*2.39996+t*0.52
			var point: Vector3=q.at+axis*u
			var face := d*cos(a)+x*sin(a)
			var rise := sin(i*1.717+t*1.2)
			var k := sqrt(1.0-0.67*rise*rise)
			var spot := point + (face*k+UP*rise*0.73)*r
			# Open scallops. A cut gold seam closes to a slit in a hush,
			# the two blue seams on a mirror run in opposing directions.
			out.append(VoxelShape.cube(spot,minf(0.52,r*0.292),DEEP if i%3 else INK,0.049))
			out.append(VoxelShape.cube(spot+UP*r*0.148,minf(0.34,r*0.181),INK,0.088))
			if i%3==0:
				out.append(VoxelShape.cube(spot+face*minf(0.25,0.16*r),0.078,tint,1.16))
		for j in 2:
			var sign_x := 1.0 if j==0 else -1.0
			for i in 14:
				var u := float(i)/13.0
				var a := PI*u
				var point: Vector3=q.at+axis*u
				var arc := x*(u*2.0-1.0)+d*sin(a)*sign_x
				if mode==2:
					arc += UP*sign_x*0.31*sin(a)*sin(a)
				elif mode==1:
					arc += UP*(0.54*sin(2.0*a+sign_x*t*2.3))
				else:
					arc += UP*(u*1.29-0.61)
				out.append(VoxelShape.cube(point+arc*r,0.108 if i==13 else 0.065,tint if i<13 else PEARL,1.14))

extends "res://scripts/duel/pairs/relay_light.gd"
## Only the needle and physical nips hit bodies. A cloud is one court
## summon without a collider. It interrupts observation but never fire.
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Fold := preload("res://scripts/duel/pairs/gilt_wings.gd")
var cloud: Node3D
var spent_cloud := false
var born := 0.0
var ends := 0.0
var dot_at := Vector3.INF
var glow_end := 0.0
var lead := Vector3.INF
var flecks := []
var nipped := {}
var reply := {}
var owner_only := 0
var next_nip := 0.0
var next_seek := 0.0
var range_m := 0.0
var quiet := false


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	range_m = Tuning.f("combo.moths.range_m")
	super()


func release_look() -> Dictionary:
	return {"chunks":[Fold.INK,Fold.OCHRE],"sparks":[Fold.BUTTER,Fold.SUN],"light":Fold.BUTTER,"n":12}


func _possible(f: Fighter) -> bool:
	return _light_target(f) and f.alive and is_instance_valid(f.torso) and not (f is Creature and int(f.memory.get("summoner",-1))==source.slot)


func _head(f: Fighter) -> VoxelPart:
	if not f is Creature and is_instance_valid(f.head) and not f.head.severed and not f.head.missing:
		return f.head
	return f.torso


func _hat() -> Vector3:
	return _head(source).global_position+UP*0.263


func _out() -> bool:
	return is_instance_valid(cloud) and not cloud.is_queued_for_deletion()


func _gather(at: Vector3) -> void:
	if not at.is_finite() or spent_cloud or retired:
		return
	spent_cloud = true
	if not Slots.enough(self):
		note("full")
		return
	cloud = Node3D.new()
	cloud.set_meta(&"raised_by",source.get_instance_id())
	court.add_child(cloud)
	cloud.global_position = at
	if duel==null:
		home.room.d.projectiles.register_summon(cloud)
	born = age
	ends = age+(spec.duration_s if spec.form in ["wall","raise"] else float(cfg.cloud_s))
	next_nip = age+float(cfg.nip_s)
	lead = at
	note("swarm",cloud.get_instance_id())
	cue("snow_glint",at)


func _scatter(reason: String) -> void:
	if not _out():
		return
	# During scene teardown the swarm may have left the tree first.
	var at := cloud.global_position if cloud.is_inside_tree() else lead
	cloud.remove_meta(&"raised_by")
	cloud.queue_free()
	cloud = null
	# The curtain and lantern owe their crossing attack to these wings.
	# No invisible gate or tracking lamp should outlive a local counter.
	posts.clear()
	lamp = Vector3.INF
	if not retired:
		splash(at,UP,20,2.07,0.057,[Fold.INK,Fold.OCHRE,Fold.BUTTER],0.91)
		cue("steam_hiss" if reason=="burned" else "snow_wind",at)
		note(reason,at)


func focus(hit: Dictionary,at: Vector3,dir: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if f!=null and (not _possible(f) or not is_instance_valid(p) or p.fighter!=f):
		return
	var focus_at := at-dir*0.095
	if spec.form=="burst" and flecks.size()<3:
		flecks.append(focus_at)
	if f==null and spec.form=="burst":
		return
	if f!=null and not struck.has(f.get_instance_id()):
		var h := skin_hit(f,p,dir,float(cfg.hit_k)*k,Fold.BUTTER)
		if h==null:
			return
		h.heat = 0.2
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
	if f!=null and spec.form!="beam":
		focus_at = _head(f).global_position-dir*0.31
	dot_at = focus_at
	glow_end = age+float(cfg.mark_s)
	if spec.form=="imbue":
		_gather(_hat())
	elif spec.form!="nova":
		_gather(focus_at)


func burst() -> void:
	super()
	if not flecks.is_empty() and not spent_cloud:
		dot_at = flecks[flecks.size()/2]
		glow_end = age+float(cfg.mark_s)
		_gather(dot_at)


func wall() -> void:
	super()
	if not posts.is_empty():
		_gather(posts[posts.size()/2]+UP*1.47)


func nova() -> void:
	super()
	_gather(_hat()+flat_aim()*0.61-UP*0.24)


func raise() -> void:
	super()
	if lamp.is_finite():
		_gather(lamp)


func _shed(h: HitEvent,_p: VoxelPart) -> void:
	if retired or coat<=0.0 or h.kind=="burn" or h.momentum()<=0.0:
		return
	reply = coat_hit(h,source.torso.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for item: Array in near(reply.at,float(cfg.coat_m)):
		var f: Fighter = item[0]
		if _possible(f) and coat_from(f,reply):
			owner_only = f.get_instance_id()
			relay(f,reply.at,false)
			break
	reply.clear()


func _score(a: Vector3,at: Vector3,power: float) -> float:
	if power<=0.0 or not at.is_finite():
		return 0.0
	var gap := a.distance_to(at)
	if gap>range_m or not sees(a,at):
		return 0.0
	return power/(1.0+0.088*gap)


func _seek(a: Vector3) -> Vector3:
	var home_glow := _hat()+flat_aim()*0.61-UP*0.24
	if spec.form in ["nova","imbue"]:
		return home_glow
	var pick := a
	var best := _score(a,home_glow,0.31)
	if best>0.0:
		pick = home_glow
	if dot_at.is_finite() and age<glow_end:
		var strength := _score(a,dot_at,3.77 if spec.form=="beam" and held>=0.0 else 0.88)
		if strength>best:
			pick = dot_at
			best = strength
	if lamp.is_finite() and _score(a,lamp,1.08)>best:
		pick = lamp
		best = _score(a,lamp,1.08)
	for pen: Caster in home.room.hands():
		if not is_instance_valid(pen) or not is_instance_valid(pen.input) or not is_instance_valid(pen.wizard) or not is_instance_valid(pen.wizard.f) or not pen.wizard.f.alive:
			continue
		if not pen.input.drawing and not pen.input.charged():
			continue
		var tip := pen.wizard.tip()
		var score := _score(a,tip,2.61 if pen.input.charged() else 1.58)
		if score>best:
			best = score
			pick = tip
			told["wand"] = pen.wizard.f.get_instance_id()
	for f: Fighter in others()+[source]:
		if not is_instance_valid(f.torso) or not f.alive:
			continue
		if Fire.is_burning(f) or (not f is Creature and ClothLayer.on() and ClothLayer.burning(f)):
			var at := _head(f).global_position
			var fire := _score(a,at,3.0)
			if fire>best:
				best = fire
				pick = at
	for spell: Node in home._alive():
		if spell==self or spell.retired or not spell.has_method(&"glows") or spell.get_script()==get_script():
			continue
		for light: Dictionary in spell.glows():
			var glow := _score(a,light.at,float(light.e))
			if glow>best:
				best = glow
				pick = light.at
	if spec.form=="wall" and not posts.is_empty():
		var middle: Vector3 = posts[posts.size()/2]+UP*1.47
		pick = middle+(pick-middle).limit_length(float(cfg.curtain_m))
	return pick


func _nip(a: Vector3) -> void:
	var reach := float(cfg.nip_m)
	for f: Fighter in others():
		if not _possible(f) or nipped.has(f.get_instance_id()) or (owner_only!=0 and f.get_instance_id()!=owner_only):
			continue
		var p := brushes(f,a,reach) if f is Creature else _head(f)
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var at := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		if a.distance_to(at)>reach or not sees(a,at):
			continue
		var way := a.direction_to(at)
		if way.is_zero_approx():
			way = flat_aim()
		if warded(f,way,at,"beasts"):
			continue
		var first := not struck.has(f.get_instance_id())
		var h := blow(f,p,at,way,budget*float(cfg.nip_k)*Tuning.f("combo.payload_share"),"beasts","cut")
		if h==null:
			continue
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*0.57)
		nipped[f.get_instance_id()] = true
		if first:
			var look := {"kind":"plaster","colors":[Fold.BUTTER,Fold.OCHRE],"emit":0.46,"fill":0.122,"climb_s":0.11,"burn_s":0.2,"linger_s":0.27}
			pay_off(f,way,0.71,look,"beasts")
			note("pressure",f.get_instance_id())
		note("nip",p)
		splash(at,UP,7,1.56,0.042,[Fold.SUN,Fold.OCHRE],0.71)
		return


func _crosses(a: Vector3,b: Vector3,r: float) -> bool:
	if not _out() or not a.is_finite() or not b.is_finite():
		return false
	var point := cloud.global_position
	if spec.form=="wall":
		var wing := flat_aim().cross(UP)*float(cfg.curtain_m)
		var c := point-wing
		var d := point+wing
		var closest := Geometry3D.get_closest_points_between_segments(a,b,c,d) if a.distance_squared_to(b)>0.000001 else PackedVector3Array([a,Geometry3D.get_closest_point_to_segment(a,c,d)])
		return closest[0].distance_to(closest[1])<=float(cfg.shade_m)+r and sees(point,closest[1]) and sees(closest[1],closest[0])
	var q := Geometry3D.get_closest_point_to_segment(point,a,b) if a.distance_squared_to(b)>0.000001 else a
	return q.distance_to(point)<=float(cfg.shade_m)+r and sees(point,q)


func obscures(a: Vector3,b: Vector3) -> bool:
	return _crosses(a,b,0.0)


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	if _crosses(a,b,width):
		_scatter("burned")


func felt(school: String,at: Vector3,r: float,_energy: float,from_at: Vector3) -> void:
	if retired or school not in ["fire","light","psychic"]:
		return
	if school=="psychic":
		if _crosses(at,at,r):
			_scatter("scared")
		return
	if _crosses(from_at if from_at.is_finite() else at,at,r):
		_scatter("burned")


func flame(at: Vector3,r: float) -> void:
	if _crosses(at,at,r):
		_scatter("burned")


func _lit_rune() -> void:
	if trap.is_empty() or age<float(trap.arm):
		return
	for hand: Caster in home.room.hands():
		if not is_instance_valid(hand) or not is_instance_valid(hand.input) or not is_instance_valid(hand.wizard) or not _possible(hand.wizard.f):
			continue
		if not hand.input.drawing and not hand.input.charged():
			continue
		var foot: Vector3 = trap.at
		var tip := hand.wizard.tip()
		if foot.distance_to(tip)<=float(trap.r)+0.83 and sees(foot+UP*0.2,tip):
			trap.clear()
			note("sprung",hand.wizard.f)
			sprung_light(hand.wizard.f,foot)
			break


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(source.torso) or not home.live():
		retire()
		return
	_lit_rune()
	super(dt)
	_answer()
	if not _out():
		return
	if age>=ends:
		_scatter("dispersed")
		return
	for p: SolidPieces.Piece in court.solid.pieces:
		if p.in_flight() and not p.ward_hit and p.school in ["light","fire"] and _crosses(p.prev,p.pos,p.radius):
			_scatter("burned")
			return
	var a := cloud.global_position
	if age>=next_seek:
		next_seek = age+0.051
		lead = _seek(a)
	var step := a.move_toward(lead,float(cfg.move_mps)*dt)
	if sees(a,step):
		cloud.global_position = step
	if age>=next_nip:
		next_nip = age+0.134
		_nip(cloud.global_position)


func busy() -> bool:
	return super() or _out() or not reply.is_empty()


func retire() -> void:
	if retired:
		return
	super()
	_scatter("gone")
	posts.clear()
	halo = Vector3.INF
	lamp = Vector3.INF
	held = -1.0
	coat = 0.0
	reply.clear()
	trap.clear()


func _exit_tree() -> void:
	retire()
	super()


func glows() -> Array:
	if _out():
		return [{"at":cloud.global_position,"c":Fold.BUTTER,"r":3.23,"e":1.14 if spec.form=="raise" else 0.64}]
	return []


func paint(out: Array) -> void:
	paint_light(out,Fold.BUTTER)
	var t := 0.0 if quiet else age
	var d := flat_aim()
	var side := d.cross(UP)
	if not trap.is_empty():
		Fold.seed(out,trap.at,side,t,1.18)
	for foot: Vector3 in posts:
		Fold.seed(out,foot,side,t,0.74)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		for j in 4:
			var u := d.rotated(UP,j*PI*0.5)
			Fold.insect(out,_hat()+u*0.18,u,t*0.28+j,0.66)
	if not _out():
		return
	var a := cloud.global_position
	var merge := clampf((age-born)/float(cfg.merge_s),0.0,1.0)
	if spec.form=="raise":
		Fold.insect(out,a+UP*0.41,d,t,1.57)
		out.append(VoxelShape.cube(a+UP*0.21,0.161,Fold.SUN,2.3))
	for i in 29:
		var phase := i*2.3999+t*(2.46+rnd(i,2))
		var offset := (0.24+rnd(i,5)*0.67)*float(cfg.shade_m)
		var at := a
		if not flecks.is_empty() and merge<1.0:
			at = (flecks[i%flecks.size()] as Vector3).lerp(a,merge)
		if spec.form=="wall":
			at += side*((i%7-3)*0.51+0.16*sin(phase))+UP*(cos(phase*0.6)*0.81)+d*0.18*sin(phase)
		else:
			at += side*cos(phase)*offset+UP*sin(phase)*offset+d*0.26*sin(phase*1.7)
		Fold.insect(out,at,d.rotated(UP,cos(phase)*0.67),t+i*0.191,0.78+rnd(i,4)*0.37)

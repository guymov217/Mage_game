extends "res://scripts/duel/pairs/bone_pageant.gd"
## A silent, dressed image on a genuine blocking shell. The wizard
## supplies only draw resources. The real guard owns the grip and HP.
const ImageSkin := preload("res://scripts/duel/mirage_art.gd")
var mask: ImageSkin
var flash_until := 0.0
var crossing := {}
var plumes := []
var feint := Vector3.INF


func _arrange(body: Guard) -> void:
	if spec.form=="nova" and source.on_ground and source.state=="stand":
		var here := feet_point()
		var gap := (body.global_position-here).slide(UP)
		if gap.length()>0.56 and gap.length()<=float(cfg.swap_m) and body.clear_to(source.torso.global_position):
			var apart := gap.normalized().cross(UP)*float(cfg.split_m)
			var a := ground(here.lerp(body.global_position,0.5)+apart)
			var b := ground(here.lerp(body.global_position,0.5)-apart)
			if a.is_finite() and b.is_finite() and sees(here+UP,a+UP) and body.clear_to(b+UP):
				crossing = {"mine":a,"his":b,"exit":body.global_position,"return_to":here,"next":false,"end":age+float(cfg.swap_s)}
	if not showing or Reveal.marked(source):
		return
	mask = ImageSkin.new()
	add_child(mask)
	mask.place(source,_center(body),float(cfg.life_s))
	mask.hide()
	note("dressed",source.get_instance_id())


func _center(body: Guard) -> Vector3:
	var height := clampf(source.torso.global_position.y-source.ground_level,0.79,1.37)
	var bob := 0.0 if quiet else 0.045*absf(sin(body.stride))
	return body.global_position+UP*(height+bob)


func _before_step(body: Guard,dt: float) -> bool:
	if crossing.is_empty():
		return false
	if age>=float(crossing.end) or not mobile(source) or not source.on_ground or DuelDodge.passing(source):
		crossing.clear()
		return false
	var my_goal: Vector3 = crossing.exit if crossing.next else crossing.mine
	var their_goal: Vector3 = crossing.return_to if crossing.next else crossing.his
	var dv := (my_goal-source.torso.global_position).slide(UP)
	var step := (their_goal-body.global_position).slide(UP)
	var travel := float(cfg.swap_mps)
	if dv.length()<0.22 and step.length()<0.19:
		if crossing.next:
			crossing.clear()
			note("crossed",source.get_instance_id())
		else:
			crossing.next = true
		return true
	var foot := body.floor_at(body.global_position+step.limit_length(dt*travel))
	if not foot.is_finite() or absf(body.global_position.y-foot.y)>0.12 or not sees(source.torso.global_position,my_goal+UP*0.71) or body.test_move(body.global_transform,foot-body.global_position):
		crossing.clear()
		return false
	if not carry(source,(dv*9.2).limit_length(travel),float(cfg.step_force),dt):
		crossing.clear()
		return false
	var before := body.global_position
	body.move_and_collide(foot-before)
	body.stride += before.distance_to(body.global_position)*5.8
	return true


func _dust(at: Vector3) -> void:
	plumes.append({"at":at,"born":age})
	splash(at,UP,16,2.29,0.075,[CHALK,Fingers.IVORY,Fingers.BONE],0.18)
	note("bone_dust",at)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	var was := coat>0.0
	super(h,p)
	if was and coat<=0.0 and showing and is_instance_valid(p):
		_dust(p.global_position)
		note("fake_injury",p)


func _on_guard(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or p.ward_hit or not hit.get("first",false) or hit.get("collider") not in guards:
		return
	if showing and is_instance_valid(mask):
		_dust(hit.at)
		flash_until = age+float(cfg.glimpse_s)
		mask.hide()
		_withdraw()
		if p.school=="light":
			_strip()
	super(p,hit)


func _masked(_body: Guard) -> bool:
	return showing and is_instance_valid(mask) and mask.visible


func _false_target(origin: Vector3) -> Vector3:
	if guards.size()==1 and _masked(guards[0]) and guards[0].clear_to(origin):
		return mask.global_position
	return Vector3.INF


func _strip() -> void:
	showing = false
	_withdraw()
	if is_instance_valid(mask):
		mask.hide()
		mask.queue_free()
		mask = null
	if not retired:
		note("stripped")


func _tease(at: Vector3) -> void:
	if guards.is_empty() and spec.form!="imbue":
		if not feint.is_finite():
			_dust(at)
		feint = at


func _maintain(_dt: float) -> void:
	while not plumes.is_empty() and age-float(plumes[0].born)>float(cfg.dust_s):
		plumes.pop_front()
	if not showing or not is_instance_valid(mask) or guards.is_empty():
		return
	if Reveal.marked(source):
		_strip()
		return
	var body: Guard = guards[0]
	mask.global_position = _center(body)
	mask.visible = age>=flash_until and body.growth>=0.94 and not body.dead
	if mask.visible:
		mask.track(float(cfg.life_s)-(age-body.born))
		_offer()


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	if retired or not showing:
		return
	if skin==source:
		_strip()
		return
	for body: Guard in guards:
		var chest := body.global_position+UP
		var near := Geometry3D.get_closest_point_to_segment(chest,a,b)
		if body.gap(near)<=width+0.14 and body.clear_to(near):
			_strip()


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired:
		return
	if school=="light":
		lit_segment(at,at+UP*0.44,r,null)
		if showing and brushes(source,at,r)!=null:
			_strip()
	elif school=="life":
		_cancel_receipts(at,r)
	super(school,at,r,energy,from_)


func dismiss(body: Guard) -> void:
	_strip()
	crossing.clear()
	super(body)


func extra() -> bool:
	return not plumes.is_empty() or super()


func _leave() -> void:
	_strip()
	plumes.clear()
	crossing.clear()
	super()


func _false_ink(out: Array,at: Vector3,t: float) -> void:
	# The last segment of this sign is always missing. It has no pen,
	# no recognition event, no sound emitter and no cost.
	var side := flat_aim().cross(UP)
	var phase := fposmod(t/float(cfg.chalk_s),1.0)
	var bits_ := 15 if quiet else floori(phase*24.0)
	for i: int in bits_:
		var u := float(i)/24.0
		var a := at+flat_aim()*0.12+side*(u-0.46)*0.72+UP*(0.23*sin(u*5.4)+0.19)
		out.append(VoxelShape.cube(a,0.047,HUSH,0.93))


func paint(out: Array) -> void:
	_real_bones()
	for q: Dictionary in marks+fields:
		_pile(out,q.at,0.88,flat_aim(),0.61 if spec.form=="wall" else 0.09)
	if not trap.is_empty():
		_pile(out,trap.at,1.21,flat_aim(),0.07)
	if not jet.is_empty():
		_strand(out,jet.from,jet.to,0.093)
		for i in 12:
			var pt: Vector3 = jet.from.lerp(jet.to,i/12.0)
			Anatomy.bone(out,pt+UP*0.097,pt-UP*0.097,0.066,HUSH)
	if not is_instance_valid(source) or not is_instance_valid(source.torso):
		return
	if coat>0.0 and showing:
		Fingers.hand(out,source.torso.global_position+UP*0.22+flat_aim()*0.24,UP,flat_aim(),0.74,0.41)
	for body: Guard in guards:
		if not _masked(body):
			continue
		var center := mask.global_position
		var wiz := source.get_parent() as Wizard
		var tip := center+body.face*0.52
		if is_instance_valid(wiz) and wiz.held_wand()!=null:
			tip = center+(wiz.tip()-source.torso.global_position)
		_false_ink(out,tip,age-body.born)
		for sign_: float in [-1.0,1.0]:
			var side := body.face.cross(UP)*sign_
			for j in 15:
				var h := j/14.0
				var edge := body.global_position+side*(0.46-0.17*h)+UP*(0.12+1.68*h)
				out.append(VoxelShape.cube(edge,0.047,HUSH,0.37))
	for q: Dictionary in plumes:
		var k := clampf((age-float(q.born))/float(cfg.dust_s),0.0,1.0)
		for i in 23:
			var vec := Vector3.RIGHT.rotated(UP,i*2.39996)
			var spot: Vector3 = q.at+vec*(0.11+0.44*k)+UP*(0.22*sin(i*1.49)+0.41*k)
			out.append(VoxelShape.cube(spot,0.11*(1.0-0.88*k),CHALK,0.13))
	if showing and feint.is_finite() and not plumes.is_empty():
		_false_ink(out,feint,age)

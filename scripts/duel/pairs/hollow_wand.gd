extends "res://scripts/duel/pairs/false_iron.gd"
## The real wand and the apparent one never share an equip slot. A
## stroke into empty air dispels this trick exactly once and costs no mana.
const Claim := preload("res://scripts/duel/pairs/pick_claim.gd")
const Pin := preload("res://scripts/duel/pairs/wand_fastener.gd")
const Echo := preload("res://scripts/duel/pairs/cast_echo.gd")
const BLUFF := &"ord_false_wand"
var hands := {}
var fakes := []
var coats := []
var exposed := false


func start() -> void:
	court.hits.landed.connect(_paid)
	super()


func _offset(i: int) -> Vector3:
	return flat_aim().rotated(UP,TAU*i/3.0+0.71)*float(cfg.offset_m)


func _send(dir: Vector3,part: float) -> void:
	var n := thrown.size()
	super(dir,part)
	if n==thrown.size() or exposed:
		return
	var side := flat_aim().cross(UP)
	for i in 3:
		var d := side.rotated(flat_aim(),TAU*i/3.0)
		fakes.append({"at":ev.tip+d*0.16,"v":(dir+d*0.121).normalized()*float(cfg.speed_mps),"born":age})
	note("lanes",fakes.size())


func imbue() -> void:
	super()
	for i in 3:
		var image := Echo.new()
		add_child(image)
		image.place(source,source.torso.global_position+_offset(i),coat)
		coats.append(image)


func setup_site(q: Dictionary) -> void:
	if spec.form!="nova":
		return
	var at: Vector3 = q.at+UP*0.147
	for piece: SolidPieces.Piece in court.solid.pieces:
		if piece.state!=SolidPieces.LOOSE or piece.mass_kg>float(cfg.loose_kg) or piece.energy or not (piece.school=="metal" or piece.mat.begins_with("metal")):
			continue
		if at.distance_to(piece.pos)<float(q.r) and sees(piece.pos,at):
			piece.vel = (piece.pos.direction_to(at)*2.62+UP*0.51).limit_length(2.96)
			note("rattle",piece.id)


# A normally equipped wand is welded to its grip. Fighter.release
# detaches that grip. Recheck the same weapon and side on the paid hit.
func _held_iron(wiz: Wizard, f: Fighter, side: String, w: Weapon) -> bool:
	return is_instance_valid(w) and w==wiz._wand and w.holder==f and wiz.wand_side()==side \
		and wiz.held_wand()==w and f.weapons.get(side)==w and not w.freeze and w.stuck==null \
		and w.chain_links.is_empty() and not is_instance_valid(w.chain_parent) \
		and not f.fixed_hand[side] and not wiz.hauled.has(side)


func _pin_contact(f: Fighter,p: VoxelPart,h: HitEvent,_d: Vector3,_k: float) -> void:
	if f is Creature:
		return
	var wiz := Pin.wizard_of(self,f)
	if wiz==null or not Iron.iron(self,f):
		note("wood")
		return
	var side := wiz.wand_side()
	var w := wiz.held_wand()
	if not _held_iron(wiz,f,side,w):
		return
	var arm: VoxelPart = f.arm[side].fore
	if not is_instance_valid(arm) or arm.severed or arm.missing or arm.hanging or arm.freeze:
		return
	if f.has_meta(BLUFF) or f.has_meta(Claim.CLAIM) or not sees(p.global_position,arm.global_position):
		return
	var id := f.get_instance_id()
	hands[id] = {"id":id,"f":f,"arm":arm,"part":p,"w":w,"h":h,"wiz":wiz,"side":side,"paid":false,"t":age,"lost":false,"image":null}
	note("magnet",id)


func _paid(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or not is_instance_valid(f) or not hands.has(f.get_instance_id()):
		return
	var q: Dictionary = hands[f.get_instance_id()]
	if q.h==h and q.part==p:
		q.paid = not res.is_empty() and not res.get("blocked",false) and not res.get("clot",false) and not res.get("cocoon",false) and float(res.get("dmg",0.0))>0.0
		if not q.paid:
			_end(q)


func _goal(w: Weapon,f: Fighter) -> Vector3:
	var at := w.global_position
	var iron := Field.attractor(self,f,at)
	# Without other loose iron the impact pin is the pole. The wand
	# falls by the struck wizard, never across the map to its attacker.
	var reach := Tuning.f("combo.disarm_max_m")
	var toward := iron if iron.is_finite() else at+flat_aim().cross(UP)*(reach*0.76)
	var delta := (toward-at).slide(UP).limit_length(reach)
	for k: float in [1.0,0.72,0.41,0.0]:
		var floor_ := ground(at+delta*k)
		if not floor_.is_finite():
			continue
		var end := floor_+UP*0.19
		if end.distance_to(at)<=reach and sees(at,end):
			return end
	return Vector3.INF


func _let_go(q: Dictionary) -> void:
	var w: Weapon = q.w
	var f: Fighter = q.f
	var arm: VoxelPart = q.arm
	if not eligible(f) or not Iron.iron(self,f) or arm.freeze or f.arm[q.side].fore!=arm or not _held_iron(q.wiz,f,q.side,w):
		_end(q)
		return
	var to := _goal(w,f)
	if not to.is_finite() or Knockback.guarded(f) or not RuneTrap.claim_control(f,float(cfg.immunity_s)):
		_end(q)
		note("immune")
		return
	var grip := arm.global_transform.affine_inverse()*w.global_transform
	if f.release(q.side)!=w:
		_end(q)
		return
	Claim.lease(f,w,q.side)
	q.lost = true
	q["origin"] = w.global_position
	q["to"] = to
	q["born"] = age
	q["end"] = age+Tuning.f("combo.illusion_metal.s")
	q["offset"] = grip
	q["flying"] = true
	q["layer"] = w.collision_layer
	q["mask"] = w.collision_mask
	w.freeze = true
	w.collision_layer = 0
	w.collision_mask = 0
	w.linear_velocity = Vector3.ZERO
	w.angular_velocity = Vector3.ZERO
	if not exposed and not q.get("shown",false) and not Reveal.marked(f):
		var image := MultiMeshInstance3D.new()
		image.multimesh = w.mm
		_dress_wand(image,q.wiz,w)
		image.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		image.set_instance_shader_parameter("held_item",1.0)
		add_child(image)
		image.global_transform = arm.global_transform*grip
		f.set_meta(BLUFF,self)
		q.image = image
		note("bluff",q.id)
	note("lost",w)


func _dress_wand(image: MultiMeshInstance3D,wiz: Wizard,w: Weapon) -> void:
	# The owner masks this coarse voxel mesh under the workshop shell.
	# Build the same length and finish on our own collisionless node.
	const Parts := preload("res://scripts/duel/wand_parts.gd")
	var pieces := Wizard.wand_meshes(Wizard.wand_run(w),w.vox.size()-1,w.vs,wiz.wand_wood)
	if pieces.is_empty():
		return
	image.layers = 0
	for i in 3:
		var choice := Parts.part(wiz._workshop_code,i)
		var where := int([0,3,4][i])
		if choice!=0 and where<pieces.size():
			pieces[where][2] = Color(Parts.PAINT[i][choice])
	for row_: Array in pieces:
		var skin := MeshInstance3D.new()
		skin.mesh = row_[0]
		skin.position = row_[1]
		var paint_ := StandardMaterial3D.new()
		paint_.albedo_color = row_[2]
		paint_.roughness = row_[3]
		skin.material_override = paint_
		skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		image.add_child(skin)


func _land(q: Dictionary) -> void:
	if not q.lost or not q.flying:
		return
	q.flying = false
	if is_instance_valid(q.w):
		var w: Weapon = q.w
		w.collision_layer = q.layer
		w.collision_mask = q.mask
		w.freeze = false
		if not is_instance_valid(w.holder):
			w.linear_velocity = -UP*0.51
			w.sleeping = false
			w.reset_physics_interpolation()
			if not retired:
				cue("brand_clang",w.global_position)
				note("clatter",w.global_position)


func _erase(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(BLUFF) and q.f.get_meta(BLUFF)==self:
		q.f.remove_meta(BLUFF)
	if is_instance_valid(q.image):
		q.image.hide()
		q.image.queue_free()
	q.image = null


func _end(q: Dictionary) -> void:
	_land(q)
	_erase(q)
	hands.erase(q.id)


func consume_image(f: Fighter) -> bool:
	if retired or not hands.has(f.get_instance_id()):
		return false
	var q: Dictionary = hands[f.get_instance_id()]
	var valid: bool = q.lost and is_instance_valid(q.image) and is_instance_valid(q.w) and is_instance_valid(q.wiz) and not is_instance_valid(q.w.holder) and Claim.bare(q.wiz)!="" and not Reveal.marked(f) and age<float(q.end)
	_erase(q)
	if valid:
		note("empty_stroke",q.id)
	return valid


func _hand(q: Dictionary) -> void:
	if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.wiz) or not is_instance_valid(q.w) or not is_instance_valid(q.arm) or q.arm.fighter!=q.f or q.arm.missing or q.arm.severed or q.arm.hanging:
		_end(q)
		return
	if not q.lost:
		if q.paid:
			_let_go(q)
		elif age>float(q.t)+0.32:
			_end(q)
		return
	var w: Weapon = q.w
	if age>=float(q.end) or is_instance_valid(w.holder) or is_instance_valid(q.f.weapons.get(q.side)):
		_end(q)
		return
	if q.flying:
		var u := clampf((age-float(q.born))/float(cfg.pull_s),0.0,1.0)
		var dest: Vector3 = q.origin.lerp(q.to,u)
		if not sees(w.global_position,dest):
			_land(q)
		else:
			w.global_position = dest
			if u>=1.0:
				_land(q)
	if Reveal.marked(q.f) or Claim.bare(q.wiz)=="":
		_erase(q)
	if is_instance_valid(q.image):
		q.image.global_transform = q.arm.global_transform*q.offset
	elif not q.flying:
		_end(q)


func _remove_coats() -> void:
	for image: Node3D in coats:
		if is_instance_valid(image):
			image.hide()
			image.queue_free()
	coats.clear()


func upkeep(dt: float) -> void:
	for q: Dictionary in hands.values():
		_hand(q)
	for lane: Dictionary in fakes.duplicate():
		var next: Vector3 = lane.at+lane.v*dt
		if age>float(lane.born)+float(cfg.flight_s) or not sees(lane.at,next):
			fakes.erase(lane)
		else:
			lane.at = next
	if coat<=0.0 or Reveal.marked(source):
		_remove_coats()
	for i: int in coats.size():
		var image: Node3D = coats[i]
		var base := source.torso.global_position
		image.global_position = base+_offset(i)
		image.visible = sees(base,image.global_position) and ground(image.global_position).is_finite()
		image.track(coat)


func extra() -> bool:
	return not fakes.is_empty() or not hands.is_empty()


func stop_all() -> void:
	for q: Dictionary in hands.values():
		_end(q)
	_remove_coats()
	fakes.clear()


func lit_segment(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	if retired:
		return
	for q: Dictionary in hands.values():
		if is_instance_valid(q.arm) and (skin==q.f or _near(a,b,q.arm.global_position,r+0.57)):
			# Light may arrive after the hit but before the deferred pull.
			q["shown"] = true
			_erase(q)
			note("reveal",q.id)
	var points := []
	for lane: Dictionary in fakes:
		points.append(lane.at)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			points.append(p.pos)
	for image: Node3D in coats:
		points.append(image.global_position)
	var sites := fields+marks
	if not trap.is_empty():
		sites.append(trap)
	for q: Dictionary in sites:
		points.append(q.at+UP*0.21)
		for i in 3:
			points.append(q.at+UP*0.21+_offset(i))
	if not jet.is_empty():
		var close := Geometry3D.get_closest_points_between_segments(a,b,jet.from,jet.to)
		if close[0].distance_to(close[1])<=float(cfg.offset_m)+r and sees(close[0],close[1]):
			points.append(close[0])
	for point: Vector3 in points:
		if _near(a,b,point,r+0.39):
			exposed = true
			fakes.clear()
			_remove_coats()
			note("lanes_shown")
			return


func spark(at: Vector3,r: float) -> void:
	if retired:
		return
	super(at,r)
	for q: Dictionary in hands.values():
		if is_instance_valid(q.arm) and _near(at,at,q.arm.global_position,r+0.52):
			_end(q)
			note("overloaded")


func details(out: Array) -> void:
	var t := 0.0 if quiet else age
	for q: Dictionary in hands.values():
		if is_instance_valid(q.image):
			var pt: Vector3 = q.image.global_position
			for i in 5:
				var d := UP.rotated(Vector3.FORWARD,t*2.91+i*TAU/5.0)
				Ink.line(out,pt+d*0.075,pt+d*0.109,0.031,IRIS,0.95)
	for lane: Dictionary in fakes:
		_stud(out,lane.at,1.0,t)
	if exposed:
		return
	var rows := marks+fields
	if not trap.is_empty():
		rows.append(trap)
	for i in 3:
		var offset := _offset(i)
		if not jet.is_empty():
			var a: Vector3 = jet.from+offset*0.11
			var b: Vector3 = jet.to+offset
			Ink.line(out,a,b,0.053,IRIS)
			for k in 4:
				Emblem.magnet(out,a.lerp(b,fposmod(k/4.0+t*1.76,1.0)),0.68,t)
		for q: Dictionary in rows:
			var at: Vector3 = q.at+offset+UP*0.12
			if spec.form in ["wall","raise"]:
				var high := at+UP*(1.47 if spec.form=="raise" else 1.93)
				Ink.line(out,at,high,0.122,DEEP)
				Emblem.magnet(out,high,0.97,t)
			else:
				var radius := float(q.r) if spec.form=="nova" else 0.48
				for j in 7:
					var d := flat_aim().rotated(UP,TAU*j/7.0+t*1.23)
					Ink.line(out,at+d*radius,at+d*radius+d.cross(UP)*0.139,0.061,IRIS)
				Emblem.magnet(out,at,0.83,t)
		if i<coats.size() and coats[i].visible:
			Emblem.magnet(out,coats[i].global_position+flat_aim()*0.218,0.81,t)

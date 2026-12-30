extends "res://scripts/duel/pairs/buried_iron.gd"
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ferrous := preload("res://scripts/duel/pairs/ferrous_load.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Drive := preload("res://scripts/duel/pairs/prop_drive.gd")
var rebels := {}
var hushed := {}
var raised := {}
const Ring := preload("res://scripts/duel/party_throw.gd")
var launched := {}
var sailing := {}


const FacetTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _facet_contacts := []


func _facet_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	FacetTrace.inlay_contact(h,f,p,res,self,_facet_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_facet_strike)
	accents = Color("ff9c52")
	outer = Color("413d5d")
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func armoured(gear: Dictionary,at: Vector3,dir: Vector3) -> void:
	var id: int = gear.p.get_instance_id()
	if gear.ad.mat not in Iron.METAL or gear.ad.has("forge_owner") or not gear.ad.get("anvil",{}).is_empty():
		return
	if not Ferrous.live(gear.f,gear.p) or not eligible(gear.f) or raised.has(id) or hushed.has(id):
		return
	if not Slots.enough(self):
		# A covered socket cannot fall back to the bare-skin hammer.
		hushed[id] = true
		note("full")
		return
	var body := Plate.new()
	if not body.drop(self,gear.f,gear.p,gear.ad,dir):
		body.free()
		return
	var token := Drive.Post.new()
	token.cast = self
	token.set_meta(&"raised_by",source.get_instance_id())
	court.add_child(token)
	if duel==null:
		home.room.d.projectiles.register_summon(token)
	var q := {"body":body,"seat":token,"p":gear.p,"f":gear.f,"go":age+float(cfg.wind_s),"end":age+float(cfg.chase_s),"rushed":false}
	rebels[id] = q
	raised[id] = true
	note("rebel",id)
	cue("brand_clang",at)


func _quiet(id: int) -> void:
	if not rebels.has(id):
		return
	var q: Dictionary = rebels[id]
	rebels.erase(id)
	if is_instance_valid(q.seat) and not q.seat.is_queued_for_deletion():
		q.seat.cast = null
		q.seat.retire()
	if is_instance_valid(q.body) and not q.body.reclaimed and not _claimed(q.body):
		q.body.gravity_scale = 1.0
		q.body.linear_velocity *= 0.23
		q.body.angular_velocity *= 0.41
		q.body.departed = true
	note("still",id)


func _rap(f: Fighter,p: VoxelPart,where: Vector3,way: Vector3,k: float,finisher := false) -> bool:
	if not eligible(f) or not Ferrous.live(f,p) or hushed.has(p.get_instance_id()) or way.is_zero_approx():
		return false
	var h := blow(f,p,where,way.normalized(),budget*k*Tuning.f("combo.payload_share"),"animation")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.tap_pit_m))
	if finisher:
		h.set_meta(&"spring_owner",get_instance_id())
	cue("brand_clang",where)
	splash(where,-way.normalized(),6,1.42,0.036,[STEEL,accents,outer],0.23)
	return true


func _claimed(body: Plate) -> bool:
	return body.freeze or body.has_meta(&"ord_tk_held") or body.has_meta(&"ord_woken_prop")


# The real plate hull has to intersect its wearer. A close pass alone
# cannot strike the old socket or jump across a Ward to reach a limb.
func _swat(body: Plate,f: Fighter) -> bool:
	var hull := body.get_child(0) as CollisionShape3D
	if hull==null or hull.disabled or hull.shape==null:
		return false
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = hull.shape
	probe.transform = hull.global_transform
	probe.collision_mask = VoxelPart.LAYER_BODY
	probe.exclude = [body.get_rid()]
	var hit := get_world_3d().direct_space_state.get_rest_info(probe)
	if hit.is_empty():
		return false
	var receiver := instance_from_id(int(hit.collider_id)) as VoxelPart
	if receiver==null or receiver.fighter!=f:
		return true
	var limb: VoxelPart = receiver.host_part(int(hit.shape))
	var point: Vector3 = hit.point
	var dir := body.linear_velocity.normalized()
	if not Ferrous.live(f,limb) or not point.is_finite() or dir.is_zero_approx() or not sees(body.global_position,point):
		return true
	if not warded(f,dir,point,"animation") and _rap(f,limb,point,dir,float(cfg.plate_k)*clampf(body.mass/1.42,0.42,1.0)):
		note("swat",limb.get_instance_id())
		note("swat_at",point)
	return true


func _attack(q: Dictionary) -> bool:
	var body: Plate = q.body
	if age>=q.end or not is_instance_valid(body) or not body.is_inside_tree() or body.is_queued_for_deletion() or body.reclaimed or not body._installed():
		return false
	if _claimed(body) or not Ferrous.live(q.f,q.p) or not eligible(q.f) or not is_instance_valid(q.seat) or q.seat.is_queued_for_deletion():
		return false
	if age<q.go:
		return true
	var a := body.global_position
	var part: VoxelPart = q.p
	var point := part.to_global(part.to_local(a).clamp(-part.half_ext,part.half_ext))
	if not sees(a,point):
		return false
	if not q.rushed:
		if a.distance_to(point)>float(cfg.limit_m) or a.distance_to(point)<0.045:
			return false
		q.rushed = true
		body.gravity_scale = 0.29
		body.linear_velocity = a.direction_to(point+UP*0.042)*float(cfg.swing_mps)
		body.angular_velocity = flat_aim().cross(UP)*6.8
		note("rush",a)
	elif a.distance_to(point)<float(cfg.reach_plate_m):
		return not _swat(body,q.f)
	return true


# Keep the hammer on the actual entry hole. The hub can extend well
# outside a thin limb. A creature instead carries its own surviving cell.
func _socket(q: Dictionary) -> bool:
	var pin: SolidPieces.Piece = q.piece
	if pin==null:
		return q.f is Creature and q.cell!=null and q.cell.holds()
	if not Ferrous.ours(self,q.f,q.p,pin) or pin.ward_hit or pin.has_meta(&"catcher_hold"):
		return false
	var hole: Vector3 = pin.local*(Vector3.FORWARD*(pin.size_m*0.5-pin.depth))
	q.at = q.p.to_global(hole)
	# Positive Z is the back of this real slug, even after the limb turns.
	q["spring_axis"] = (q.p.global_basis*q.get("hinge",pin.local.basis.z)).normalized()
	if not q.has("socket_local"):
		q["socket_local"] = q.p.to_local(q.at)
	return q.at.is_finite()


func seated(q: Dictionary) -> void:
	if not _socket(q):
		shrink_back(q)
		return
	q["tap_at"] = age+Tuning.f("combo.turncoat.tap_s")
	q["beats"] = 0
	# Aim the last punch through its own lane. A low trap kicks out
	# from the trap rather than across the caster's current view.
	var radial: Vector3 = (q.f.torso.global_position-q.at).slide(UP)
	q["punch"] = radial.normalized() if spec.form in ["wall","rune","nova","raise"] and radial.length()>0.08 else flat_aim()


# A slow windup, a short hold and a quick smack. Only the physical
# pin on a wizard can be levered out. Creature cells keep their own rules.
func _wind(q: Dictionary) -> float:
	var u := clampf(1.0-(float(q.tap_at)-age)/Tuning.f("combo.turncoat.tap_s"),0.0,1.0)
	return smoothstep(0.0,0.59,u)*(1.0-smoothstep(0.77,1.0,u))


# A wind-up toy on the first beat, an absurdly oversized prizefighter
# on the second. Keep the compressed fist big up to the contact frame.
func _inflate(q: Dictionary) -> float:
	if quiet:
		return 2.62
	var u := 1.0-(float(q.tap_at)-age)/Tuning.f("combo.turncoat.tap_s")
	if q.beats==0:
		return lerpf(1.0,2.03,smoothstep(0.0,0.46,u))
	return lerpf(2.03,3.36,smoothstep(0.04,0.62,u))


# A queued tap may still be refused. Spend one launch per victim only
# when that same final tap reaches the live, still-owned socket.
func _struck(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	super(h,f,p,res)
	if retired or h.get_meta(&"spring_owner",0)!=get_instance_id() or not robe_contact(res) or res.get("blocked",false) or not res.has("dmg"):
		return
	if not is_instance_valid(f) or f is Creature or not f.alive or not eligible(f) or not mobile(f) or not is_instance_valid(p):
		return
	var id := f.get_instance_id()
	var socket := p.get_instance_id()
	if launched.has(id) or not changes.has(socket) or hushed.has(socket) or raised.has(socket):
		return
	var q: Dictionary = changes[socket]
	if q.f!=f or q.p!=p or q.beats!=int(cfg.tap_n) or not _socket(q):
		return
	var at: Vector3 = res.get("contact_point",h.point)
	if not at.is_finite() or f.torso.freeze:
		return
	var speed := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
	var gain := Tuning.f("knockback.gain_hit")*Knockback.school_k("animation")
	if gain<=0.0 or speed<=0.0:
		return
	var way: Vector3 = (q.punch+UP*0.63).normalized()
	var power := Knockback.push_only(f,Knockback.body_mass(f)*speed/gain,way,at,"animation",false,p)
	if power<=0.0:
		return
	launched[id] = true
	note("uppercut",{"at":at,"part":str(p.part_name),"way":way,"limit":speed})
	cue("rock_knock",at)
	if f.has_meta(&"ord_gravepost") or f.has_meta(&"ord_drag_root") or f.state!="down":
		return
	var flight := {"f":f,"until":age+0.72,"incoming":Vector3.ZERO}
	_pop_hat(f,q.punch,at,flight)
	sailing[id] = flight


# The original felt hat hangs in the air while its owner sails away.
# Its rigid body falls back under gravity and can bounce off scenery.
func _pop_hat(f: Fighter,away: Vector3,at: Vector3,flight: Dictionary) -> void:
	if not is_instance_valid(duel) or not is_instance_valid(duel.wizard(f.slot)) or duel.wizard(f.slot).f!=f:
		return
	var hat: WizardHat = duel.wizard(f.slot).hat
	if not is_instance_valid(hat) or not is_instance_valid(f.head) or f.head.severed or f.head.missing:
		return
	# The first hit can already have knocked it off. A direct Turncoat
	# punch flips that same loose hat like a pancake in the backwash.
	# A borrowed Chaos roll gets the punch, not the floor trick.
	if hat.flown:
		var brim := hat.body_
		if has_meta(&"rolled_receipt") or not is_instance_valid(brim) or not brim.is_inside_tree() or brim.is_queued_for_deletion():
			return
		var centre := brim.global_position+UP*0.14
		if centre.distance_to(at)>2.25 or not sees(at,centre):
			return
		flight["gust"] = {"brim":brim,"at":at,"away":away,"due":age+0.12}
		return
	hat.fly()
	if is_instance_valid(hat.body_):
		hat.body_.linear_velocity = UP*3.75-away*0.43
		hat.body_.angular_velocity = UP*7.0+away.cross(UP)*2.15
		note("hat_pop",hat.body_.global_position)


# A beat later the trailing gust reaches the ground, after the feet
# have cleared it. An already moving or captured hat stays with its owner.
func _backwash(gust: Dictionary) -> void:
	var brim: RigidBody3D = gust.brim
	if not is_instance_valid(brim) or brim.is_queued_for_deletion() or not brim.is_inside_tree():
		return
	if brim.freeze or brim.has_meta(&"ord_tk_held") or brim.has_meta(&"ord_woken_prop") or brim.linear_velocity.length()>2.4:
		return
	var centre := brim.global_position+UP*0.14
	if centre.distance_to(gust.at)>2.25 or not sees(gust.at,centre):
		return
	var away: Vector3 = gust.away
	brim.sleeping = false
	brim.linear_velocity = UP*6.0-away*0.84
	brim.angular_velocity = UP*3.2+away.cross(UP)*10.8
	note("brim_flip",brim.get_instance_id())
	if not quiet:
		splash(centre,UP,6,1.26,0.049,[Emblem.GOLD,STEEL],0.24)


# A wall must actually stop part of this wizard. One soft ricochet
# consumes the flight. No second hit, damage event or fresh fall timer.
func _bank(q: Dictionary) -> bool:
	var f: Fighter = q.f
	if age>=q.until or not is_instance_valid(f) or not f.alive or not eligible(f) or f.state!="down" or is_instance_valid(f.grabbed_by):
		return false
	if q.has("gust") and age>=q.gust.due:
		_backwash(q.gust)
		q.erase("gust")
	var impact := Ring.contact(f,q.incoming,null,1.95)
	if not impact.is_empty():
		# Return part of the speed lost to the stone, without adding
		# more when the solver already bounced him away.
		var away: Vector3 = impact.normal.slide(UP).normalized()
		var speed := minf(2.20,float(impact.speed)*0.76)
		var dv := clampf(speed-Knockback.com_velocity(f).dot(away),0.0,minf(float(home.room.limits().dv_mps),Tuning.f("combo.max_push")))
		if dv>0.0:
			var impulse := Knockback._cap(f,away*dv)
			for part: VoxelPart in f.parts:
				if is_instance_valid(part) and not part.severed:
					part.apply_central_impulse(impulse*part.mass)
		if not quiet:
			Ring.show_slam(impact.at,impact.normal,impact.speed)
		note("ropes",{"at":impact.at,"part":str(impact.part.part_name),"normal":impact.normal})
		return false
	q.incoming = Knockback.com_velocity(f)
	return true


func _jam(q: Dictionary) -> bool:
	if q.piece==null:
		return false
	var axis: Vector3 = q.spring_axis
	var start: Vector3 = q.at
	var wind := _wind(q)
	var reach := (0.116+0.184*wind)*_inflate(q)
	var probe := PhysicsRayQueryParameters3D.create(start,start+axis*reach,MASK)
	probe.hit_from_inside = true
	var rock := get_world_3d().direct_space_state.intersect_ray(probe)
	if rock.is_empty():
		return false
	# A shin can rotate down after the shot. Hinge along the floor
	# instead of letting a trap disarm itself. Still check the corner.
	if rock.normal.y>0.75 and axis.y<0.0:
		var along := axis.slide(UP)
		if along.length_squared()<0.01:
			along = -flat_aim()
		axis = (along.normalized()+UP*0.32).normalized()
		q["hinge"] = q.p.global_basis.inverse()*axis
		q["spring_axis"] = axis
		if not q.has("folded"):
			q["folded"] = true
			note("heel_fold",q.id)
		probe.to = start+axis*reach
		rock = get_world_3d().direct_space_state.intersect_ray(probe)
		if rock.is_empty():
			return false
	var at: Vector3 = rock.position
	shrink_back(q)
	note("spring_jammed",q.id)
	cue("snow_glint",at)
	if not quiet:
		splash(at,-axis,7,1.52,0.041,[Color("66ebd1"),STEEL,Emblem.GOLD],0.27)
	return true


func tick_pin(q: Dictionary,_dt: float) -> void:
	if not _socket(q):
		shrink_back(q)
		return
	if raised.has(q.id) or hushed.has(q.id) or q.beats>=int(cfg.tap_n):
		return
	if _jam(q) or age<q.tap_at:
		return
	q.beats += 1
	q.tap_at = age+Tuning.f("combo.turncoat.tap_s")
	var direction: Vector3 = q.at.direction_to(q.p.global_position)
	if direction.is_zero_approx():
		direction = flat_aim()
	if warded(q.f,direction,q.at,"animation"):
		hushed[q.id] = true
		return
	var final_beat: bool = q.piece!=null and q.beats==int(cfg.tap_n)
	if _rap(q.f,q.p,q.at,direction,float(cfg.tap_k),final_beat):
		note("rap_point",q.at)
		note("tap",q.beats)


func upkeep(dt: float) -> void:
	super(dt)
	for id: int in sailing.keys():
		if not _bank(sailing[id]):
			sailing.erase(id)
	for id: int in rebels.keys():
		var q: Dictionary = rebels[id]
		if not _attack(q):
			_quiet(id)


func _silence(at: Vector3,r: float) -> void:
	for id: int in rebels.keys():
		var body: Plate = rebels[id].body
		if is_instance_valid(body) and body.global_position.distance_to(at)<=r+0.27 and sees(at,body.global_position):
			_quiet(id)
	for q: Dictionary in changes.values():
		if at.distance_to(q.at)<=r+0.23 and sees(at,q.at):
			hushed[q.id] = true
			note("muted",q.id)
	for q: Dictionary in receipts.values():
		if is_instance_valid(q.gear.p) and at.distance_to(q.at)<=r+0.23 and sees(at,q.at):
			hushed[q.gear.p.get_instance_id()] = true


func spark(at: Vector3,r: float) -> void:
	if not retired:
		_silence(at,r)
		super(at,r)


func felt(school: String,at: Vector3,r: float,energy: float,_origin: Vector3) -> void:
	if retired or energy<=0.0:
		return
	if school=="necromancy":
		_silence(at,r)
	elif school=="lightning":
		spark(at,r)


func extra() -> bool:
	return super() or not rebels.is_empty() or not sailing.is_empty()


func stop_all() -> void:
	sailing.clear()
	for id: int in rebels.keys():
		_quiet(id)
	super()


# The columns run from the striking face to the cuff. Each digit is
# the half thickness of that leather panel, in cells. The rows below
# the palm shape the tucked thumb. Cache only the exposed surface.
const MITT_PROFILE := [
	"....111.......",
	"..123332......",
	".123444321....",
	"12344444322222",
	"23444444333333",
	"23444444333333",
	"23444444333333",
	"12333443333333",
	".122.222222222",
	".....2332.....",
	"....1232......",
	".....11.......",
]
var _mitt_skin := []


static func _leather(x: int,y: int,z: int) -> Color:
	# A stitched ivory cuff with a dark leather edge and brass clasps.
	if x>=9:
		if x==13 and y==5 and z<=1:
			return Color("ffc047")
		if x==13 and z==0 and y in [4,6]:
			return Color("ff9733")
		if x==9 or x==13:
			return Color("442133")
		if x==10:
			return Color("ffb540")
		if y==5 and z==3:
			return Color("432645")
		return Color("fff2d1") if y<7 else Color("c79673")
	# The dark curl and the ridge along the thumb stay readable on
	# either hand, including in silhouette against the caster's sparks.
	if y>=9:
		return Color("ff6344") if y==9 and x<8 else Color("cb1f2a") if y==10 else Color("63152c")
	if y==8 or (y==7 and x>=5):
		return Color("65132b")
	if x==8 or y>=7 or (x<2 and y>5):
		return Color("a31229")
	if (y==1 and x in [3,4,5]) or (y==2 and x==2 and z>=2):
		return Color("ffb479")
	if y<=2 or (x==1 and y<=4):
		return Color("ff5639")
	return Color("ed202a") if y<=5 else Color("cf1521")


func _mitt() -> Array:
	if not _mitt_skin.is_empty():
		return _mitt_skin
	var cells := {}
	for y in MITT_PROFILE.size():
		var row: String = MITT_PROFILE[y]
		for x in row.length():
			if row[x]==".":
				continue
			var radius := int(row[x])
			for z in range(-radius,radius+1):
				cells[Vector3i(x,y,z)] = true
	for p: Vector3i in cells:
		for step: Vector3i in [Vector3i.RIGHT,Vector3i.LEFT,Vector3i.UP,Vector3i.DOWN,Vector3i.FORWARD,Vector3i.BACK]:
			if not cells.has(p+step):
				var at := Vector3((p.x+0.5)/14.0,4.5-p.y,p.z)
				_mitt_skin.append([at,_leather(p.x,p.y,absi(p.z))])
				break
	return _mitt_skin


func _jack(out: Array,q: Dictionary) -> void:
	var axis: Vector3 = q.spring_axis
	var side := axis.cross(UP if absf(axis.y)<0.96 else Vector3.RIGHT).normalized()
	var top := side.cross(axis)
	var wind := 0.63 if quiet else _wind(q)
	var growth := _inflate(q)
	# Compress the padding at contact. The knuckles return to the exact
	# entry hole and the cuff stays at the back of the collision probe.
	var face: Vector3 = q.at+axis*(0.116*wind*growth)
	var length_m := (0.116+0.068*wind)*growth
	var broad := (0.020+0.0015*(1.0-wind))*growth
	var last: Vector3 = q.at
	for i in range(1,21):
		var a := i*TAU/8.0
		var point: Vector3 = q.at.lerp(face,i/20.0)+(side*cos(a)+top*sin(a))*0.061*growth
		var tint := Color("c0ecff") if i%8<4 else Color("426589")
		Ink.line(out,last,point,0.025*growth,tint,0.75)
		last = point
	# Crystal.clear_eye shrinks individual cubes near the camera. Bring
	# their centres together as well so leather does not turn into a grid.
	var shrink := 1.0
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	if eye!=null:
		var lens: Dictionary = Tuning.value("lab.eye")
		var distance := eye.global_position.distance_to(face+axis*length_m*0.5)
		shrink = clampf(inverse_lerp(float(lens.near_m),float(lens.clear_m),distance),0.0,1.0)
	if shrink<=0.0:
		return
	# Keep the mitten together against the full-size physical stud.
	# The normal near cut still takes the whole hand out of view.
	var padding := minf(1.0,shrink*2.4)
	var size_m := 0.025*growth*padding/shrink
	var frame := Basis(axis*length_m,top*broad,side*broad).scaled(Vector3.ONE*padding)
	for cell: Array in _mitt():
		out.append(VoxelShape.cube(face+frame*cell[0],size_m,cell[1],0.85))


func details(out: Array) -> void:
	FacetTrace.facets(self,out,_facet_contacts,0,Color("dc7747"),Color("fffac4"))
	super(out)
	for q: Dictionary in rebels.values():
		if not is_instance_valid(q.body):
			continue
		var a: Vector3 = q.body.global_position+UP*0.18
		var side := flat_aim().cross(UP)
		for j in 2:
			var d := side*(1.0 if j==0 else -1.0)
			Ink.line(out,a+d*0.041,a+d*0.133+UP*0.068,0.064,accents,1.25)
			out.append(VoxelShape.cube(a+d*0.077-UP*0.074,0.081,Emblem.GOLD,1.26))
	for q: Dictionary in changes.values():
		if raised.has(q.id) or hushed.has(q.id) or not q.has("tap_at") or q.beats>=int(cfg.tap_n):
			continue
		if q.piece!=null:
			_jack(out,q)
			continue
		var u := 0.34 if quiet else clampf((float(q.tap_at)-age)/Tuning.f("combo.turncoat.tap_s"),0.0,1.0)
		var a: Vector3 = q.at
		var b := a+UP*(0.029+sin(PI*u)*0.194)
		Ink.line(out,a,b,0.051,outer,0.82)
		_stud(out,b,0.37,0.0)

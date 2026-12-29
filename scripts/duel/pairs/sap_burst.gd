extends "res://scripts/duel/pairs/may_floor.gd"
## The root spends its juice once. Real wooden needles share the
## original body ledger and lodge only after a genuine tissue receipt.
const Coil := preload("res://scripts/duel/pairs/plate_arc.gd")
const Amber := Color("ffd958")
const Pith := Color("fff0bf")
var bursts := []
var discharged := false
var muted := false
var limit := 0


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":[Pith,Amber],"light":Amber,"n":16}


func _plant(_a: Vector3,_d: Vector3) -> void: pass


func _tell(f: Fighter,way: Vector3,speed: float) -> void:
	var look := {"kind":"plaster","colors":[Amber,Pith,Leaf.BARK[0]],"fill":0.154,"emit":0.46,"top":0.42,"climb_s":0.13,"burn_s":0.15,"linger_s":0.47}
	pay_off(f,way,speed,look,"nature")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func _thrust(f: Fighter,p: VoxelPart,d: Vector3,k: float) -> void:
	if not valid(f) or struck.has(f.get_instance_id()):
		return
	super(f,p,d,k)
	if muted or not struck.has(f.get_instance_id()):
		return
	var at := ground(p.global_position)
	if not at.is_finite():
		return
	Coil.limp(self,f,k)
	_split(at,d,k,f.get_instance_id() if spec.form=="imbue" else 0)


func _split(a: Vector3,axis: Vector3,k: float,only: int) -> void:
	if muted or discharged or not Bloom.soil(self,a):
		return
	discharged = true
	var soil := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a+UP*0.17,a-UP*0.21,MASK))
	var floor_piece := SolidPieces.breakable_of(soil.get("collider"))
	var hardwood := is_instance_valid(floor_piece) and floor_piece.kind=="wood"
	var count := Tuning.i("combo.nature_lightning.splinters")
	limit = count+(2 if hardwood else 0)
	var power := budget*float(cfg.volley_k)*Tuning.f("combo.payload_share")*clampf(k,0.47,1.0)/limit
	var forward := axis.slide(UP).normalized() if not axis.slide(UP).is_zero_approx() else flat_aim()
	for i: int in limit:
		var dir := forward.rotated(UP,i*TAU/limit)
		var from := a+UP*0.105+dir*0.39
		if not sees(a+UP*0.105,from):
			continue
		var d := (-dir+UP*(0.51+0.27*(i%3))).normalized()
		var shot := throw_body("nature",power,_chip_hit.bind(power,only),_chip_mesh,from,d,float(cfg.splinter_mps))
		if shot==null:
			continue
		shot.mat = "thorn"
		shot.kind = "point"
		shot.hits = shot.bounces+1
		shot.can_sever = false
		shot.g = 8.0
		shot.g_after = 0.0
		shot.drag = 0.0
		shot.radius = 0.024
		shot.size_m = 0.058
		shot.half = Vector3(0.019,0.019,0.043)
	bursts.append({"at":a,"born":age})
	note("splinters",thrown.size())
	cue("root_snap",a)


func _chip_mesh(_t: float,_speed: float) -> Array:
	var out := []
	for i in 4:
		out.append(VoxelShape.cube(Vector3.BACK*(i-1.5)*0.023,0.023+0.004*i,Pith if i==0 else Leaf.BARK[i],0.14))
	return out


func _chip_hit(piece: SolidPieces.Piece,hit: Dictionary,power: float,only: int) -> void:
	if retired or piece.caster!=source or not hit.get("first",false) or hit.get("curtain",false):
		return
	piece.state = SolidPieces.GONE
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if piece.ward_hit or hit.get("ward",false) or not valid(f) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return
	if only!=0 and f.get_instance_id()!=only:
		return
	if not f is Creature and hit.at.y>f.torso.global_position.y+0.06:
		return
	if warded(f,hit.dir,hit.at,"nature"):
		return
	if not f is Creature:
		for row: Array in f._armor_near(p,p.to_local(hit.at),0.054):
			if ClashSound.is_metal(row[0].mat) and not Fighter._cosmetic(row[0].id):
				note("deflected",p.part_name)
				return
	var j := minf(power,piece.mass_kg*float(hit.speed))
	var h := blow(f,p,hit.at,hit.dir,j,"nature","point")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"sap_chip",true)
	eats(h,float(cfg.stab_m))
	if not f is Creature:
		court.solid.after_strike(h,p,{"mat":"thorn","school":"nature","form":spec.form,"cast":cast_id,
			"caster":source,"owner_id":get_instance_id(),"kind":"point","size_m":0.058,"thick_m":0.032,
			"mass_kg":minf(piece.mass_kg,0.057),"cubes":_chip_mesh(0.0,0.0)})
	note("stab",p.part_name)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or discharged or school!="earth":
		return
	for q: Dictionary in races:
		for a: Vector3 in q.road:
			if at.distance_to(a)<r+0.22 and sees(at,a+UP*0.11):
				muted = true
				note("grounded",a)
				return
	for foot: Vector3 in posts:
		if at.distance_to(foot)<r+0.36:
			muted = true
	if not trap.is_empty() and at.distance_to(trap.at)<r+0.31:
		muted = true
	if muted:
		note("grounded",at)


func spark(at: Vector3,r: float) -> void:
	if retired or muted or discharged:
		return
	for foot: Vector3 in posts:
		if at.distance_to(foot+UP*0.57)<r+0.83 and sees(at,foot+UP*0.27):
			_split(foot,flat_aim(),0.79,0)
			return


func advance(dt: float) -> void:
	super(dt)
	bursts = bursts.filter(func(q):return age-float(q.born)<0.36)
	for p: SolidPieces.Piece in thrown:
		if p.caster==source and p.in_flight() and p.age>float(cfg.flight_s):
			p.state = SolidPieces.GONE


func moving() -> bool:
	return super() or not bursts.is_empty()


func release_all() -> void:
	super()
	bursts.clear()
	for p: SolidPieces.Piece in thrown:
		if p.caster==source and p.in_flight():
			p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in bursts:
		var u := clampf((age-float(q.born))/0.36,0.0,1.0)
		for i in 9:
			var axis := flat_aim().rotated(UP,i*TAU/9.0)
			var a: Vector3 = q.at+axis*0.172+UP*0.054
			var b := a+axis*(0.33*u)+UP*(0.21+0.42*sin(PI*u))
			Ink.line(out,a,b,0.054*(1.0-u)+0.011,Amber if i%2 else Pith,1.04)

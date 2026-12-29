extends "res://scripts/duel/pairs/bench_drive.gd"
## The straight sweep spends the binding. The pages have to reach a
## limb with a second, destructible hull before they can take a bite.
const Pet := preload("res://scripts/duel/pairs/sized_hunter.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
const RUST := Color("ba4f33")
const LEAF := Color("fffadf")
const SEAM := Color("602642")
const AQUA := Color("78faea")
var pets := []
var press: StaticBody3D
var binding := 0.0
var leaves := 0
var printed := 0


func release_look() -> Dictionary:
	return {"chunks":[RUST,LEAF,SEAM],"sparks":[AQUA,BRASS],"light":BRASS,"n":11}


func start() -> void:
	if spec.form=="raise" and not Slots.enough(self):
		note("full")
		return
	super()


func can_bite(f: Fighter,single := 0) -> bool:
	if retired or not is_instance_valid(f) or not f.alive or f==source or not home.can_hit(f) or DuelDodge.passing(f):
		return false
	var id := f.get_instance_id()
	if (single!=0 and single!=id) or blocked.has(id) or left_for(f)<0.14:
		return false
	return int(f.memory.get("summoner",-1))!=source.slot if f is Creature else not friend(f)


func diminish(pet: Pet) -> void:
	pet.retire("shrunk")


func _print(at: Vector3,d: Vector3,who := 0) -> bool:
	if pets.size()>=int(cfg.leaf_n) or not at.is_finite() or not Slots.enough(self):
		return false
	var foot := ground(at+UP*0.09)
	if not foot.is_finite() or not sees(at+UP*0.12,foot+UP*0.21):
		return false
	var pet := Pet.new()
	if not pet.unfold(self,foot,d,float(cfg.pet_s),who,true,float(cfg.hp)):
		pet.free()
		return false
	pet.fit(0.78)
	pet.set_meta(&"folded_at",age)
	printed += 1
	note("printed",printed)
	cue("blade_air",foot)
	return true


func _bite(pet: Pet,q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var a := pet.global_position+pet.hull.position
	if not can_bite(f,pet.prey) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f or not pet.clear_line(a,q.at):
		return
	var d := a.direction_to(q.at)
	if d.is_zero_approx():
		d = pet.face
	if warded(f,d,q.at,"beasts"):
		pet.retire("repelled")
		return
	var momentum := float(cfg.step_mps)*pet.mass_kg
	var j := minf(budget*float(cfg.bite_k)*Tuning.f("combo.payload_share"),momentum*0.39)
	var h := blow(f,p,q.at,d,j*(0.53 if p==f.head else 1.0),"beasts","cut")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power,0.41,1.56)))
	var n := d.slide(UP).normalized()
	if n.is_zero_approx():
		n = pet.face
	var v := clampf(momentum*0.056,0.42,float(cfg.shove_mps))
	pay_off(f,n,v/maxf(0.1,Tuning.f("knockback.gain_hit")),_flash(),"beasts")
	note("bite",p)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	_break(q.at,n)
	pet.retire("spent")


func _break(at: Vector3,way: Vector3) -> void:
	splash(at,way,10,2.36,0.066,[LEAF,SEAM,RUST],0.42)
	cue("vine_snap",at)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if not can_bite(f):
		return
	if spec.form=="imbue":
		if coat<=0.0 and not backs.is_empty() and not warded(f,d,at,"animation"):
			_print(at,d,f.get_instance_id())
		return
	if spec.form=="wall" and leaves<=0:
		return
	super(f,p,at,d,k)


func on_arrival(f: Fighter,_p: VoxelPart,at: Vector3,d: Vector3,_k: float) -> void:
	if spec.form=="wall":
		leaves -= 1
	var who := f.get_instance_id()
	if not _print(at,d,who):
		var toward := d.slide(UP).normalized()
		var lip := at-toward*0.47
		if sees(at,lip):
			_print(lip,d,who)


func burst() -> void:
	var foot := feet_point()+flat_aim()*0.72
	if sees(ev.tip,foot+UP*0.31):
		_print(foot,flat_aim())
	_break(foot,flat_aim())


func nova() -> void:
	var foot := feet_point()
	var books := 1
	for page: Dictionary in prop.get("pages",[]):
		if Stock.take(page):
			books += 1
			_break(page.at,UP)
	prop.erase("pages")
	note("volumes",books)
	for i: int in mini(books,int(cfg.leaf_n)):
		var side := (0.0 if books==1 else (1.0 if i else -1.0))
		var at := foot+flat_aim().cross(UP)*side*0.78+flat_aim()*0.69
		if sees(ev.tip,at+UP*0.26):
			_print(at,flat_aim())
	_break(foot+UP*0.39,UP)


func wall() -> void:
	super()
	if is_instance_valid(gate):
		leaves = int(cfg.shelf_n)


func raise() -> void:
	super()
	if not base.is_finite():
		return
	# Do not spawn a collider inside the target or on the far side
	# of cover. The stand consumes the parent Post's one slot.
	var box := BoxShape3D.new()
	box.size = Vector3(0.61,0.69,0.38)
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = MASK|VoxelPart.LAYER_BODY
	query.shape = box
	var point := Vector3.INF
	for gap: float in [0.0,0.68,1.16,1.61]:
		var foot := ground(base-flat_aim()*gap+UP*0.09)
		if not foot.is_finite() or absf(foot.y-base.y)>0.22 or not sees(ev.tip,foot+UP*0.41):
			continue
		query.transform = Transform3D(Basis.IDENTITY,foot+UP*0.391)
		if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			point = foot
			break
	if not point.is_finite():
		base = Vector3.INF
		_free_post()
		note("occupied")
		return
	base = point
	press = StaticBody3D.new()
	press.collision_layer = VoxelPart.LAYER_WORLD
	press.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = box
	press.add_child(collider)
	court.add_child(press)
	press.global_position = point+UP*0.391
	court.solid.contacted.connect(_contact_book)
	binding = float(cfg.book_hp)*float(prop.k)
	_next = age+float(Tuning.value("combo.animation").charge_interval)
	note("open",point)


func _repeat() -> void:
	if not is_instance_valid(press) or age<_next or not Slots.enough(self):
		return
	var d := flat_aim()
	var side := d.cross(UP)
	for way: Vector3 in [d,side,-side,-d]:
		var a := base+way*0.74
		var check := PhysicsRayQueryParameters3D.create(base+UP*0.32,a+UP*0.32,MASK,[press.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(check).is_empty() and _print(a,way):
			_next = age+float(Tuning.value("combo.animation").charge_interval)
			return
	_next = age+0.21


func _contact_book(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not is_instance_valid(press) or hit.get("collider")!=press or not hit.get("first",false) or p.ward_hit or p.cast==cast_id:
		return
	if p.school=="necromancy":
		note("seized",press.global_position)
		retire()
		return
	binding -= maxf(float(hit.get("J",0.0)),p.mass_kg*float(hit.get("speed",0.0)))
	if binding<=0.0 or p.school in ["fire","blades"]:
		_close("burned" if p.school=="fire" else "torn")


func _free_post() -> void:
	if is_instance_valid(press):
		press.collision_layer = 0
		press.queue_free()
	press = null
	super()


func _close(reason: String) -> void:
	if is_instance_valid(press):
		note(reason,press.global_position)
		_break(press.global_position,UP)
	base = Vector3.INF
	_free_post()


func flame(at: Vector3,r: float) -> void:
	if is_instance_valid(press) and at.distance_to(press.global_position)<=r+0.39:
		_close("burned")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	if is_instance_valid(press) and Geometry3D.get_closest_point_to_segment(press.global_position,a,b).distance_to(press.global_position)<=r+0.39:
		_close("torn")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="psychic":
		for pet: Pet in pets.duplicate():
			if is_instance_valid(pet) and at.distance_to(pet.global_position+pet.hull.position)<=r+0.19:
				pet.retire("scared")


func ongoing() -> bool:
	return not pets.is_empty()


func finish_extra() -> void:
	for pet: Pet in pets.duplicate():
		if is_instance_valid(pet):
			pet.retire()


func tick_extra(dt: float) -> void:
	if retired or not is_instance_valid(source) or not source.alive:
		retire()
		return
	for pet: Pet in pets.duplicate():
		if not is_instance_valid(pet):
			pets.erase(pet)
			continue
		if age>=pet.until:
			pet.retire("expired")
			continue
		if age<pet.ready_at:
			continue
		var radius := float(cfg.seek_m)
		if spec.form=="burst":
			radius = float(cfg.burst_m)
		elif spec.form=="nova":
			radius = float(cfg.nova_m)
		elif spec.form=="raise":
			radius = float(cfg.raise_m)
		var q := pet.choose(radius,false)
		if q.is_empty():
			continue
		if spec.form=="burst" and flat_aim().dot((q.at-pet.origin).slide(UP).normalized())<cos(deg_to_rad(float(cfg.burst_deg))):
			continue
		if q.gap<=float(cfg.bite_m):
			_bite(pet,q)
		else:
			pet.walk(q.at,dt,float(cfg.step_mps))


func _folio(out: Array,a: Vector3,s: Vector3,k: float,opened: float) -> void:
	var d := s.cross(UP)
	Etch.line(out,a-d*0.21*k,a+d*0.23*k,0.067*k,BRASS)
	for sign_: int in [-1,1]:
		var edge := (s*sign_*sin(opened)+UP*cos(opened))*k
		for j in range(-2,3):
			var p := a+d*j*0.077*k
			Etch.line(out,p,p+edge*0.329,0.087*k,RUST if sign_>0 else SEAM)
			Etch.line(out,p+UP*0.054*k,p+edge*0.29+UP*0.062*k,0.071*k,LEAF)
			if j%2:
				Etch.line(out,p+edge*0.081+UP*0.104*k,p+edge*0.246+UP*0.104*k,0.031*k,SEAM)
		out.append(VoxelShape.cube(a+edge*0.297,0.096*k,AQUA,1.3))


func _figurine(t: float,_speed: float,_state: Dictionary) -> Array:
	var out := []
	_folio(out,Vector3.ZERO,Vector3.RIGHT,0.86,0.31 if rest else 0.58+sin(t*24.0)*0.42)
	return out


func _jackal(out: Array,pet: Pet,t: float) -> void:
	var a := pet.global_position+pet.hull.position
	var d := pet.face
	var s := d.cross(UP)
	var open := 1.0 if rest else smoothstep(0.0,0.16,age-float(pet.get_meta(&"folded_at")))
	var head := a+d*0.14+UP*open*0.081
	Etch.line(out,a-d*0.151,head,0.166,RUST)
	Etch.line(out,head,head+d*0.157,0.098,LEAF)
	Etch.line(out,a-d*0.12,a-d*0.26+UP*open*0.184,0.077,SEAM)
	for sign_: int in [-1,1]:
		var ear := head+s*sign_*0.067
		Etch.line(out,ear,ear+UP*open*0.148-d*0.068,0.078,RUST)
		out.append(VoxelShape.cube(ear+d*0.057,0.053,AQUA,1.56))
		for j: int in [-1,1]:
			var joint := a+s*sign_*0.084+d*j*0.11
			var step := sign_*j*sin(t*17.0)*0.061
			Etch.line(out,joint,joint-UP*(0.119+open*0.061)+d*step,0.069,LEAF)


func paint(out: Array) -> void:
	if retired or prop.is_empty():
		return
	var t := 0.0 if rest else age
	var s := flat_aim().cross(UP)
	if held>=0.0 and not strand.is_empty():
		# A line of loose pages follows the actual cap of the paid strand.
		for j: int in 9:
			var edge: Vector3 = strand.from.lerp(strand.to,j/9.0)
			var tip: Vector3 = strand.from.lerp(strand.to,(j+1)/9.0)
			Etch.line(out,edge,tip,0.089,LEAF,1.06)
			var turn := fposmod(t*2.4+j*0.37,1.0)
			var point := edge.lerp(tip,turn)
			var fold := s*(0.122 if j%2 else -0.122)+UP*(0.068+0.083*sin(turn*PI))
			Etch.line(out,point,point+fold,0.068,AQUA,0.91)
	if not wake.is_empty():
		_folio(out,wake.from,s,0.81,0.18)
	if coat>0.0 and is_instance_valid(source):
		_folio(out,source.torso.global_position-s*0.39-UP*0.21,s,0.78,0.28)
	if not trap.is_empty():
		_folio(out,trap.at+UP*0.054,s,1.18,0.16)
		for j in 4:
			var a: Vector3 = trap.at+s.rotated(UP,j*PI/2.0)*0.58
			Etch.line(out,a,a+UP*0.22+s*0.09,0.07,BRASS)
	if is_instance_valid(gate):
		var at := gate.global_position
		var width := float(cfg.wall_half_m)
		var top := at+UP*float(cfg.wall_height_m)
		for j in 3:
			var left := at+UP*(j+1)*0.34-s*width
			Etch.line(out,left,left+s*width*2,0.164,OAK)
		for j in range(-2,3):
			Etch.line(out,at+s*j*width*0.49,top+s*j*width*0.49,0.15,SEAM)
		for j: int in leaves:
			_folio(out,top+s*(j-1)*0.82,s,0.88,0.44)
	if is_instance_valid(press):
		var upper := base+UP*0.54
		Etch.line(out,base,upper,0.18,OAK)
		Etch.line(out,base-s*0.31+UP*0.061,base+s*0.31+UP*0.061,0.14,BRASS)
		_folio(out,upper,s,1.37,1.15+0.103*sin(t*6.8))
		for j in 3:
			var point := upper+UP*(0.31+j*0.093)+s*0.19*sin(t*6.0+j)
			out.append(VoxelShape.cube(point,0.056,AQUA,1.37))
	for pet: Pet in pets:
		if is_instance_valid(pet):
			_jackal(out,pet,t)
	for q: Dictionary in plumes:
		_folio(out,q.at,s,1.0-smoothstep(0.14,0.51,age-float(q.born))*0.94,1.43)

extends "res://scripts/duel/pairs/clutter_walker.gd"
## A burning runner and a one-leap guard share stock and slot rules.
## Neither has a steering hand or a pin.
const EMBER := Color("ff7138")
const ASH := Color("4b3241")
const STONE := Color("9a9bab")
const MARBLE := Color("ede9d8")
var fuel := false
var soaked := false
var start_mass := 0.0
var pace := 1.0
var scale_hp := 0.0
var ash_at := INF
var jump_at := INF
var settle := false
var lock := Vector3.INF
var home_axis := Vector3.FORWARD
var charred := 0


func assemble(c: Node3D,item: Dictionary,spot: Vector3,way: Vector3,only: int) -> void:
	super(c,item,spot,way,only)
	home_axis = axis
	hp = float(c.cfg.health)*Tuning.f("combo.payload_share")
	scale_hp = hp
	start_mass = kg
	fuel = c.fiery and item.kind in ["wood","paper","straw"]
	if fuel:
		ash_at = ready_at+float(c.cfg.char_s)
	if not c.fiery:
		var col := get_child(0) as CollisionShape3D
		var box := col.shape as BoxShape3D
		box.size = Vector3(0.61,1.23,0.58)
		col.position.y = 0.21


func soak() -> void:
	if not fuel or soaked or dead:
		return
	soaked = true
	pace = 0.74
	ash_at = INF
	pair.note("soaked",origin_id)
	pair.cue("bubble_pop",global_position)


func _hit(p: SolidPieces.Piece,contact: Dictionary) -> void:
	if dead or pair.retired or contact.get("collider")!=self or p.ward_hit or not contact.get("first",false) or p.cast==pair.cast_id:
		return
	if pair.fiery and p.school=="necromancy":
		pair.note("unmade",origin_id)
		retire()
		return
	if p.school=="water" and fuel:
		soak()
		return
	super(p,contact)


func _burn() -> void:
	if pair.age<ash_at or soaked or not fuel:
		return
	ash_at += float(pair.cfg.char_s)
	charred += 1
	var lost := start_mass*float(pair.cfg.burn_kg)
	kg = maxf(0.0,kg-lost)
	items[0].kg = kg
	hp -= scale_hp*float(pair.cfg.burn_kg)
	if hp<=0.0 or kg<=start_mass*0.08:
		pair.note("ash",origin_id)
		items.clear()
		retire()
		return
	pace = minf(Tuning.f("combo.fire_animation.max_speed_mult"),start_mass/kg)
	weight = maxf(0.12,float(items[0].k)*kg/start_mass)
	pair.note("charred",charred)
	pair.note("pace",pace)
	pair.splash(global_position+UP*0.37,UP,4,0.94,0.052,[EMBER,GOLD],0.79)


func _watch() -> void:
	var best := float(pair.cfg.seek_m)
	var chosen: Fighter
	for f: Fighter in People.bodies():
		if not _enemy(f):
			continue
		var to := (f.torso.global_position-global_position).slide(UP)
		if to.length()>=best or home_axis.dot(to.normalized())<0.04 or not _clear(f.torso.global_position):
			continue
		chosen = f
		best = to.length()
	if chosen==null:
		return
	var d := (chosen.torso.global_position-global_position).slide(UP).normalized()
	var cap := deg_to_rad(float(pair.cfg.turn_dps))*get_physics_process_delta_time()
	axis = axis.rotated(UP,clampf(axis.signed_angle_to(d,UP),-cap,cap)).normalized()
	side = axis.cross(UP)
	if best>Tuning.f("combo.gargoyle.pounce_m") or axis.dot(d)<0.79:
		return
	foe = chosen
	lock = global_position+d*best
	jump_at = pair.age+float(pair.cfg.pause_s)
	pair.note("crouch",lock)
	pair.cue("rock_knock",global_position)


func seize(who: Fighter) -> void:
	var before := pilot
	super(who)
	if not dead and pilot!=before and not settle:
		home_axis = (before.torso.global_position-global_position).slide(UP).normalized()
		lock = Vector3.INF
		jump_at = INF


func _engage() -> bool:
	for f: Fighter in People.bodies():
		if not _enemy(f) or pair.blocked.has(f.get_instance_id()) or pair.left_for(f)<0.09:
			continue
		var part: VoxelPart = pair.brushes(f,global_position,reach)
		if part==null or part.fighter!=f or part.severed or part.missing or not _clear(part.global_position):
			continue
		if pair.warded(f,axis,part.global_position,"fire"):
			retire()
			return true
		if pair.smash(self,f,part):
			next_at = pair.age+float(Tuning.value("combo.animation").charge_interval)
			return true
	return false


func _land() -> void:
	settle = true
	var ray := PhysicsRayQueryParameters3D.create(global_position+UP*0.25,global_position-UP*1.74,MASK,[get_rid()])
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not floor_hit.is_empty() and floor_hit.normal.y>0.6:
		move_and_collide(UP*(float(floor_hit.position.y)+0.49-global_position.y))
	pair.note("stood",global_position)
	pair.splash(global_position,UP,12,1.24,0.076,[STONE,ASH],0.24)


func _leap() -> void:
	if pair.age<jump_at:
		return
	var t := clampf((pair.age-jump_at)/float(pair.cfg.leap_s),0.0,1.0)
	var at := watch.lerp(lock,t)+UP*sin(PI*t)*0.59
	var col := move_and_collide(at-global_position)
	for f: Fighter in People.bodies():
		if not _enemy(f) or pair.left_for(f)<0.09:
			continue
		var p: VoxelPart = pair.brushes(f,global_position,0.49)
		if p==null or p.fighter!=f or p.severed or p.missing or not _clear(p.global_position):
			continue
		if not pair.warded(f,axis,p.global_position,"earth"):
			pair.smash(self,f,p)
			pair.note("pounced",f.get_instance_id())
		_land()
		return
	if col!=null or t>=1.0:
		_land()


func step(dt: float) -> void:
	if dead:
		return
	if not is_instance_valid(pair) or pair.retired or not is_instance_valid(pilot) or not pilot.alive or pair.age>=finish_at or pair.age>=unbind_at:
		retire()
		return
	if pair.age<ready_at:
		return
	if pair.fiery:
		_burn()
		if not dead:
			super(dt*pace)
		return
	if settle:
		return
	if not lock.is_finite():
		_watch()
	else:
		_leap()


func paint(out: Array,t: float) -> void:
	if dead:
		return
	var at := global_position
	var stone: bool = not pair.fiery or material in ["stone","marble","clay"]
	var tint := STONE if stone else OAK
	var rising := smoothstep(ready_at-float(pair.cfg.launch_s),ready_at,pair.age)
	at.y -= (1.0-rising)*0.21
	if not pair.fiery and lock.is_finite() and pair.age<jump_at:
		at.y -= 0.11
	if pair.fiery and not stone:
		var ratio := 1.0-float(charred)/13.0
		for i in range(-2,3):
			for j in range(-1,2):
				if charred>0 and posmod(7*i+3*j,15)<charred:
					continue
				var p := at+side*i*0.115+axis*j*0.124
				out.append(VoxelShape.cube(p,0.143,tint.lerp(ASH,1.0-ratio),0.0))
				if j==-1:
					Ink.line(out,p,p+UP*(0.13+0.39*ratio),0.079,tint)
				if j!=0 and absi(i)==2:
					var toe := p-UP*0.311+axis*0.12*sin(stride+i+j)
					Ink.line(out,p,toe,0.086,ASH)
					out.append(VoxelShape.cube(toe,0.124,COPPER,0.56))
		if fuel and not soaked:
			for i in 9:
				var u := fposmod(t*(1.68+pace*0.17)+0.31*i,1.0)
				var p := at+axis*sin(i)*0.189+side*cos(i*1.91)*0.26+UP*u*0.61
				Ink.line(out,p,p+UP*(0.176-0.14*u)-axis*u*0.14,0.066,EMBER if i%2 else GOLD,1.24)
		elif soaked:
			for i in 5:
				var p := at+side*(i-2)*0.113
				out.append(VoxelShape.cube(p-UP*fposmod(t+i*0.18,0.29),0.057,Color("77deff"),0.87))
	else:
		for j in 4:
			var across := 0.57 if j==0 else 0.42
			out.append(VoxelShape.cube(at+UP*(j*0.227-0.22),across,STONE if j%2 else MARBLE,0.0))
		for sign_: float in [-1.0,1.0]:
			var start := at+UP*0.31+side*sign_*0.18
			var top := start+UP*0.39+side*sign_*0.27-axis*0.19
			Ink.line(out,start,top,0.21,STONE)
			for j in 3:
				Ink.line(out,top-UP*j*0.086,start-UP*(0.22+j*0.11),0.095,MARBLE)
		if not settle and lock.is_finite() and pair.age<jump_at:
			for i in 6:
				var d := axis.rotated(UP,i*TAU/6.0)
				Ink.line(out,lock-UP*0.37+d*0.28,lock-UP*0.37+d*0.41,0.051,GOLD)
	var eyes := at+UP*(0.51 if stone else 0.22)
	for sign_: float in [-1.0,1.0]:
		out.append(VoxelShape.cube(eyes+side*sign_*0.093+axis*0.22,0.081,GOLD if not soaked else MOSS,1.29))

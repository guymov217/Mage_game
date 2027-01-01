extends "res://scripts/duel/pairs/woken_club.gd"
## One registered physical body for the whole pile. Its controller may
## change on a real necromantic contact, but it never gets a new budget.
const Supply := preload("res://scripts/duel/pairs/clutter_stock.gd")
const Palm := preload("res://scripts/duel/pairs/weight_hand.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const People := preload("res://scripts/duel/pairs/growth.gd")
var items := []
var pilot: Fighter
var restrict_id := 0
var reach := 0.0
var watch := Vector3.INF
var pressed: Fighter
var pressed_at := INF
var next_at := 0.0
var pulses := 0
var last_goal := Vector3.INF
var jammed := 0.0
var seen_hits := {}
var unbind_at := INF


func assemble(c: Node3D,item: Dictionary,spot: Vector3,way: Vector3,only: int) -> void:
	wake(c,item,spot)
	pilot = c.source
	for p: VoxelPart in pilot.parts:
		if is_instance_valid(p):
			add_collision_exception_with(p)
	restrict_id = only
	axis = way
	side = axis.cross(UP)
	loose = true
	ready_at = c.age+float(c.cfg.launch_s)
	finish_at = c.age+float(c.cfg.life_s)
	watch = spot
	pack(item)


func pack(item: Dictionary) -> void:
	item.born = pair.age
	items.append(item)
	_resize()
	pair.note("stock",items.size())


func _resize() -> void:
	kg = 0.0
	for item: Dictionary in items:
		kg += float(item.kg)
	weight = clampf(sqrt(kg/float(Tuning.value("combo.animation").weight_kg)),0.26,1.0)
	if pair.pile:
		weight = minf(1.0,weight*0.56+0.115*items.size())
	reach = float(pair.cfg.tool_m)*(0.62+0.4*weight)+0.057*items.size()
	size_m = 0.65+0.39*weight
	var col := get_child(0) as CollisionShape3D
	if col!=null:
		var box := col.shape as BoxShape3D
		var scale_x := 0.44*size_m
		if pair.spec.form=="wall":
			scale_x += 0.63
		box.size = Vector3(scale_x,0.48*size_m+0.057*items.size(),0.36*size_m)


func _shed_one() -> void:
	if items.is_empty():
		return
	var q: Dictionary = items.pop_back()
	Supply.shed(pair,global_position+UP*0.15,side if items.size()%2 else -side,q)
	_resize()
	pair.note("shed_piece",q.id)


func seize(who: Fighter) -> void:
	if dead or not is_instance_valid(who) or not who.alive or who==pilot or not pair.court.is_ancestor_of(who):
		return
	var count := 0
	for child: Node in pair.court.get_children():
		if not child.is_queued_for_deletion() and child.get_meta(&"raised_by",0)==who.get_instance_id():
			count += 1
	if count>=Tuning.i("duel.max_summons"):
		retire()
		return
	pressed = null
	var old := pilot
	for p: VoxelPart in old.parts:
		if is_instance_valid(p):
			remove_collision_exception_with(p)
	pilot = who
	for p: VoxelPart in pilot.parts:
		if is_instance_valid(p):
			add_collision_exception_with(p)
	unbind_at = INF
	restrict_id = 0
	foe = old
	set_meta(&"raised_by",pilot.get_instance_id())
	next_at = pair.age+0.13
	pair.note("seized",pilot.get_instance_id())
	pair.cue("hand_close",global_position)


func _hit(p: SolidPieces.Piece,contact: Dictionary) -> void:
	if dead or pair.retired or contact.get("collider")!=self or p.ward_hit or not contact.get("first",false) or p.cast==pair.cast_id:
		return
	if seen_hits.has(p.id):
		return
	seen_hits[p.id] = true
	if p.school=="necromancy":
		seize(p.caster)
		return
	var j := maxf(float(contact.get("J",0.0)),p.mass_kg*float(contact.get("speed",0.0)))
	if pair.pile:
		for i: int in mini(items.size(),maxi(1,floori(j/float(pair.cfg.tool_hp)))):
			_shed_one()
		if items.size()<Tuning.i("combo.tk_anim.min_pieces"):
			pair.note("collapsed",origin_id)
			retire()
	else:
		hp -= j
		if hp<=0.0:
			retire()


func _enemy(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or f==pilot or not pair.home.can_hit(f) or not is_instance_valid(f.torso) or DuelDodge.passing(f):
		return false
	if restrict_id!=0 and restrict_id!=f.get_instance_id():
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=pilot.slot
	return not SpellHits.teammate(pilot.slot,f)


func _nearest() -> Fighter:
	var best := float(pair.cfg.seek_m)
	var chosen: Fighter
	for f: Fighter in People.bodies():
		if not _enemy(f):
			continue
		var distance := f.torso.global_position.distance_to(global_position)
		if distance<best:
			best = distance
			chosen = f
	return chosen


func _steer(mark: Vector3,dt: float) -> void:
	var target_dir := (mark-global_position).slide(UP).normalized()
	if target_dir.is_zero_approx():
		return
	if not pair.pile and not _clear(global_position+target_dir*1.27):
		for turn: float in [0.69,-0.69,1.23,-1.23]:
			var test := target_dir.rotated(UP,turn)
			if _clear(global_position+test*1.31):
				target_dir = test
				break
	var cap := deg_to_rad(float(pair.cfg.seek_turn) if pair.pile else Tuning.f("combo.steered_prop.turn_dps"))*dt
	var angle := clampf(axis.signed_angle_to(target_dir,UP),-cap,cap)
	axis = axis.rotated(UP,angle).normalized()
	side = axis.cross(UP)
	if absf(angle)>0.0005:
		pair.note("steered",angle)


func _engage() -> bool:
	for f: Fighter in People.bodies():
		if not _enemy(f) or pair.blocked.has(f.get_instance_id()) or pair.left_for(f)<=0.09:
			continue
		var p: VoxelPart = pair.brushes(f,global_position,reach)
		if p==null or p.fighter!=f or p.severed or p.missing or not _clear(p.global_position):
			continue
		if pair.warded(f,axis,p.global_position,"animation"):
			retire()
			return true
		if not pair.smash(self,f,p):
			continue
		pulses += 1
		var tune: Dictionary = Tuning.value("combo.animation")
		next_at = pair.age+float(tune.charge_interval)
		if not pair.pile and pair.try_pin(self,f):
			return true
		if pair.spec.form not in ["wall","raise","beam"] and not pair.pile:
			retire()
		elif pair.pile and pair.spec.form in ["imbue","burst"]:
			retire()
		return true
	return false


func unpin() -> void:
	if pressed!=null:
		pressed = null
		pair.note("released",origin_id)
		if pair.spec.form not in ["wall","raise","beam"]:
			retire()


func step(dt: float) -> void:
	if dead:
		return
	if not is_instance_valid(pair) or pair.retired or not is_instance_valid(pilot) or not pilot.alive or pair.age>=finish_at:
		retire()
		return
	if pair.age>=unbind_at:
		pair.note("unbound",origin_id)
		retire()
		return
	if pair.age<ready_at:
		return
	if pressed!=null:
		if not _enemy(pressed) or pair.age>=pressed_at or not _clear(pressed.torso.global_position) or pair.brushes(pressed,global_position,float(pair.cfg.grip_m))==null:
			unpin()
		elif pressed is Creature:
			pressed.stagger = maxf(pressed.stagger,dt*2.0)
		else:
			pressed.slow(dt*2.1,0.0)
		return
	if pair.age<next_at:
		return
	foe = _nearest()
	if not is_instance_valid(foe) or _engage():
		return
	var mark := foe.torso.global_position
	var speed := float(pair.cfg.walk_mps)
	if pair.pile:
		speed *= 1.03-0.16*weight
		if pair.spec.form=="raise" and mark.distance_to(watch)>float(pair.cfg.guard_m):
			mark = watch
		if pair.spec.form=="wall":
			var across: Vector3 = pair.flat_aim().cross(UP)
			mark = watch+across*clampf(across.dot(mark-watch),-1.61,1.61)
			speed = float(pair.cfg.wall_speed)
	elif pair.spec.form=="raise" and pair.ev.aim_fn.is_valid() and pilot==pair.source:
		mark = pair.ev.aim_fn.call()
	if not mark.is_finite() or (mark-global_position).slide(UP).length()<0.067:
		return
	last_goal = mark
	_steer(mark,dt)
	var next := global_position+axis*speed*dt
	var soil := PhysicsRayQueryParameters3D.create(next+UP*0.38,next-UP*2.44,MASK,[get_rid()])   # (as deep as WokenClub looks: it may step off a table)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(soil)
	if floor_hit.is_empty() or floor_hit.normal.y<0.55:
		retire()
		return
	next.y = move_toward(global_position.y,float(floor_hit.position.y)+0.42+0.047*absf(sin(stride)),dt*4.0)
	var before := global_position
	# It feels its way along what it meets, and over what is lower than it. Head on it stood against a column's corner, or sat on
	# the alarm bell with its feet pushed into it, until it gave up.
	var bump := move_and_collide(next-before)
	for again in 2:
		if bump==null:
			break
		var on := bump.get_remainder().slide(bump.get_normal())
		if on.length()<0.0005:
			break
		bump = move_and_collide(on)
	var step_m := before.distance_to(global_position)
	stride += step_m*6.31
	jammed = jammed+dt if step_m<0.006 else 0.0
	if not _engage() and jammed>0.48:
		retire()


func retire() -> void:
	if dead:
		return
	if is_inside_tree() and is_instance_valid(pair) and not pair.is_queued_for_deletion() and pair.is_inside_tree():
		while not items.is_empty():
			_shed_one()
	pressed = null
	super()


func paint(out: Array,t: float) -> void:
	if dead:
		return
	var at := global_position
	for i: int in items.size():
		var item: Dictionary = items[i]
		var u := smoothstep(0.0,float(pair.cfg.launch_s),pair.age-float(item.born))
		var core := at+UP*(i*0.104)+side*sin(1.8*i+t*4.1)*0.062
		var p: Vector3 = item.at.lerp(core,u)+UP*(0.24*sin(u*PI))
		var tint := STEEL if item.kind in ["stone","iron","metal"] else OAK
		for j in range(-2,3):
			Ink.line(out,p+side*j*0.095-axis*0.134,p+side*j*0.095+axis*0.13,0.095,tint if j%2 else COPPER)
		for sign_: float in [-1.0,1.0]:
			var elbow := p+side*sign_*0.22
			var toe := elbow-UP*(0.23+0.045*sin(stride+sign_))+axis*0.067*sign_
			Ink.line(out,elbow,toe,0.074,tint)
			out.append(VoxelShape.cube(toe,0.1,MOSS,0.7))
	var face := at+UP*(0.047+0.104*items.size())
	for sign_: float in [-1.0,1.0]:
		out.append(VoxelShape.cube(face+axis*0.14+side*sign_*0.086,0.077,JAM,0.41))
		out.append(VoxelShape.cube(face+axis*0.18+side*sign_*0.086,0.043,GOLD,1.11))
	Palm.palm(out,at-axis*0.21+UP*0.27,axis,0.36,0.83)
	if is_instance_valid(pressed):
		Ink.line(out,at,pressed.torso.global_position,0.079,Palm.LILAC)

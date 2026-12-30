extends "res://scripts/duel/pairs/pair_forms.gd"
## The first school keeps most of the paid budget. Each surviving prop
## owns a separate clock, but they share this smaller balance per victim.
const Cards := preload("res://scripts/duel/pairs/prop_draw_lots.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Timber := preload("res://scripts/duel/pairs/iron_stock.gd")
const Walker := preload("res://scripts/duel/pairs/tumbling_chair.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
const PINK := Color("f15bac")
var pile := false
var clocks := {}
var sealed := {}
var puppets := []
var choice := ""
var pending := false
var parent_order: Node
var owner_id := 0
var quiet := false


func bind(o: Node) -> void:
	parent_order = o
	choice = o.choice
	owner_id = source.get_instance_id()
	quiet = o.quiet
	start()


func _ours(b: Node3D) -> bool:
	return is_instance_valid(b) and b.is_inside_tree() and not b.is_queued_for_deletion() and court.is_ancestor_of(b) and b.get_meta(&"raised_by",0)==owner_id and (not ("pilot" in b) or b.pilot==source) and not ("dead" in b and b.dead)


func _roll(q: Dictionary) -> void:
	# These are changes of an existing piece. No fresh debt, creature,
	# bonus purchase or second prop is permitted here.
	var order: Dictionary = parent_order.ticket
	var options := Cards.pool(home.table(),spec.form,true,int(order.stock),true,false,false)
	options.erase(q.school)
	if options.is_empty():
		q.switch_at = INF
		return
	var card := Cards.draw(options,cfg,cast_id,home.room.seed_of(),true,10*int(q.slot)+int(q.beat)+1)
	q.next = card.id
	q.hint = card.hint
	q.told = false


func track(b: Node3D) -> void:
	if retired or not _ours(b) or sealed.has(b.get_instance_id()):
		return
	var id := b.get_instance_id()
	var when := age+Tuning.f("combo.chaos.anim_reroll_s")+float(sealed.size())*0.14
	var q := {"b":b,"slot":sealed.size(),"school":choice,"beat":0,"switch_at":when,"spent":false,"told":false,"next":"","hint":""}
	clocks[id] = q
	sealed[id] = true
	_roll(q)
	note("turning",id)
	note("initial",choice)


func release_clock(b: Node3D) -> void:
	if is_instance_valid(b):
		clocks.erase(b.get_instance_id())
		note("fixed_prop",b.get_instance_id())


func _wake() -> void:
	pending = false
	if not clocks.is_empty() or not sealed.is_empty() or not Slots.enough(self):
		return
	var row := Timber.wood(court,source.torso.global_position)
	if row.is_empty():
		return
	var item: Dictionary = row[0]
	var b := Walker.new()
	var ignore: Array[RID] = [item.body.get_rid()]
	var spot := b.fit(self,item.at,ignore)
	if not spot.is_finite() or not Stock.take(item):
		b.free()
		return
	b.assemble(self,item,spot,flat_aim(),0)
	puppets.append(b)
	track(b)
	note("spare",b.origin_id)


func _target(b: Node3D) -> void:
	for f: Fighter in others():
		if not Garden.opponent(self,f) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
			continue
		var p := brushes(f,b.global_position,float(cfg.change_r))
		if p!=null and smash(b,f,p):
			break


func _axis(school: String,b: Node3D,f: Fighter) -> Vector3:
	var dir := b.global_position.direction_to(f.torso.global_position)
	if dir.is_zero_approx():
		dir = flat_aim()
	match school:
		"fire","levitation":
			return (dir.slide(UP)+UP*0.47).normalized()
		"gravity","ice","alchemy":
			return (dir.slide(UP)-UP*0.29).normalized()
		"space","time","shadow":
			return dir.rotated(UP,-0.93)
		"blood","nature","necromancy":
			return (-dir.slide(UP)+UP*0.12).normalized()
	return Die.axis(school,dir,true)


func smash(body: Node3D,f: Fighter,p: VoxelPart) -> bool:
	if retired or not is_instance_valid(body) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f or not is_instance_valid(source) or not source.alive:
		return false
	var q: Dictionary = clocks.get(body.get_instance_id(),{})
	var pilot: Fighter = body.pilot if "pilot" in body else source
	if not is_instance_valid(pilot) or not pilot.alive or not Garden.still_opposed(pilot,f) or not home.can_hit(f) or DuelDodge.passing(f):
		return false
	if pilot==source and (q.is_empty() or q.spent or not _ours(body) or (q.beat==0 and body not in puppets)):
		return false
	var school := "animation" if q.is_empty() else String(q.school)
	var d := _axis(school,body,f)
	var from := body.global_position
	if body is CollisionObject3D:
		var test := PhysicsRayQueryParameters3D.create(from,p.global_position,MASK,[body.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(test).is_empty():
			return false
	elif not sees(from,p.global_position):
		return false
	if warded(f,d,p.global_position,school):
		if not q.is_empty():
			q.spent = true
		return false
	var j := minf(left_for(f),budget/float(cfg.change_n))
	if j<=0.055 or not is_instance_valid(HitQueue.current):
		return false
	var id := f.get_instance_id()
	var h := HitEvent.new()
	h.caster_id = pilot.slot
	h.school = school
	h.spell_name = spec.name
	h.kind = "blunt"
	h.point = p.global_position if f is Creature else _comes_in(p,p.global_position,d)
	h.normal = -d
	h.mass_kg = j/float(cfg.strike_mps)
	h.velocity = d*float(cfg.strike_mps)
	h.can_sever = false
	h.set_meta(&"pair","chaos+animation")
	h.set_meta(&"spinning_source",body.get_instance_id())
	Die.dress(h,school,spec.power*Tuning.f("combo.payload_share"))
	eats(h,float(cfg.bruise_m))
	_given[id] = float(_given.get(id,0.0))+j
	if not home.room.strike(self,f,h,j):
		HitQueue.current.push(h,f,p,j,h.point,cast_id,d)
	if not q.is_empty():
		q.spent = true
	struck[id] = true
	pay_off(f,d,float(cfg.dv_mps),Etch.pay(false),school)
	note("pressure",id)
	note("turn_hit",school)
	cue("rock_knock",p.global_position)
	return true


func try_pin(_body: Walker,_f: Fighter) -> bool:
	return true


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(parent_order) or parent_order.retired or not home.live() or not is_instance_valid(source) or not source.alive or age>=float(cfg.life_s):
		retire()
		return
	if pending:
		_wake()
	for id: int in clocks.keys():
		var q: Dictionary = clocks[id]
		if not is_instance_valid(q.b) or not _ours(q.b):
			clocks.erase(id)
			continue
		if age>=float(q.switch_at)-0.5 and not q.told:
			q.told = true
			note("forecast",q.hint)
			cue("hand_out",q.b.global_position)
		if age>=float(q.switch_at):
			q.school = q.next
			q.beat += 1
			q.spent = false
			q.switch_at = age+Tuning.f("combo.chaos.anim_reroll_s")
			note("shifted",q.school)
			_roll(q)
		if q.beat>0 and not q.spent:
			_target(q.b)
	for b: Variant in puppets.duplicate():
		if not is_instance_valid(b) or b.dead:
			puppets.erase(b)
		else:
			b.step(dt)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	for q: Dictionary in clocks.values().duplicate():
		if not is_instance_valid(q.b) or at.distance_to(q.b.global_position)>r+0.46:
			continue
		if school=="necromancy":
			release_clock(q.b)
			if q.b in puppets and q.b.pilot==source:
				q.b.unbind_at = minf(q.b.unbind_at,age+2.0*get_physics_process_delta_time())
		elif school=="time":
			note("rewound",at)
			retire()
			return
		elif (school=="water" and q.school=="fire") or (school=="fire" and q.school in ["ice","life","nature"]) or (school=="light" and q.school=="shadow") or (school=="gravity" and q.school in ["air","levitation"]):
			q.spent = true
			note("answered",q.school)


func busy() -> bool:
	return not retired and (pending or not clocks.is_empty() or not puppets.is_empty() or age<0.33 or (is_instance_valid(parent_order) and not parent_order._live_plays().is_empty()))


func retire() -> void:
	if retired:
		return
	for b: Variant in puppets:
		if is_instance_valid(b) and not b.dead:
			b.retire()
	puppets.clear()
	clocks.clear()
	super()


func _exit_tree() -> void:
	if not retired:
		retire()
	super()


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	var side := flat_aim().cross(UP)
	for b: Variant in puppets:
		if is_instance_valid(b) and not b.dead:
			b.paint(out,t)
	for q: Dictionary in clocks.values():
		if not is_instance_valid(q.b) or not _ours(q.b):
			continue
		var a: Vector3 = q.b.global_position+UP*0.58
		var tint := Die.color(q.school)
		var tip := Die.color(q.hint) if q.told else tint
		for j in 4:
			var u := t*2.67+j*1.57
			var end := a+side*cos(u)*0.183+UP*sin(u)*0.193
			Etch.line(out,a,end,0.063,tint,1.1)
			out.append(VoxelShape.cube(end,0.087,tip,1.29))
		if q.told:
			var peak := a+UP*0.31
			Etch.line(out,peak-side*0.17,peak,0.081,tip,1.38)
			Etch.line(out,peak+side*0.17,peak,0.081,tip,1.38)

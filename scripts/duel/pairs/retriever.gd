extends "res://scripts/duel/pairs/amber_pack.gd"
## The violet grip reels the paper collar, never the opponent's arm.
## Bite, tug and physical delivery are separate, interruptible steps.
const Recall := preload("res://scripts/duel/pairs/pick_claim.gd")
const Pin := preload("res://scripts/duel/pairs/wand_fastener.gd")
const Stock := preload("res://scripts/duel/pairs/rib_stock.gd")
const RUST := Color("a44e32")
const FUR := Color("dc8453")
const VIOLET := Color("c283fe")
var used_metal := {}
var bitten := {}
var tether := true
var tug := {}
var cargo := {}
var next_scan := 0.0
var seek := {}
var fringe := []


func start() -> void:
	court.solid.contacted.connect(_contact)
	super()


func release_look() -> Dictionary:
	return {"chunks":[PAPER,FUR,RUST],"sparks":[VIOLET],"light":VIOLET,"n":10}


func burst() -> void:
	var way := flat_aim()
	var limit := float(cfg.fan_m)
	var single := 0
	for f: Fighter in others():
		if not can_bite(f):
			continue
		var delta := (skin_at(f,start_at)-start_at).slide(UP)
		if delta.length()<limit and delta.normalized().dot(flat_aim())>0.52 and sees(ev.tip,skin_at(f,start_at)):
			limit = delta.length()
			single = f.get_instance_id()
			way = delta.normalized()
	var pet := introduce(start_at+way*0.69,way,float(cfg.pet_s),true)
	if pet!=null:
		pet.prey = single


func nova() -> void:
	introduce(start_at+flat_aim()*0.78,flat_aim(),float(cfg.pet_s))


func raise() -> void:
	introduce(start_at+flat_aim()*0.86,flat_aim(),INF)


func _contact(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("collider") not in pets or p.ward_hit or p.caster==source:
		return
	if p.school=="arcane":
		_snap()
	else:
		_drop()
		tug.clear()
		tether = false
		note("struck")


func _snap() -> void:
	tether = false
	tug.clear()
	seek.clear()
	_drop()
	note("unreeled")


func arcane(at: Vector3,r: float) -> void:
	if retired:
		return
	for pet: Pet in pets:
		var collar := pet.global_position+pet.hull.position
		var point := Geometry3D.get_closest_point_to_segment(at,ev.caster.tip(),collar)
		if point.distance_to(at)<r+0.17 and pet.clear_line(point,at):
			_snap()
			return


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if pets.is_empty():
		_drop()
		tug.clear()


func _held(f: Fighter) -> Dictionary:
	var w := Pin.wizard_of(self,f)
	if w==null:
		return {}
	var side := w.wand_side()
	var rod := w.held_wand()
	if not is_instance_valid(rod) or rod!=w._wand or rod.holder!=f or rod.freeze or f.fixed_hand[side] or w.hauled.has(side):
		return {}
	var hand: VoxelPart = f.arm[side].fore
	if not is_instance_valid(hand) or hand.missing or hand.severed or hand.freeze or hand.hanging:
		return {}
	return {"p":hand,"f":f,"w":rod,"side":side}


func _quarry(pet: Pet) -> Dictionary:
	var a := pet.global_position+pet.hull.position
	var best := float(cfg.seek_m)
	var choice := {}
	for f: Fighter in others():
		if not can_bite(f,pet.prey) or bitten.has(f.get_instance_id()):
			continue
		if spec.form=="wall":
			var offset := (f.torso.global_position-center).slide(UP)
			if absf(offset.dot(flat_aim()))>float(cfg.wall_m) or absf(offset.dot(across))>float(cfg.half_m)+0.94:
				continue
		if spec.form=="raise" and flat_gap(f,center)>float(cfg.guard_m):
			continue
		var item := _held(f)
		var p: VoxelPart = item.p if not item.is_empty() else brushes(f,a,best)
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		var point := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		var gap := a.distance_to(point)
		if gap>=best or not pet.clear_line(a,point):
			continue
		best = gap
		choice = {"at":point,"p":p,"f":f,"gap":gap}
	return choice


func _approach(pet: Pet,dt: float) -> void:
	var q := _quarry(pet)
	if q.is_empty():
		return
	var jaw := pet.global_position+pet.hull.position
	var delta: Vector3 = q.at-jaw
	if not delta.slide(UP).is_zero_approx():
		pet.face = delta.slide(UP).normalized()
	if float(q.gap)>float(cfg.bite_m) and delta.slide(UP).length()<=0.83 and delta.y>0.77 and pet.global_position.y-pet.origin.y<0.32:
		pet.move_and_collide(UP*minf(dt*3.82,0.067))
		return
	if float(q.gap)<=float(cfg.bite_m):
		if strike_pet(pet,q):
			bitten[q.f.get_instance_id()] = true
		return
	if spec.form=="imbue":
		pet.move_and_collide(delta.limit_length(float(cfg.step_mps)*dt))
		return
	pet.walk(q.at,dt,float(cfg.step_mps))


func _return_to_sender(pet: Pet,dt: float) -> void:
	if pet.prey!=0 and pet.strikes==0:
		_approach(pet,dt)


func landed(q: Dictionary) -> void:
	var item := _held(q.f)
	if item.is_empty() or not tether or item.p!=q.p or not cargo.is_empty() or not tug.is_empty():
		if spec.form!="raise":
			q.pet.retire("bitten")
		return
	var pet: Pet = q.pet
	tug = item
	tug["pet"] = pet
	tug["end"] = age+float(cfg.tug_s)
	pet.until = maxf(pet.until,age+float(cfg.tug_s)+0.18)
	cue("hand_close",pet.global_position)
	note("tug",item.w)


func _pull(dt: float) -> void:
	var q := tug
	if not tether or not is_instance_valid(q.pet) or q.pet.dead or not is_instance_valid(q.f) or not can_bite(q.f) or not is_instance_valid(q.w):
		tug = {}
		return
	var pet: Pet = q.pet
	var f: Fighter = q.f
	var current := _held(f)
	var jaw := pet.global_position+pet.hull.position
	if current.is_empty() or current.w!=q.w or current.p!=q.p or jaw.distance_to(q.p.global_position)>float(cfg.tear_m) or not pet.clear_line(jaw,q.p.global_position):
		tug = {}
		note("slipped")
		return
	if warded(f,pet.face,q.p.global_position,"beasts"):
		tug = {}
		return
	var back := (source.torso.global_position-jaw).slide(UP).normalized()
	pet.move_and_collide(back*dt*float(cfg.reel_mps))
	if age<float(q.end):
		return
	tug = {}
	var strength := float(cfg.jaw_k)*Tuning.f("combo.payload_share")*clampf(sqrt(spec.power),0.81,1.31)
	var grip := (2.0 if f.two_handed else 1.0)*(1.0 if f.hand_works(q.side) else 0.68)
	var spare := "L" if q.side=="R" else "R"
	if not f.hand_works(spare) or grip>=strength or control(f,float(cfg.immunity_s))<=0.0:
		fringe.append({"at":q.p.global_position,"d":back,"born":age})
		note("glove",q.p)
		if spec.form!="raise":
			pet.retire("lost")
		return
	if f.release(q.side)!=q.w:
		return
	_load(pet,q.w,f,q.side)
	note("stripped",q.w)


func _free(body: RigidBody3D) -> bool:
	if not is_instance_valid(body) or not court.is_ancestor_of(body) or not Stock._free(self,body) or body.freeze or body.collision_layer==0 or not body.visible or body.has_meta(&"pinch_transit"):
		return false
	if body is Breakable.Piece:
		return spec.form=="nova" and body.is_in_group(&"ammo") and body.mass<=float(cfg.limit_kg)
	if not body is Weapon:
		return false
	return not is_instance_valid(body.holder) and body.stuck==null and not body.welded and body.chain_links.is_empty() and not is_instance_valid(body.chain_parent)


func _find(pet: Pet) -> Dictionary:
	var pool := []
	if spec.form=="nova":
		for obj: Node in get_tree().get_nodes_in_group(&"ammo"):
			if obj is Breakable.Piece:
				pool.append({"b":obj,"f":null,"side":""})
	for w: Wizard in court.wizards:
		if not is_instance_valid(w) or not is_instance_valid(w.f) or not w.f.alive or not is_instance_valid(w._wand):
			continue
		if w.f!=source and (not can_bite(w.f) or not w.f.hand_works("L") or not w.f.hand_works("R")):
			continue
		var side := w._wand.last_side
		pool.append({"b":w._wand,"f":w.f,"side":side if side in ["L","R"] else "R"})
	var best := float(cfg.fetch_m)
	var chosen := {}
	for q: Dictionary in pool:
		if not _free(q.b):
			continue
		var pt: Vector3 = q.b.global_position
		var d := pet.global_position.distance_to(pt)
		if d<best and pet.clear_line(pet.global_position+UP*0.38,pt+UP*0.09):
			best = d
			chosen = q
	return chosen


func _mine(q: Dictionary) -> bool:
	if not q.b is Weapon:
		return true
	if not is_instance_valid(q.f) or not q.f.alive:
		return false
	var wiz := Pin.wizard_of(self,q.f)
	if wiz==null or wiz._wand!=q.b or q.b.get_meta(Recall.OWNER,q.f.get_instance_id())!=q.f.get_instance_id():
		return false
	return q.f==source or (can_bite(q.f) and q.f.hand_works("L") and q.f.hand_works("R"))


func _fetch(pet: Pet,dt: float) -> bool:
	if seek.is_empty() and age>=next_scan:
		next_scan = age+float(cfg.read_s)
		seek = _find(pet)
	if seek.is_empty():
		return false
	if not is_instance_valid(seek.b) or not _free(seek.b) or not _mine(seek):
		seek.clear()
		return false
	var at: Vector3 = seek.b.global_position
	var jaw := pet.global_position+pet.hull.position
	if not pet.clear_line(jaw,at+UP*0.09) or jaw.distance_to(at)>float(cfg.fetch_m):
		seek.clear()
		return false
	if jaw.distance_to(at)<=float(cfg.pick_m):
		_load(pet,seek.b,seek.f,seek.side)
		seek.clear()
	else:
		pet.walk(at,dt,float(cfg.step_mps))
	return true


func _load(pet: Pet,b: RigidBody3D,f: Fighter,side: String) -> void:
	var jaw := pet.global_position+UP*0.38+pet.face*0.37
	cargo = {"items":[],"guard":pet,"dir":pet.face,"at":jaw,"f":f,"b":b,"start":b.global_position,"side":side,"path":pet.path,"end":age+float(cfg.carry_s)}
	if f!=null and b is Weapon:
		Recall.lease(f,b,side)
	Stock.attach(self,cargo,b)
	if not pet.tree_exiting.is_connected(_cargo_owner_gone):
		pet.tree_exiting.connect(_cargo_owner_gone)
	pet.until = maxf(pet.until,float(cargo.end)+0.07)
	note("fetched",b)


func _cargo_owner_gone() -> void:
	_drop()


func _drop(deliver := false) -> void:
	if cargo.is_empty():
		return
	var q := cargo
	var owned: bool = is_instance_valid(q.b) and q.b.get_meta(Stock.KEY,0)==get_instance_id()
	cargo = {}
	for e: Dictionary in q.items.duplicate():
		Stock.release(self,q,e)
	if not is_instance_valid(q.b) or not owned:
		return
	var b: RigidBody3D = q.b
	if b is Weapon and not is_instance_valid(b.holder):
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		if is_instance_valid(q.f) and q.f.has_meta(Recall.CLAIM):
			var lease: Dictionary = q.f.get_meta(Recall.CLAIM)
			if lease.w==b:
				lease.wait = minf(float(lease.wait),0.24)
		var c: Caster = home.room.hand(source.slot) if deliver and is_instance_valid(source) and source.alive else null
		var busy_hand := is_instance_valid(c) and is_instance_valid(c.input) and (c.input.drawing or c.input.charged())
		if deliver and is_instance_valid(c) and not busy_hand and q.f==source and Recall.catch_wand(source,b,q.side):
			note("home",b)
	if not retired:
		note("dropped",b.global_position)


func _carry(dt: float) -> void:
	var q := cargo
	if not is_instance_valid(q.guard) or q.guard.dead or not is_instance_valid(q.b) or q.b.get_meta(Stock.KEY,0)!=get_instance_id() or age>=float(q.end):
		_drop()
		return
	var pet: Pet = q.guard
	var item: RigidBody3D = q.b
	var enemy: bool = q.f!=null and q.f!=source
	if item is Weapon and is_instance_valid(q.f):
		var lease: Dictionary = q.f.get_meta(Recall.CLAIM,{})
		var owner_ := Pin.wizard_of(self,q.f)
		if lease.get("w")!=item or float(lease.get("left",0.0))<=0.0 or (enemy and (owner_==null or Recall.bare(owner_)=="")):
			_drop()
			return
	var home_at := source.torso.global_position
	var target := home_at
	if enemy:
		if not is_instance_valid(q.f) or not q.f.alive:
			_drop()
			return
		var away: Vector3 = (pet.global_position-q.f.torso.global_position).slide(UP).normalized()
		if away.is_zero_approx():
			away = -flat_aim()
		target = pet.global_position+away*3.0
		if spec.form!="raise" and (home_at-pet.global_position).slide(UP).length()>2.26:
			target = home_at
	var max_dist := Tuning.f("combo.disarm_max_m")
	if enemy and (pet.path-float(q.path)>=max_dist-0.18 or item.global_position.distance_to(q.start)>=max_dist-0.16):
		_drop()
		return
	# Keep facing the hand while the released wand travels to the mouth.
	# Turning away on the disarm tick shifts the socket by two jaw lengths
	# before the weapon moves. The original range and cover checks still apply.
	var loading: bool = enemy and not q.items.is_empty() and not q.items[0].ready
	var gap := (home_at-pet.global_position).slide(UP).length()
	if not loading and (gap>0.86 or enemy):
		pet.walk(target,dt,float(cfg.walk_mps))
	var jaw := pet.global_position+UP*0.38+pet.face*0.32
	if enemy and (jaw.distance_to(q.start)>max_dist-0.07 or jaw.distance_to(home_at)<1.03):
		note("carry_limit",jaw.distance_to(q.start))
		_drop()
		return
	q.at = jaw
	q.dir = pet.face
	Stock.follow(self,q,dt)
	if q.items.is_empty():
		note("carry_clearance",jaw)
		_drop()
	elif not enemy and gap<=0.86 and q.items[0].ready:
		_drop(true)


func advance(pet: Pet,dt: float) -> void:
	if not tug.is_empty() or not cargo.is_empty() or not receipts.is_empty():
		return
	if tether and spec.form in ["nova","raise"] and _fetch(pet,dt):
		return
	if pet.strikes>0 and spec.form!="raise":
		pet.retire("finished")
		return
	_approach(pet,dt)


func maintain(dt: float) -> void:
	fringe = fringe.filter(func(q):return age-float(q.born)<0.41)
	if not tug.is_empty():
		_pull(dt)
	if not cargo.is_empty():
		_carry(dt)


func extra() -> bool:
	return not cargo.is_empty() or not fringe.is_empty() or not tug.is_empty()


func leave() -> void:
	_drop()
	seek.clear()
	tug.clear()
	fringe.clear()


func _hound(out: Array,pet: Pet,t: float) -> void:
	var d := pet.face
	var x := d.cross(UP)
	var step := 0.0 if quiet else pet.path*7.27
	var jaw := pet.global_position+UP*0.39+d*0.331
	if not tug.is_empty() and is_instance_valid(tug.p):
		jaw = jaw.move_toward(tug.p.global_position,1.09)
	var shoulder := pet.global_position+UP*(0.31+0.031*sin(step))+d*0.116
	var hip := pet.global_position+UP*0.286-d*0.24
	for i in 7:
		var root := hip.lerp(shoulder,i/6.0)
		out.append(VoxelShape.cube(root,0.23+0.036*cos(i),RUST if i%2 else FUR,0.11))
		if i%2==1:
			Ink.line(out,root+UP*0.139,root-d*0.146+UP*0.177,0.079,PAPER)
	Ink.line(out,shoulder,jaw,0.19,FUR)
	var snap := 0.09 if not cargo.is_empty() or not tug.is_empty() else 0.046+0.03*sin(t*5.7)
	for s: float in [-1.0,1.0]:
		var snout := jaw+UP*s*snap
		Ink.line(out,snout,snout+d*0.213,0.123,PAPER)
		Ink.line(out,snout+d*0.141,snout+d*0.182-UP*s*0.068,0.049,DASH)
		var ear := jaw+x*s*0.113+UP*0.123
		Ink.line(out,ear,ear+x*s*0.079+UP*0.231-d*0.157,0.097,RUST)
		Ink.line(out,ear,ear+UP*0.148-d*0.084,0.044,PAPER)
		out.append(VoxelShape.cube(ear+d*0.084,0.069,VIOLET if tether else GOLD,1.14))
		for j: float in [-1.0,1.0]:
			var phase := step+(PI if s*j<0.0 else 0.0)
			var start := (shoulder if j>0.0 else hip)+x*s*0.089
			var knee := start+d*(sin(phase)*0.073-j*0.08)-UP*0.139
			var foot := start+d*(sin(phase)*0.136)+UP*(maxf(cos(phase),0.0)*0.086-0.246)
			Ink.line(out,start,knee,0.093,FUR)
			Ink.line(out,knee,foot,0.076,RUST)
			out.append(VoxelShape.cube(foot,0.097,PAPER,0.0))
	var tail := hip-d*0.179+UP*0.157
	Ink.line(out,hip,tail,0.093,RUST)
	Ink.line(out,tail,tail-d*0.139+UP*0.102+x*0.101*sin(8.4*t),0.076,PAPER)
	if not tether:
		return
	var collar := shoulder+UP*0.161
	Ink.line(out,collar,collar+UP*0.103,0.137,VIOLET,0.69)
	for i in range(-2,3):
		var a := collar+d*i*0.036
		var knuckle := a+x*0.137-UP*0.026
		Ink.line(out,a,knuckle,0.052,VIOLET,0.87)
		Ink.line(out,knuckle,knuckle-UP*0.097-x*0.044,0.043,VIOLET,1.16)
	if not tug.is_empty():
		var grip := (source.torso.global_position-collar).normalized()
		for i in 4:
			var pos := collar+grip*(0.19+i*0.103+0.066*sin(t*17.0))
			out.append(VoxelShape.cube(pos,0.071,VIOLET,0.76))


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for pet: Pet in pets:
		if is_instance_valid(pet) and not pet.dead:
			_hound(out,pet,t)
	for q: Dictionary in fringe:
		for i in 7:
			var u := clampf((age-float(q.born))/0.41,0.0,1.0)
			var tip: Vector3 = q.at+q.d*0.72*u+UP*(u*0.38-u*u)+UP*i*0.029
			out.append(VoxelShape.cube(tip,0.059*(1.0-u),PAPER if i%2 else FUR,0.19))

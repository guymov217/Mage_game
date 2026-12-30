extends "res://scripts/duel/pairs/relay_light.gd"
## Only settled losses that escape the shared blood ledger leave
## luminous beads. The tracker is one room child per struck body.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ledger := preload("res://scripts/duel/pairs/blood_ledger.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffbe0")
const RUBY := Color("e53150")
const OWNER := &"ord_luminous_blood"
var reply := {}
var quiet := false
var followed: Node


class Embers extends Node3D:
	const Cuts := preload("res://scripts/duel/pairs/life_suture.gd")
	const Light := preload("res://scripts/duel/pairs/flare_reveal.gd")
	const TAG := &"ord_luminous_blood"
	const SOLID := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
	var retired := false
	var owner_body: Fighter
	var field: Node
	var config: Dictionary
	var bead_view: VoxelShape
	var wound_view: VoxelShape
	var red := Color("ff3359")
	var gold := Color("ffda98")
	var paid_by: Fighter
	var nearest: VoxelPart
	var expiry := -1.0
	var clock_s := 0.0
	var next_read := 0.0
	var next_drop := 0.0
	var points := []
	var lit := false
	var rebuild := false
	var count := 0

	func bind(ledger: Node,f: Fighter,values: Dictionary) -> void:
		owner_body = f
		field = ledger.home
		config = values
		ledger.add_child(self)
		f.set_meta(TAG,self)
		if DisplayServer.get_name()!="headless":
			bead_view = VoxelShape.new()
			wound_view = VoxelShape.new()
			add_child(bead_view)
			add_child(wound_view)

	func _open(p: VoxelPart) -> bool:
		return Cuts._open(p) and p.fighter==owner_body and p.bleed+p.artery>0.0 and not SpellHits.cauterized(p) and not p.has_meta(&"rime_stump") and not p.has_meta(&"cocoon_dry")

	func kindle(at: Vector3,origin: Fighter) -> void:
		paid_by = origin
		nearest = null
		for p: VoxelPart in Cuts.wounds(owner_body,at):
			if _open(p):
				nearest = p
				expiry = clock_s+float(config.rush_s)
				break

	func boosts(p: VoxelPart) -> bool:
		return not retired and p==nearest and Garden.still_opposed(paid_by,owner_body) and clock_s<expiry and _open(p) and not (p.has_meta(&"chilblain_hold") or p.has_meta(&"blood_finger") or p.has_meta(&"ord_blood_paint") or p.has_meta(&"scented_cut") or p.has_meta(&"deep_bruise") or p.has_meta(&"ord_red_hedge"))

	func _dab(a: Vector3,b: Vector3) -> void:
		var ray := PhysicsRayQueryParameters3D.create(a,b,SOLID)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			return
		var normal: Vector3 = hit.normal
		if is_instance_valid(get_parent()) and get_parent().sealed_spill(hit.position):
			return
		var pt: Vector3 = hit.position+normal*0.049
		for q: Dictionary in points:
			if pt.distance_squared_to(q.at)<float(config.separate_m)*float(config.separate_m):
				if q.weight<1.0:
					q.weight = minf(1.0,float(q.weight)+0.17)
					rebuild = true
				return
		points.append({"at":pt,"n":normal,"weight":0.39})
		rebuild = true

	func shed(f: Fighter,amount: float) -> void:
		if retired or f!=owner_body or amount<=0.0 or clock_s<next_drop or not is_instance_valid(f.torso):
			return
		for p: VoxelPart in Cuts.wounds(f):
			if not _open(p):
				continue
			next_drop = clock_s+float(config.loss_s)
			var a := p.global_position
			var h := (a-f.torso.global_position).slide(Vector3.UP).normalized()
			if h.is_zero_approx():
				h = Vector3.BACK.rotated(Vector3.UP,float(count)*2.38)
			count += 1
			if p.artery>0.01:
				_dab(a,a+h*float(config.wall_m)+Vector3.DOWN*0.13)
			_dab(a,a+Vector3.DOWN*float(config.fall_m))
			break

	func bright(origin: Vector3) -> Vector3:
		var best := INF
		var spot := Vector3.INF
		for q: Dictionary in points:
			var merit := origin.distance_to(q.at)/(0.68+float(q.weight))
			if merit<best:
				best = merit
				spot = q.at
		return spot

	func _light() -> bool:
		var a := owner_body.torso.global_position
		var reach := Tuning.f("combo.luminous_blood.reveal_m")
		for q: Dictionary in points:
			if a.distance_squared_to(q.at)>reach*reach:
				continue
			var ray := PhysicsRayQueryParameters3D.create(a,q.at,SOLID)
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				return true
		return false

	func _shine() -> void:
		if not is_instance_valid(wound_view):
			return
		var out := []
		for p: VoxelPart in Cuts.wounds(owner_body):
			if not _open(p):
				continue
			var a := p.global_position
			if not p.runs.is_empty():
				a = p.to_global(p.runs[0].lp)
			var scale_k := 1.29 if boosts(p) else 0.84
			for i in 4:
				out.append(VoxelShape.cube(a-Vector3.UP*i*0.056,scale_k*(0.116-i*0.014),gold if i==1 else red,1.61))
			if p.runs.is_empty():
				for i in 7:
					var d := Vector3.BACK.rotated(Vector3.UP,TAU*i/7.0)
					out.append(VoxelShape.cube(a+d*maxf(p.half_ext.x,p.half_ext.z),0.078,red,1.46))
		wound_view.set_cubes(out)
		if not rebuild:
			return
		rebuild = false
		var dots := []
		for q: Dictionary in points:
			var n: Vector3 = q.n
			var u := n.cross(Vector3.RIGHT if absf(n.x)<0.8 else Vector3.BACK).normalized()
			var r := 0.068+float(q.weight)*0.051
			dots.append(VoxelShape.cube(q.at,r,gold,2.08))
			for i in 4:
				var d := u.rotated(n,float(i)*2.39)
				dots.append(VoxelShape.cube(q.at+d*r*(0.66+0.23*i),r*(0.89-0.14*i),red,1.58))
		bead_view.set_cubes(dots)

	func _physics_process(dt: float) -> void:
		if retired:
			return
		clock_s += dt
		if not is_instance_valid(field) or not field.live() or not is_instance_valid(owner_body) or not owner_body.alive or not is_instance_valid(owner_body.torso) or not owner_body.has_meta(TAG) or owner_body.get_meta(TAG)!=self:
			_detach()
			queue_free()
			return
		# A room still owns its old drops. Stop accelerating the
		# wound if it closes or the participants change sides.
		if is_instance_valid(nearest) and (not Garden.still_opposed(paid_by,owner_body) or clock_s>=expiry or not _open(nearest)):
			nearest = null
			paid_by = null
		if clock_s<next_read:
			return
		next_read = clock_s+float(config.read_s)
		var near_now := _light()
		if near_now!=lit:
			lit = near_now
			if lit:
				Light.mark(self,owner_body)
			else:
				Light.clear(self,owner_body)
		_shine()

	func _detach() -> void:
		retired = true
		Light.clear(self,owner_body)
		if is_instance_valid(owner_body) and owner_body.has_meta(TAG) and owner_body.get_meta(TAG)==self:
			owner_body.remove_meta(TAG)

	func _exit_tree() -> void:
		_detach()


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[WHITE,RUBY],"sparks":[WHITE],"light":RUBY,"n":12}


func _light_target(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func focus(hit: Dictionary,at: Vector3,dir: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not _light_target(f) or not is_instance_valid(p) or p.fighter!=f:
		return
	var id := f.get_instance_id()
	if not struck.has(id):
		var h := skin_hit(f,p,dir,float(cfg.hit_k)*k,RUBY)
		if h==null:
			return
		h.heat = 0.2
		note("pressure",id)
		if spec.form=="imbue":
			note("returned",id)
	elif spec.form!="beam":
		return
	var tracker := f.get_meta(OWNER) as Embers if f.has_meta(OWNER) else null
	if not is_instance_valid(tracker):
		tracker = Embers.new()
		tracker.bind(Ledger.ensure(home),f,cfg)
	tracker.kindle(at,source)
	note("lit_cut",id)
	if spec.form=="raise":
		followed = tracker


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or f==source or not f.alive or not is_instance_valid(f.torso) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.14,f.torso.global_position):
			continue
		if not _light_target(f):
			continue
		if settle and trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	return null


func lamp_light(f: Fighter,_dt: float) -> void:
	if age>=_optic_next and _light_target(f) and not struck.has(f.get_instance_id()):
		_optic_next = age+float(cfg.beat_s)
		relay(f,lamp,false)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or not is_instance_valid(p):
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var owner_f: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(owner_f,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for item: Array in near(reply.at,float(cfg.coat_m)):
		var f: Fighter = item[0]
		if coat_from(f,reply) and _light_target(f):
			relay(f,reply.at,false)
			break
	reply.clear()


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	_answer()
	if lamp.is_finite() and is_instance_valid(followed):
		var patch: Vector3 = followed.bright(lamp)
		if patch.is_finite():
			var a := patch+UP*float(cfg.rise_m)
			var step := lamp.move_toward(a,float(cfg.hunt_mps)*dt)
			if sees(lamp,step):
				lamp = step


func busy() -> bool:
	return super() or not reply.is_empty()


func retire() -> void:
	reply.clear()
	super()


func paint(out: Array) -> void:
	paint_light(out,RUBY)
	var t := 0.0 if quiet else age
	var places := posts.duplicate()
	if lamp.is_finite():
		places.append(lamp)
	if not trap.is_empty():
		places.append(trap.at+UP*0.13)
	if halo.is_finite():
		places.append(halo)
	for a: Vector3 in places:
		var wall_here := not posts.is_empty()
		var height := 1.69 if wall_here else 0.0
		if wall_here:
			Ink.line(out,a,a+UP*height,0.069,WHITE,0.76)
		var size := spec.radius_m if not trap.is_empty() else (spec.radius_m*clampf(age/float(cfg.ring_s),0.0,1.0) if halo.is_finite() else 0.37)
		for i in 6:
			var d := flat_aim().rotated(UP,TAU*i/6.0+t*0.53)
			var tip := a+UP*height+d*size
			var last := a+UP*height
			for j in 6:
				var u := (j+1)/6.0
				var b := (a+UP*height).lerp(tip,u)+d.cross(UP)*sin(u*PI)*0.23
				Ink.line(out,last,b,0.081,RUBY,0.88)
				last = b
			out.append(VoxelShape.cube(tip,0.125,WHITE,1.46))

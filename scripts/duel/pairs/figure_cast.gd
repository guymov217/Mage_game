extends "res://scripts/duel/pairs/clutter_hand.gd"
## A direct body is still a real shot when the lane contains no
## eligible material. Only successful material conversion spends a slot.
const Figures := preload("res://scripts/duel/pairs/figure_stock.gd")
const Figure := preload("res://scripts/duel/pairs/woken_figure.gd")
var fiery := false
var saved := {}
var gate_at := INF


func start() -> void:
	fiery = spec.subject=="fire"
	super()


func release_look() -> Dictionary:
	var glow := Figure.EMBER if spec.subject=="fire" else Figure.GOLD
	return {"chunks":[Figure.STONE,Figure.COPPER],"sparks":[glow,Figure.MARBLE],"light":glow,"n":14}


func _shot(d: Vector3,k: float) -> void:
	var p := throw_body(spec.subject,budget*k,_arrival.bind(k),_orb,ev.tip,d,float(cfg.flight_mps))
	if p!=null:
		p.can_sever = false
		p.hits = 1
		p.g = 0.0
		p.kind = "blunt"
		if fiery:
			p.heat = 0.58


func bolt() -> void:
	_shot(ev.aim_dir,1.0)
	cue("hand_out",ev.tip)


func _arrival(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if is_instance_valid(hit.get("fighter")):
		_strike_body(hit.fighter,hit.part,hit.at,hit.dir,k)
		return
	var b := SolidPieces.breakable_of(hit.get("collider"))
	if not is_instance_valid(b):
		return
	var q := Figures.item(self,b)
	if q.is_empty():
		note("inert",b.get_instance_id())
		return
	# A physical sweep already owns the prop contact. Account one
	# chip here before the original is retired into its moving form.
	_rouse(q,hit.dir,0,true)


func _strike_body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if not valid(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or warded(f,d,at,spec.subject):
		return
	var who := f.get_instance_id()
	var first := not struck.has(who)
	var h := blow(f,p,at,d,budget*minf(0.86,k),spec.subject,"blunt",0.39 if fiery else 0.0)
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.bruise_m)*sqrt(k))
	if first:
		# The jet and the rising post hit in small pulses. Give the first
		# contact a short shove along that hit, never one per beam tick.
		var pulse := fiery and spec.form in ["beam","raise"] and not f is Creature
		pay_off(f,d,1.12 if pulse else 0.0,Hand.print_of(),spec.subject)
	if fiery:
		_ignite(f,p,at)
	note("pressure",who)
	note("direct",p)
	if spec.form=="imbue":
		note("returned",who)


func _ignite(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if f is Creature:
		if is_instance_valid(Matter.current):
			Matter.current.add_part(p,"heat",0.34)
	elif not ClothLayer.ignite(f,p,at,0.43):
		Fire.add_spot(p,"fire",0.46,at)
	note("lit",p)


func _rouse(q: Dictionary,d: Vector3,only := 0,hit := false) -> bool:
	if not q.has("body") or not is_instance_valid(q.body) or q.body.is_queued_for_deletion():
		return false
	var uid: int = q.body.get_instance_id()
	if saved.has(uid):
		return false
	if q.body is Breakable and not Figures.eligible(self,q.body):
		return false
	if not Slots.enough(self):
		note("full")
		return false
	var w := Figure.new()
	var at: Vector3 = q.at
	at.y = float(q.foot)+0.49
	var ignore: Array[RID] = [q.body.get_rid()]
	var spot := w.fit(self,at,ignore)
	if not spot.is_finite() or (not fiery and spot.distance_to(at)>0.2):
		w.free()
		return false
	if hit and q.body is Breakable:
		var b: Breakable = q.body
		var j := clampf(budget*0.19,Breakable.J_MIN+0.03,10.41)
		if b.struck(q.at,j,d):
			note("chipped",uid)
		if b.broken:
			w.free()
			return false
	if not Supply.Stock.take(q):
		w.free()
		return false
	saved[uid] = true
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	w.assemble(self,q,spot,axis,only)
	walkers.append(w)
	note("figure",uid)
	note("weight",w.kg)
	return true


func _around(at: Vector3,r: float,n: int,cone: bool,only := 0) -> int:
	var count := 0
	for q: Dictionary in Figures.near(self,at,r):
		var d := at.direction_to(q.at)
		if cone and d.dot(flat_aim())<0.41:
			continue
		if _rouse(q,flat_aim(),only):
			count += 1
			if count>=n:
				break
	return count


func burst() -> void:
	var n := _around(source.torso.global_position,float(cfg.fan_m),3 if fiery else 1,fiery)
	if n==0:
		for i in range(-1,2):
			_shot(ev.aim_dir.rotated(UP,i*0.16),0.32)


func nova() -> void:
	var a := source.torso.global_position
	var n := _around(a,float(cfg.ring_m),1 if fiery else Tuning.i("duel.max_summons"),false)
	if n==0:
		for q: Array in near(a,float(cfg.ring_m)):
			_strike_body(q[0],q[2],q[2].global_position,a.direction_to(q[2].global_position),0.53)


func wall() -> void:
	posts = row(5,float(cfg.wall_m))
	next_post = age+float(cfg.arm_s)
	for a: Vector3 in posts:
		if not Slots.enough(self):
			break
		_around(a+UP*0.52,1.35,1,false)


func raise() -> void:
	var a := spot_ahead()
	if not a.is_finite() or not sees(ev.tip,a+UP*0.57):
		return
	if _around(a+UP*0.61,float(cfg.brush_m),1,false)==0:
		# No fabricated statue in an empty lane.
		posts.append(a)
		next_post = age+float(cfg.arm_s)
		note("empty_site",a)


func beam() -> void:
	held = 0.0
	gate_at = age


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	var d := from.direction_to(p.global_position)
	if d.is_zero_approx():
		d = flat_aim()
	if spec.form in ["rune","imbue"]:
		var only := f.get_instance_id() if spec.form=="imbue" else 0
		if _around(from,float(cfg.brush_m),1,false,only)>0:
			return
	_strike_body(f,p,p.global_position,d,k*0.62)


func advance(dt: float) -> void:
	if not jet.is_empty() and age>=gate_at and jet.hit.has("collider"):
		gate_at = age+float(cfg.pulse_s)
		var b := SolidPieces.breakable_of(jet.hit.collider)
		if is_instance_valid(b):
			var q := Figures.item(self,b)
			if not q.is_empty():
				_rouse(q,jet.dir,0,true)
	super(dt)


func smash(body: Walker,f: Fighter,p: VoxelPart) -> bool:
	var hit := super(body,f,p)
	if hit and body is Figure and body.fuel and not body.soaked:
		_ignite(f,p,p.global_position)
	return hit


func _divert(at: Vector3,r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"deflected") and p.pos.distance_to(at)<r+p.radius:
			p.vel = p.vel.rotated(UP,0.79)*0.61
			p.set_meta(&"deflected",true)
			note("deflected",p.id)


func release_all() -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	super()


# These silhouettes belong to the active trigger points. A walking
# prop still supplies its own shape and collisions in Clutter Hand.
func _paint_posts(out: Array) -> void:
	if spec.form!="wall":
		super(out)
		return
	var forward := flat_aim()
	var side := forward.cross(UP)
	for foot: Vector3 in posts:
		var clock := 0.0 if quiet else age
		var phase := foot.dot(side)*3.5
		if fiery:
			# Chair backs turn into tongues of fire over glowing coals.
			var seat := foot+UP*0.48
			Ink.line(out,seat-side*0.32,seat+side*0.38,0.12,Figure.COPPER,0.28)
			for sign_: float in [-1.0,1.0]:
				var leg := seat+side*sign_*0.23
				Ink.line(out,leg,leg-UP*0.42+side*sign_*0.076,0.088,Figure.ASH,0.15)
				Ink.line(out,leg,leg+UP*0.67-forward*0.13,0.082,Figure.EMBER,0.97)
			for strand: int in 3:
				var x := float(strand-1)
				var u := phase+x*2.8+clock*7.1
				var root := seat+side*x*0.16
				var curl := root+UP*(0.53-absf(x)*0.18)+side*0.092*sin(u)
				var tip := curl+UP*(0.64+0.14*cos(u))+side*0.17*sin(u+1.4)
				Ink.line(out,root,curl,0.121,Figure.GOLD,1.24)
				Ink.line(out,curl,tip,0.083,Figure.EMBER,1.07)
				out.append(VoxelShape.cube(tip+UP*0.14,0.059,Figure.GOLD,1.33))
		else:
			# Crouching stone mask and two swept, scalloped wings.
			var face := foot+UP*(1.02+0.037*sin(3.1*clock+phase))
			Ink.line(out,foot+UP*0.11,face,0.205,Figure.STONE,0.23)
			out.append(VoxelShape.cube(face,0.38,Figure.MARBLE,0.23))
			for sign_: float in [-1.0,1.0]:
				var x := side*sign_
				var shoulder := face+x*0.13-UP*0.16
				var ridge := face+x*0.49+UP*0.47
				Ink.line(out,shoulder,ridge,0.128,Figure.STONE,0.41)
				Ink.line(out,ridge,ridge+x*0.123+UP*0.22,0.078,Figure.MARBLE,0.56)
				for j: int in 3:
					var knuckle := shoulder.lerp(ridge,0.5+0.25*j)
					Ink.line(out,knuckle,knuckle+x*0.081-UP*(0.52-0.093*j),0.088,Figure.STONE,0.35)
				for z: float in [-1.0,1.0]:
					out.append(VoxelShape.cube(face+x*0.095+forward*z*0.201,0.082,Figure.GOLD,1.27))


func _orb(t: float,_speed: float) -> Array:
	var out := []
	for i in 16:
		var a := TAU*i/16.0+4.17*t
		var side := Vector3(cos(a),sin(a),0.0)
		var tip := side*0.139+Vector3.BACK*(0.08+0.091*sin(3.0*a))
		var tint := (Figure.EMBER if i%3 else Figure.GOLD) if fiery else (Figure.STONE if i%3 else Figure.ASH)
		Ink.line(out,Vector3.FORWARD*0.136,tip,0.083,tint,0.98 if fiery else 0.23)
		if i%4==0:
			Ink.line(out,tip,tip+Vector3.BACK*0.26,0.044,Figure.COPPER)
	return out

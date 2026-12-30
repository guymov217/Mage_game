extends "res://scripts/duel/pairs/amber_window.gd"
## Clockwork holds the only control claim. The electrical ticks run
## on the arena clock, query the current conductors and divide a
## single damage allowance even where several pockets overlap.
const Wire := preload("res://scripts/duel/pairs/arc_path.gd")
const Rod := preload("res://scripts/duel/pairs/ground_arc.gd")
const Metal := preload("res://scripts/duel/pairs/pulse_arc.gd")
const SUN := Color("ffef66")
var clocks := {}
var tapped := {}
var sparks := []
var charged := {}


func start() -> void:
	accent = SUN
	paint_edge = Color("819eed")
	super()


func _conductor(f: Fighter) -> VoxelPart:
	if not _allowed(f) or f.has_meta(&"shiver_ice"):
		return null
	for p: VoxelPart in f.parts:
		if not _live(p) or p.fighter!=f or p.has_meta(&"ord_rubber_carom"):
			continue
		if is_instance_valid(Matter.current) and float(Matter.current.read(p).wet)>0.05:
			return p
		for plate: Dictionary in p.get_meta(&"armor",[]):
			if plate.mat in Metal.METALS and not Fighter._cosmetic(plate.id) and 1 in plate.on:
				return p
	if not f.in_air():
		for foot: Vector3 in Growth.feet(f):
			if home.soaked(foot):
				var p := leg(f)
				if _live(p) and not p.has_meta(&"ord_rubber_carom"):
					return p
	# Limb and plate tests above intentionally reject insulated and
	# cosmetic surfaces. Do not re-admit them with a whole-body scan.
	if _live(f.torso) and not f.torso.has_meta(&"ord_rubber_carom"):
		if not f is Creature and ClothLayer.on() and ClothLayer.soak_k(f)>0.06:
			return f.torso
		for other: Node in home._alive():
			if other!=self and not other.retired and other.has_method(&"iron_wet") and other.iron_wet(f):
				return f.torso
	return null


func _safe(a: Vector3,b: Vector3) -> bool:
	return sees(a,b) and not Rod.stop(court,a,b).is_finite()


func _tick_hit(f: Fighter,p: VoxelPart,start_: Vector3) -> bool:
	var id := f.get_instance_id()
	var taps := int(tapped.get(id,0))
	if taps>=int(cfg.ticks) or not _live(p) or p.fighter!=f or not _allowed(f):
		return false
	var pt := p.global_position
	var dir := start_.direction_to(pt)
	if dir.is_zero_approx():
		dir = flat_aim()
	if not _safe(start_,pt) or warded(f,dir,pt,"lightning"):
		return false
	var share := Tuning.f("combo.payload_share")/float(cfg.ticks)
	var h := blow(f,p,pt,dir,budget*float(cfg.tick_k)*share,"lightning","burn")
	if h==null:
		return false
	h.charge_e = share*float(cfg.charge)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"amber_charge",true)
	eats(h,float(cfg.gouge_m)*share)
	tapped[id] = taps+1
	sparks.append({"a":start_,"b":pt,"born":age})
	cue("fuse_spit",pt)
	note("shock",taps+1)
	return true


func _tick(q: Dictionary) -> void:
	if q.get("grounded",false):
		return
	var r := float(q.r)
	var limit := Tuning.f("lightning.chain_range_m")
	var last := Vector3.INF
	for f: Fighter in others():
		if not occupied(f,q):
			continue
		var p := _conductor(f)
		if not _live(p) or clocks.has(f.get_instance_id()) and age<float(clocks[f.get_instance_id()]):
			continue
		var a := closest(q,p.global_position)
		if last.is_finite() and last.distance_to(p.global_position)<=limit and sees(last,p.global_position):
			a = last
		elif a.distance_to(p.global_position)<0.36:
			var high := a+UP*minf(0.66,r*0.44)
			if sees(a,high):
				a = high
		if _tick_hit(f,p,a):
			clocks[f.get_instance_id()] = age+Tuning.f("combo.time_arc.tick_s")*0.93
			last = p.global_position
	for metal: SolidPieces.Piece in court.solid.live():
		if not metal.in_flight() or (metal.school!="metal" and not metal.mat.begins_with("metal")) or charged.has(metal.id):
			continue
		var a := closest(q,metal.pos)
		if metal.pos.distance_to(a)>r or not _safe(a,metal.pos):
			continue
		metal.charge = minf(1.0,metal.charge+float(cfg.charge)*Tuning.f("combo.payload_share")/float(cfg.ticks))
		charged[metal.id] = true
		sparks.append({"a":a,"b":metal.pos,"born":age})
		note("conducting_shot",metal.id)


func advance(dt: float) -> void:
	super(dt)
	for q: Dictionary in pockets:
		if not q.has("next"):
			q["next"] = float(q.born)+Tuning.f("combo.time_arc.tick_s")
		if age>=float(q.next):
			q.next = age+Tuning.f("combo.time_arc.tick_s")
			_tick(q)
	sparks = sparks.filter(func(arc):return age-float(arc.born)<float(cfg.spark_s))


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	super(school,at,r,power,from)
	if retired or school!="earth":
		return
	for q: Dictionary in pockets:
		var a := closest(q,at)
		if at.distance_to(a)<=float(q.r)+r and sees(at,a):
			q["grounded"] = true
			note("grounded",at)


func active() -> bool:
	return super() or not sparks.is_empty()


func clear_objects() -> void:
	sparks.clear()
	clocks.clear()
	tapped.clear()
	charged.clear()


func picture(out: Array,t: float) -> void:
	# The two electrodes go dark as soon as the field is grounded.
	if spec.form=="wall" and not retired:
		var across := flat_aim().cross(UP)
		# The unpowered rods slide up during the warning. The current
		# between them only appears when the pocket actually opens.
		for site: Dictionary in sites:
			if site.open:
				continue
			var height := 1.49*clampf(age/maxf(0.01,float(site.ready)),0.28,1.0)
			for side: float in [-1.0,1.0]:
				var foot: Vector3 = site.at+across*side*0.42+UP*0.30
				Ink.line(out,foot,foot+UP*height,0.148,Art.HONEY,0.31)
				out.append(VoxelShape.cube(foot+UP*height,0.219,SUN,0.57))
		for field: Dictionary in pockets:
			if field.get("grounded",false):
				continue
			var centre: Vector3 = field.a+UP*0.19
			for pole: float in [-1.0,1.0]:
				var rod := across*pole
				var base := centre+rod*0.42-UP*0.86
				var tip := base+UP*1.49
				Ink.line(out,base,tip,0.114,Art.HONEY,0.53)
				out.append(VoxelShape.cube(tip,0.188,SUN,0.97))
				var zig := tip-rod*0.32-UP*0.43
				var zag := zig+rod*0.21-UP*(0.06+0.035*sin(t*8.1))
				Ink.line(out,tip,zig,0.12,SUN,0.95)
				Ink.line(out,zig,zag,0.113,Art.WHITE,0.93)
				Ink.line(out,zag,centre-UP*0.59,0.122,SUN,0.96)
	for q: Dictionary in pockets:
		if q.get("grounded",false):
			continue
		for j in 5:
			var d := flat_aim().rotated(UP,TAU*j/5.0+t*0.61)
			var p: Vector3 = q.a+d*float(q.r)*0.73
			var elbow := p-UP*0.31-d.cross(UP)*0.17
			Ink.line(out,p-UP*0.72,elbow,0.073,paint_edge,0.63)
			Ink.line(out,elbow,p+UP*0.24,0.073,SUN,0.89)
			Ink.line(out,p+UP*0.24,p+UP*0.63-d*0.22,0.055,Art.HONEY,0.81)
	for arc: Dictionary in sparks:
		var last: Vector3 = arc.a
		var axis: Vector3 = flat_aim().cross(UP)
		for n in 9:
			var u := (n+1)/9.0
			var a: Vector3 = arc.a.lerp(arc.b,u)+(axis*sin(n*2.31+t*8.7)+UP*cos(n*1.64+t*7.5))*0.167*sin(u*PI)
			Ink.line(out,last,a,0.065,SUN if n%2 else Art.WHITE,1.08)
			if n%3==1:
				Ink.line(out,a,a+axis*0.14+UP*0.11,0.042,paint_edge,0.93)
			last = a

extends "res://scripts/duel/pairs/amber_window.gd"
## Observe actual external cuts before the impact queue settles.
## A blue robe is not a wound. Old wounds keep clotting naturally.
const KEY := &"ord_hanging_drops"
const RED := Color("c70f3f")
const RUBY := Color("ff4f5b")
var trails := {}
var sampled_cuts := {}
var beads := []
var sampled := {}
var next_search := 0.0


func start() -> void:
	accent = RUBY
	paint_edge = RED
	super()


func _sample(f: Fighter,p: VoxelPart,q: Dictionary) -> void:
	if not _live(p) or p.fighter!=f or not _allowed(f) or sampled.has(f.get_instance_id()):
		return
	var id := f.get_instance_id()
	sampled[id] = true
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p,float(cfg.damp_w))
		note("soaked",id)
	var wounds := []
	for part: VoxelPart in Suture.wounds(f):
		if part.bleed+part.artery<=0.0 or SpellHits.cauterized(part) or part.has_meta(KEY):
			continue
		wounds.append(part)
		sampled_cuts[part.get_instance_id()] = {"skin":part.bleed,"artery":part.artery,
			"order":int(part.get_meta(&"life_cut_order",0))}
		part.set_meta(KEY,self)
	if wounds.is_empty():
		note("clean",id)
		return
	trails[id] = {"f":f,"parts":wounds,"zone":q.id,"next":age,"i":0}
	note("opened",wounds.size())


func prepare(f: Fighter,p: VoxelPart,_h: HitEvent,_axis: Vector3,_k: float,q: Dictionary) -> void:
	_sample(f,p,q)


func _inside(f: Fighter) -> bool:
	if retired or not _allowed(f):
		return false
	for q: Dictionary in pockets:
		if occupied(f,q):
			return true
	return false


func flow_here(part: VoxelPart,base: float,skin := -1.0,arterial := -1.0) -> float:
	if retired or not _live(part) or not is_instance_valid(part.fighter) or part.get_meta(KEY,null)!=self:
		return base
	var f: Fighter = part.fighter
	var row: Dictionary = trails.get(f.get_instance_id(),{})
	if row.is_empty() or not row.parts.has(part) or not _inside(f) or SpellHits.cauterized(part):
		return base
	var cut: Dictionary = sampled_cuts.get(part.get_instance_id(),{})
	if cut.is_empty() or int(part.get_meta(&"life_cut_order",0))!=int(cut.order):
		return 0.0
	# The ordinary step has already accounted for frost and clotting.
	# Compute a competing total only for the original, exposed wound.
	if skin<0.0:
		skin = part.bleed
	if arterial<0.0:
		arterial = part.artery
	var exposed := base
	if part.has_meta(&"chilblain_hold"):
		var seal: Variant = part.get_meta(&"chilblain_hold")
		if is_instance_valid(seal):
			exposed = clampf(float(seal.chilled_flow(part,skin,arterial)),0.0,base)
	cut.skin = minf(skin,float(cut.skin))
	cut.artery = minf(arterial,float(cut.artery))
	var old := clampf(float(cut.skin)+float(cut.artery)-(base-exposed),0.0,exposed)
	if old<=0.0:
		return exposed
	if age>=float(row.next) and beads.size()<int(cfg.max_beads):
		row.next = age+float(cfg.drop_s)
		var x := flat_aim().cross(UP)
		var pos := part.global_position+x*(0.27*cos(float(row.i)*2.4))+UP*(0.1+0.095*sin(float(row.i)*1.6))
		if not sees(part.global_position,pos):
			pos = part.global_position
		row.i = int(row.i)+1
		beads.append({"from":pos,"at":pos,"born":age,"fall":-1.0,"floor":-1.0,"w":clampf(0.07+base*0.013,0.075,0.117)})
		note("beads",beads.size())
	return exposed+old*(Tuning.f("blades.serrated_bleed_mult")-1.0)


func _release(q: Dictionary,p: VoxelPart) -> void:
	q.parts.erase(p)
	if is_instance_valid(p) and p.has_meta(KEY) and p.get_meta(KEY)==self:
		p.remove_meta(KEY)


func _unwind() -> void:
	for id: int in trails.keys():
		var q: Dictionary = trails[id]
		for p: Variant in q.parts.duplicate():
			if not is_instance_valid(p):
				q.parts.erase(p)
				continue
			if not is_instance_valid(q.f) or p.fighter!=q.f or not _inside(q.f) or not Suture._open(p) or SpellHits.cauterized(p):
				_release(q,p)
		if q.parts.is_empty():
			trails.erase(id)
	for b: Dictionary in beads:
		if float(b.fall)>=0.0:
			continue
		var suspended := false
		for zone: Dictionary in pockets:
			var a := closest(zone,b.from)
			if b.from.distance_to(a)<=float(zone.r)+0.28 and sees(a,b.from):
				suspended = true
				break
		if not suspended:
			b.fall = age
			note("released",b.at)


func _drop(b: Dictionary) -> void:
	var elapsed := age-float(b.fall)
	if elapsed>float(cfg.trail_s):
		beads.erase(b)
		return
	if float(b.floor)>=0.0:
		return
	var next: Vector3 = b.from-UP*(4.9*elapsed*elapsed)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(b.at,next,MASK))
	if hit.is_empty():
		b.at = next
		return
	b.at = hit.position+hit.normal*0.036
	b.floor = age
	note("fallen",b.at)


func advance(dt: float) -> void:
	super(dt)
	if not pockets.is_empty() and age>=next_search:
		next_search = age+float(cfg.scan_s)
		for f: Fighter in others():
			if not _allowed(f) or sampled.has(f.get_instance_id()):
				continue
			for q: Dictionary in pockets:
				if occupied(f,q):
					_sample(f,f.torso,q)
					break
	_unwind()
	for b: Dictionary in beads.duplicate():
		if float(b.fall)>=0.0 and age>float(b.fall):
			_drop(b)


func _mend(at: Vector3,r: float,fire: bool) -> void:
	for q: Dictionary in trails.values():
		for p: Variant in q.parts.duplicate():
			if not is_instance_valid(p) or p.global_position.distance_to(at)>r+0.23 or not sees(at,p.global_position):
				continue
			if Suture.close(p):
				_release(q,p)
				note("seared" if fire else "healed",at)


func flame(at: Vector3,r: float) -> void:
	_mend(at,r,true)


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	if school=="life":
		_mend(at,r,false)
	super(school,at,r,power,from)
	if school=="chaos":
		_unwind()


func active() -> bool:
	return super() or not beads.is_empty() or not trails.is_empty()


func clear_objects() -> void:
	for q: Dictionary in trails.values():
		for p: Variant in q.parts.duplicate():
			if is_instance_valid(p):
				_release(q,p)
	trails.clear()
	sampled_cuts.clear()
	beads.clear()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall" and not retired:
		# Tapered pendants hang at alternating heights from the active clock line.
		var across := flat_aim().cross(UP)
		for i in sites.size():
			var pivot: Vector3 = sites[i].at+UP*2.37
			Ink.line(out,pivot-across*0.41,pivot+across*0.41,0.108,Art.HONEY,0.86)
			var bulb := pivot-UP*(0.48 if i%2 else 1.48)+across*(0.062*sin(t*3.0+i))
			Ink.line(out,pivot,bulb,0.081,RED,0.63)
			for j in 5:
				var w := 0.12+j*0.063
				out.append(VoxelShape.cube(bulb+UP*(0.41-j*0.108),w,RED if j<3 else RUBY,0.72))
			out.append(VoxelShape.cube(bulb-UP*0.229,0.173,Art.HONEY,0.92))
	for q: Dictionary in pockets:
		var a: Vector3 = q.a
		for n in 7:
			var d := flat_aim().rotated(UP,n*TAU/7.0+t*0.61)
			var stem := a+d*float(q.r)*0.68
			Ink.line(out,stem+UP*0.43,stem-UP*0.09,0.039,RED,0.74)
			out.append(VoxelShape.cube(stem-UP*0.11,0.111,RUBY,0.95))
	for q: Dictionary in beads:
		var a: Vector3 = q.at
		var w := float(q.w)
		if float(q.floor)>=0.0:
			for n in 5:
				var d := flat_aim().rotated(UP,2.41*n)
				out.append(VoxelShape.cube(a+d*w*0.56,w*0.66,RED if n%2 else RUBY,0.28))
		else:
			out.append(VoxelShape.cube(a,w,RED,0.65))
			out.append(VoxelShape.cube(a+UP*w*0.7,w*0.51,RUBY,1.17))
			out.append(VoxelShape.cube(a+UP*w*1.24,w*0.37,Art.HONEY,1.14))

extends "res://scripts/duel/pairs/razor.gd"
## Ice then Blades. One white edge on a fast triangular shard. Nothing
## here creates a freeze or holds back bleeding. Ice must already be on
## the part when the edge touches AND when its delayed score opens.
const Glass := preload("res://scripts/duel/pairs/glass_cut_art.gd")
var scores := []
var teeth := []
var _waiting := {}
var _dull := false
var _spent := false
var _sawing := Vector3.INF
var _held_s := 0.0


func release_look() -> Dictionary:
	return {"chunks":[Glass.BLUE,Glass.ICE],"sparks":[Glass.WHITE,Glass.FLASH],"light":Glass.ICE,"n":13}


func _impact_colors() -> Array: return [Glass.BLUE,Glass.ICE,Glass.WHITE]
func _flash() -> Dictionary: return {"kind":"smoulder","climb_s":0.05,"burn_s":0.14,"linger_s":0.18}


# A blade of ice is spent as a cut. Do not lay ordinary frost on the
# part or floor just before testing whether it was already frozen.
func meets() -> bool: return false


func busy() -> bool:
	return super() or not scores.is_empty() or (not _waiting.is_empty() and is_instance_valid(court.hits) and court.hits.size() > 0)


func _send(at: Vector3, way: Vector3, k: float, turn := 0.0, speed := -1.0) -> void:
	var edge := {"sharp":true}
	var p := throw_body("ice",budget*k,_meets.bind(k,turn),Glass.flying.bind(turn,by_size("half_m"),edge),at,way,speed if speed > 0.0 else by_size("speed_mps"))
	if p == null:
		return
	p.hits = 1
	p.kind = "cut"
	p.set_meta(&"range_from",at)
	p.set_meta(&"glass_edge",edge)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	_dull = p.has_meta(&"blunted")
	super(p,hit,k,turn)
	_dull = false


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if not is_instance_valid(p) or p.missing or p.severed:
		return
	var cut := float(share.get("blades",0.0))
	var ratio := cut/maxf(0.001,cut+float(share.get("ice",0.0)))
	var max_j := float(cfg.head_cap_J if p == f.head else cfg.score_cap_J)
	# The normal cut is shallow even on a warm head. Only a previous
	# freeze can qualify for the delayed, separate break below.
	var depth := k*minf(1.0,float(cfg.point_k)+ratio)
	if _dull:
		depth *= float(cfg.blunt_k)
	super(f,p,at,way,minf(depth,max_j/maxf(0.001,budget)),turn)


func _prepare(h: HitEvent) -> void:
	h.set_meta(&"pair","ice+blades")
	h.set_meta(&"bone_safe",true)
	h.can_sever = false


static func qualifies(p: VoxelPart, size: int, form: String, sharp: bool) -> bool:
	if not sharp or size < Tuning.i("blades.sever_size") or form not in ["bolt","nova"]:
		return false
	if not is_instance_valid(p) or p.severed or p.missing or p.stone or p.frozen_until <= VoxelPart.clock():
		return false
	var f := p.fighter as Fighter
	return is_instance_valid(f) and f.alive and not f is Creature and not f.untouchable and p != f.torso and p.parent_part != null


func strike(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "cut", heat := 0.0) -> HitEvent:
	var eligible: bool = qualifies(part,spec.size_class,spec.form,not _dull) and get_meta(&"rolled_receipt","")!="chaos+blades"
	var h := super(f,part,at,way,J,school,kind,heat)
	if h != null:
		if not f is Creature:
			_waiting[part.get_instance_id()] = true
		h.set_meta(&"can_score",eligible)
		if part == f.head or part == f.torso:
			h.set_meta(&"depth_k",minf(float(cfg.core_depth),by_size("depth")))
	return h


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if int(h.get_meta(&"razor",-1)) != cast_id:
		return
	_waiting.erase(p.get_instance_id())
	if res.is_empty() or not f.alive or p.severed or p.missing:
		return
	_mark(p,h)


func _on_beast(p: VoxelPart, h: HitEvent) -> void:
	_mark(p,h)


func _mark(p: VoxelPart, h: HitEvent) -> void:
	var f: Fighter = p.fighter
	var anchor := Lodged.new(f,p,h.point,h.normal)
	if not anchor.holds():
		return
	var axis := SpellHits.edge_line(h,-h.normal)
	var cold := p.frozen_until > VoxelPart.clock()
	var snap := not _spent and cold and bool(h.get_meta(&"can_score",false))
	scores.append({"on":anchor,"axis":anchor.part.global_basis.inverse()*axis,"h":h,"p":p,
		"f":f,"t":0.0,"cold":cold,"snap":snap})
	if snap:
		note("warning",p.part_name)
	if cold:
		cue("brand_clang",h.point)
	note("line",p.part_name)


func _snap(s: Dictionary) -> void:
	s.snap = false
	var h: HitEvent = s.h
	var f: Fighter = s.f
	var p: VoxelPart = s.p
	if get_meta(&"rolled_receipt","")=="chaos+blades" or _spent or not home.can_hit(f) or SpellHits.severed_once(h) or not qualifies(p,spec.size_class,spec.form,true):
		return
	_spent = true
	_cast["severed_part"] = String(p.part_name)
	h.set_meta(&"severed_part",String(p.part_name))
	var axis: Vector3 = s.on.part.global_basis*s.axis
	var point: Vector3 = s.on.at()
	f.detach_limb(p,{"severed":[],"removed":[]},true)
	SpellHits.send_off(p,{"axis":axis,"dir":h.velocity.normalized()})
	splash(point,-h.velocity.normalized(),18,2.7,0.071,_impact_colors(),0.8,1.0)
	cue("ice_crack",point)
	note("snapped",p.part_name)


func wall() -> void:
	super()
	var w := spec.radius_m*float(cfg.wall_k)*2.0/maxi(1,int(cfg.wall_n)-1)
	for i in posts.size():
		var h := float(cfg.wall_high_m)*(1.0 if i % 2 == 0 else 0.68)
		teeth.append({"at":posts[i],"height":h,"width":w,"turn":1.0 if i % 2 else -1.0,"body":null})


# Real triangular prisms leave low notches instead of an invisible box
# over the gaps. A tooth does not rise through a wizard standing over it.
func _stand(s: Dictionary) -> void:
	for f: Fighter in others()+[source]:
		if is_instance_valid(f) and flat_gap(f,s.at) < float(s.width)*0.64+0.39:
			return
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	var hull := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	var w := float(s.width)*0.5
	for z in [-0.088,0.088]:
		pts.append(Vector3(-w,0.0,z))
		pts.append(Vector3(w,0.0,z))
		pts.append(Vector3(w*float(s.turn)*0.81,s.height,z))
	hull.points = pts
	var shape := CollisionShape3D.new()
	shape.shape = hull
	body.add_child(shape)
	add_child(body)
	body.global_transform = Transform3D(Basis(flat_aim().cross(UP),UP,-flat_aim()),s.at)
	s.body = body


func _curtain() -> void:
	if age < float(cfg.stand_s):
		return
	for s: Dictionary in teeth:
		if s.body == null:
			_stand(s)
		for f: Fighter in others():
			if struck.has(f.get_instance_id()) or flat_gap(f,s.at) > float(cfg.wall_half_m):
				continue
			var way := flat_aim()
			if way.dot(f.torso.global_position-s.at) < 0.0:
				way = -way
			var from: Vector3 = s.at+UP*float(s.height)*0.52+way*0.118
			var part := brushes(f,from,float(cfg.wall_half_m)) if f is Creature else f.torso
			if part == null or absf(from.y-part.global_position.y) > 1.05 or not sees(from,part.global_position):
				continue
			_slice(f,part,skin_at(f,from),way,1.0,-PI/6.0+float(s.turn)*0.72)


func _remove_tooth(s: Dictionary) -> void:
	if is_instance_valid(s.body):
		s.body.collision_layer = 0
		s.body.queue_free()
	posts.erase(s.at)
	teeth.erase(s)


## Saw a gap through the physical wall, leaving the two flanks standing.
func _split(dt: float) -> void:
	if saw.is_empty() or saw.hit.is_empty() or saw.hit.get("fighter") != null:
		_held_s = 0.0
		return
	var at: Vector3 = saw.hit.at
	if not _sawing.is_finite() or _sawing.distance_to(at) > 0.36:
		_sawing = at
		_held_s = 0.0
	_held_s += dt
	if _held_s < float(cfg.split_s):
		return
	_held_s = 0.0
	var col: Variant = saw.hit.get("collider")
	if not is_instance_valid(col):
		return
	var wall: Node = col.get_parent()
	if wall == null or not wall in home._alive() or wall.spec.form != "wall" or "ice" not in [wall.spec.subject,wall.spec.payload]:
		return
	wall.shatter(at,float(cfg.split_m))
	note("split",at)
	cue("ice_crack",at)


func work(dt: float) -> void:
	super(dt)
	if posts.is_empty():
		for s: Dictionary in teeth.duplicate():
			_remove_tooth(s)
	if spec.form == "beam":
		_split(dt)
	for s: Dictionary in scores.duplicate():
		s.t += dt
		if retired or not s.on.holds() or not s.f.alive or float(s.t) >= float(cfg.line_s):
			scores.erase(s)
		elif s.snap and float(s.t) >= float(cfg.warn_s):
			_snap(s)


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r+p.radius and sees(at,p.pos):
			p.state = SolidPieces.GONE
			splash(p.pos,UP,10,2.2,0.049,[Glass.ICE,Glass.BLUE],0.13,1.0)
			note("melted")
	for s: Dictionary in scores:
		if s.on.holds() and s.on.at().distance_to(at) < r+0.08 and sees(at,s.on.at()):
			s.snap = false
			s.cold = false
			s.p.frozen_until = 0.0
			s.p.spots = s.p.spots.filter(func(spot): return spot.kind != "frost")
			if is_instance_valid(Matter.current):
				Matter.current.add_part(s.p,"cold",-1.5)
			note("spared",s.p.part_name)
	for s: Dictionary in teeth.duplicate():
		if near_flat(at,s.at,r):
			_remove_tooth(s)
			note("melted")


func felt(school: String, at: Vector3, r: float, _energy: float, _away: Vector3) -> void:
	if school != "earth":
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.has_meta(&"blunted") or p.pos.distance_to(at) > r+p.radius or not sees(at,p.pos):
			continue
		p.set_meta(&"blunted",true)
		var edge: Dictionary = p.get_meta(&"glass_edge")
		edge.sharp = false
		splash(p.pos,UP,8,1.86,0.055,_impact_colors(),0.42)
		cue("brand_clang",p.pos)
		note("blunted")


func paint(out: Array) -> void: Glass.paint(self,out)


func glows() -> Array:
	var out := []
	for s: Dictionary in scores:
		if s.on.holds() and s.cold:
			out.append({"at":s.on.at(),"c":Glass.WHITE,"e":1.5,"r":0.72})
	if not teeth.is_empty():
		out.append({"at":teeth[teeth.size() >> 1].at+UP,"c":Glass.ICE,"e":1.44,"r":2.1})
	return out

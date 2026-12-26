extends "res://scripts/duel/pairs/razor.gd"
## Blades then Ice. An immediate white seam. Fire is safe. A separate,
## sufficiently heavy blow on that same limb can snap it at the joint.
const Seam := preload("res://scripts/duel/pairs/frost_seam.gd")
const Hoar := preload("res://scripts/duel/pairs/frost_edge.gd")
var _locks := {}
var _dry := false
var _pending := {}


func busy() -> bool:
	# A sprung rune spends its visible trap before the queued cuts land.
	# Keep their owner alive through both shin contacts, even in headless
	# rooms where no splash particles remain to keep the cast on screen.
	return super() or (not _pending.is_empty() and is_instance_valid(court.hits) and court.hits.size() > 0)


func release_look() -> Dictionary:
	return {"chunks":[Art.GOLD,Hoar.ICE],"sparks":[Hoar.SNOW,Hoar.BLUE],"light":Hoar.ICE,"n":12}


func _drawing() -> Callable: return Hoar.flying
func _impact_colors() -> Array: return [Art.GOLD,Art.HOT] if _dry else [Hoar.ICE,Hoar.SNOW]


func _flash() -> Dictionary:
	if _dry:
		return {"kind":"plaster","colors":[Art.GOLD,Art.HOT],"fill":0.05,"burn_s":0.12,"linger_s":0.26}
	return {"kind":"plaster","colors":_impact_colors(),"fill":0.07,"size":0.042,"climb_s":0.11,
		"burn_s":0.19,"linger_s":0.42,"emit":1.0,"top":0.7}


func nova() -> void:
	super()
	fan = feet_point()+UP*float(cfg.knee_m)


func _send(at: Vector3, way: Vector3, k: float, turn := 0.0, speed := -1.0) -> void:
	var count := thrown.size()
	super(at,way,k,turn,speed)
	if thrown.size() > count:
		thrown.back().set_meta(&"edge_turn",turn)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	_dry = p.has_meta(&"bare_edge")
	super(p,hit,k,turn)
	_dry = false


func _on_prop(b: Breakable, at: Vector3) -> void:
	if _dry and not stuck.is_empty() and stuck.back().b == b:
		stuck.back().bare = true
	if not _dry and is_instance_valid(Matter.current):
		Matter.current.contact_prop(b,at,"ice")


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	# The low ring catches a knee. A snare splits one blade's budget between
	# both shins. They share a single joint lock and a single recoil.
	if not f is Creature and spec.form in ["rune","nova"]:
		var legs := RuneTrap.shins_of(f)
		if not legs.is_empty():
			legs.sort_custom(func(a: VoxelPart,b: VoxelPart): return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
			var n := legs.size() if spec.form == "rune" else 1
			for i in n:
				var shin: VoxelPart = legs[i]
				if sees(trap.at+UP*0.18 if spec.form == "rune" else fan,shin.global_position):
					super(f,shin,shin.global_position,way,k/n,turn)
			return
	super(f,p,at,way,k,turn)


func strike(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "cut", heat := 0.0) -> HitEvent:
	var flow := Vector2(part.bleed,part.artery)
	var h := super(f,part,at,way,J,school,kind,heat)
	if h != null:
		h.set_meta(&"seam_flow",flow)
		if not f is Creature:
			_pending[part.get_instance_id()] = true
	return h


func _prepare(h: HitEvent) -> void:
	if spec.form in ["rune","wall","raise","imbue"]:
		h.can_sever = false
	if _dry:
		h.set_meta(&"bare_edge",true)


func _on_beast(p: VoxelPart, h: HitEvent) -> void:
	_on_body(h,p)


func _on_body(h: HitEvent, p: VoxelPart) -> void:
	if retired or h.has_meta(&"bare_edge") or p.stone or not home.can_hit(p.fighter):
		return
	if p.has_meta(Seam.MARK):
		for s: Seam in seams:
			if s.part == p and s.valid():
				s.trace(h)
		return
	var f: Fighter = p.fighter
	var strength := clampf(float(share.get("ice",0.0)),0.0,1.0)
	var seconds := lerpf(float(cfg.min_s),float(cfg.max_s),strength) * float(home.room.dazes(f))
	var lock := not _locks.has(f) and not Knockback.guarded(f) and RuneTrap.claim_control(f,seconds)
	var seam := Seam.new(p,h,seconds,lock)
	seams.append(seam)
	if lock:
		_locks[f] = true
		note("locked",p.part_name)
		if f is Creature:
			f.stagger = maxf(f.stagger,seconds*float(cfg.beast_k))
	cue("ice_crack",h.point)
	note("frozen",p.part_name)


func _landed(h: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary) -> void:
	if int(h.get_meta(&"razor",-1)) == cast_id:
		_pending.erase(part.get_instance_id())
		super(h,f,part,res)
		return
	if res.is_empty() or res.get("clot",false) or f is Creature or not is_instance_valid(part) or part.severed or part.missing or not home.can_hit(f):
		return
	for s: Seam in seams:
		if s.part != part or not s.valid() or s.t < float(cfg.show_s):
			continue
		if not Seam.breaks(h,part == f.torso,part == f.head,cfg):
			return
		# HitQueue has already applied the second impact. Share its real
		# sever record and result, with no extra hit, force or damage budget.
		h.set_meta(&"severed_part",String(part.part_name))
		if h.has_meta(&"cast"):
			SpellHits.spell_state(h)["severed_part"] = String(part.part_name)
		var pieces: Dictionary = res if res.has("severed") else {"severed":[],"removed":[]}
		var point := s.on.at()
		_end(s,"snapped",true)
		f.detach_limb(part,pieces,true)
		SpellHits.send_off(part,{"dir":h.velocity.normalized(),"axis":SpellHits.edge_line(h,-h.normal)})
		cue("ice_crack",point)
		return


func _end(s: Seam, why: String, discard := false) -> void:
	if not seams.has(s):
		return
	seams.erase(s)
	if s.valid() and s.on.holds():
		splash(s.on.at(),s.on.out(),12,2.5,0.049,_impact_colors(),0.6)
	s.finish(discard)
	note(why)


func work(dt: float) -> void:
	super(dt)
	for s: Seam in seams.duplicate():
		s.t += dt
		if not s.valid() or not s.on.holds():
			_end(s,"lost")
		elif retired or s.t >= s.life or (s.locked and not s.body is Creature and s.part.frozen_until <= VoxelPart.clock()):
			_end(s,"thawed")


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"bare_edge") and p.pos.distance_to(at) <= r+p.radius and sees(at,p.pos):
			p.set_meta(&"bare_edge",true)
			for child in get_children():
				if child is Carrier and child.piece == p:
					child.paint = Hoar.flying.bind(float(p.get_meta(&"edge_turn",0.0)),by_size("half_m"),true)
			splash(p.pos,UP,10,1.7,0.04,_impact_colors(),0.4)
			note("stripped")
	for s: Seam in seams.duplicate():
		if s.valid() and s.on.holds() and s.on.at().distance_to(at) <= r+s.span and sees(at,s.on.at()):
			_end(s,"melted")


func _exit_tree() -> void:
	for s: Seam in seams:
		s.finish()
	super()


func ice_points() -> Array:
	var points := []
	for s: Seam in seams:
		if s.valid() and s.on.holds():
			points.append(s.on.at())
	return points


func paint(out: Array) -> void:
	Hoar.paint(self,out)


func glows() -> Array:
	var out := []
	for at: Vector3 in ice_points():
		out.append({"at":at,"c":Hoar.ICE,"e":1.25,"r":1.05})
	if hunt.is_finite():
		out.append({"at":hunt+UP,"c":Hoar.ICE,"e":1.58,"r":1.9})
	if not posts.is_empty():
		out.append({"at":posts[posts.size() >> 1]+UP,"c":Hoar.ICE,"e":2.1,"r":2.7})
	return out

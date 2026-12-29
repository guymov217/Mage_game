extends "res://scripts/duel/pairs/transmute_cast.gd"
## Whole-piece contact sheds powder into the world, never into a moving
## aura. Either side can spend its fuel. Light only opens the view.
const Coal := preload("res://scripts/duel/pairs/charcoal_piece.gd")
const Cut := preload("res://scripts/duel/pairs/cut_panel.gd")
const Powder := preload("res://scripts/duel/pairs/powder_bank.gd")
const Art := preload("res://scripts/duel/pairs/powder_art.gd")
const Mask := preload("res://scripts/duel/pairs/mist_glass.gd")
var coals := []
var clouds := []
var veils := {}
var veiled := {}
var blasted := {}
var next_read := 0.0
var banks := []
var catching := false


func start() -> void:
	court.hits.landed.connect(_tap_coal)
	super()


func release_look() -> Dictionary:
	return {"chunks":Coal.COAL,"sparks":[Coal.BRASS],"light":Color.BLACK,"n":14}


func _send(goal: Vector3,fraction: float) -> void:
	Bead.cast(self,goal,_arrive,fraction,Coal.COAL[0])


func _tap_coal(h: HitEvent,f: Fighter,p: VoxelPart,_outcome: Dictionary) -> void:
	Coal.hit(self,h,f,p)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func dress(q: Dictionary) -> void:
	Coal.bind_piece(self,q.f,q.p,q.p.to_global(q.lp),true,q.cell)


func _cloud(at: Vector3,r: float) -> void:
	if retired or clouds.size() >= 12 or not at.is_finite():
		return
	var q := {"at":at,"r":minf(r,Tuning.f("combo.charcoal.dust_radius")),"born":age,"armed":age,
		"end":age+float(cfg.smoke_s),"clear":false}
	clouds.append(q)
	note("dust",at)
	if clouds.size()==1:
		cue("mud_out",at)


func _arrive(piece: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or hit.get("curtain",false) or not hit.get("first",false):
		return
	piece.state = SolidPieces.GONE
	if piece.ward_hit or hit.get("ward",false):
		note("ward")
		return
	var at: Vector3 = hit.at
	var scale_k := 0.68 if spec.form=="burst" else 1.0
	if is_instance_valid(hit.get("fighter")):
		if not _impact(hit.fighter,hit.part,at,hit.dir,scale_k,false):
			return
	else:
		var b := SolidPieces.breakable_of(hit.get("collider"))
		if is_instance_valid(b) and not b.broken:
			obstacle(b,at,hit.normal,hit.dir)
		if hit.normal.y>0.62:
			at += UP*0.83
		else:
			at += hit.normal*0.13
	_cloud(at,Tuning.f("combo.charcoal.dust_radius")*sqrt(scale_k))


func obstacle(b: Breakable,at: Vector3,_n: Vector3,d: Vector3) -> void:
	if retired or b.broken or b.carrying or b.family=="tile" or b.get_meta("tag","")=="floor":
		return
	# One removable outer chunk or a single small standing piece.
	var cells := Cut.take(self,Cut.cut(b,at,d,Tuning.f("alchemy.disc_m"),1,false))
	if cells.is_empty():
		return
	if Cut.remove(self,cells)>0:
		splash(at,UP,14,1.28,0.058,Coal.COAL)
		note("powdered",at)
	Cut.release(self,cells)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	if is_instance_valid(jet.hit.get("fighter")):
		var f: Fighter = jet.hit.fighter
		if not eligible(f) or warded(f,jet.dir,jet.to,"alchemy"):
			return
		_impact(f,jet.hit.part,jet.to,jet.dir,0.84,false)
	elif jet.hit.get("ward",false):
		return
	if _sampled:
		return
	_sampled = true
	var d: Vector3 = jet.dir
	var length: float = jet.from.distance_to(jet.to)
	var n := clampi(ceili(length/1.42),1,11)
	for i: int in n:
		var a: Vector3 = jet.to-d*(0.1+i*1.42)
		if a.distance_to(jet.from)>0.91 and sees(jet.from,a):
			_cloud(a,1.03)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not super(f,p,at,d,k,frozen):
		return false
	if spec.form in ["wall","raise","imbue"]:
		_cloud(at,1.37)
	return true


func present(q: Dictionary) -> void:
	if spec.form=="nova":
		for a: Vector3 in ring(9,float(cfg.nova_m)*0.66):
			_cloud(a+UP*0.97,1.39)
	elif spec.form=="rune":
		_cloud(q.at+UP*0.96,1.52)
	elif spec.form in ["wall","raise"]:
		q["charges"] = 2 if spec.form=="raise" else 1
		q["sample"] = age
		q["last"] = {}


func refresh(q: Dictionary,dt: float,read: bool) -> void:
	super(q,dt,read)
	if not read or not q.has("charges") or q.charges<=0 or age<float(q.sample):
		return
	var center: Vector3 = q.at+UP*1.03
	for piece: SolidPieces.Piece in court.solid.live():
		if not piece.in_flight() or q.last.has(piece.id) or piece.school in ["light","air"]:
			continue
		var pt := Geometry3D.get_closest_point_to_segment(center,piece.prev,piece.pos) if piece.prev!=piece.pos else piece.pos
		if pt.distance_to(center)<0.89 and sees(center,pt):
			q.last[piece.id] = true
			q.charges -= 1
			q.sample = age+0.24
			_cloud(center,1.33)
			note("shed_dust",piece.id)
			break


func travel(_dt: float) -> void:
	Coal.tick(self)
	Powder.tick(self)
	while not banks.is_empty() and age-float(banks.front().born)>0.51:
		banks.pop_front()


func extra() -> bool:
	return not coals.is_empty() or not clouds.is_empty() or not banks.is_empty() or not veils.is_empty()


func counter(at: Vector3,r: float) -> void:
	Coal.revert(self,at,r)
	gust(at,r)


func gust(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in clouds.duplicate():
		if Powder.overlap(self,q,at,r):
			clouds.erase(q)
			note("aired",q.at)
	Powder.release(self)


func flame(at: Vector3,r: float) -> void:
	Powder.ignite(self,at,r)


func spark(at: Vector3,r: float) -> void:
	Powder.ignite(self,at,r)


func shatter(_at: Vector3,_r: float) -> void: pass


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	if retired:
		return
	for q: Dictionary in clouds:
		var pt := a if a==b else Geometry3D.get_closest_point_to_segment(q.at,a,b)
		if Powder.overlap(self,q,pt,width):
			q.clear = true
			note("lit",q.at)
	Powder.release(self)


func obscures(a: Vector3,b: Vector3) -> bool:
	for q: Dictionary in clouds:
		var point := a if a==b else Geometry3D.get_closest_point_to_segment(q.at,a,b)
		if not q.clear and Powder.overlap(self,q,point,0.0):
			return true
	return false


func clear_all() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_tap_coal):
		court.hits.landed.disconnect(_tap_coal)
	Coal.clear(self)
	clouds.clear()
	banks.clear()
	Mask.release(self,true)


func paint(out: Array) -> void:
	Coal.paint(self,out)
	Art.paint(self,out)


func glows() -> Array:
	return []

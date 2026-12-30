extends "res://scripts/duel/pairs/relay_light.gd"
## One casting makes a secondary beam, then leaves a blind spot.
## The angle is driven by the contacted face, never a homing search.
const MirrorSkin := preload("res://scripts/duel/pairs/silver_skin.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
var skin := MirrorSkin.new()
var reply := {}
var tip_patch := {}


const FacetTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _facet_contacts := []


func _facet_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	FacetTrace.inlay_contact(h,f,p,res,self,_facet_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_facet_strike)
	add_to_group(&"ord_dark_wells")
	court.hits.landed.connect(_chip)
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[MirrorSkin.SILVER,MirrorSkin.BLACK],"sparks":[MirrorSkin.HOT],"light":MirrorSkin.SILVER,"n":14}


func _light_target(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func focus(hit: Dictionary,at: Vector3,dir: Vector3,k: float) -> void:
	if hit.is_empty() or hit.get("ward",false) or dir.is_zero_approx():
		return
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	var n: Vector3 = hit.get("n",-dir)
	if n.is_zero_approx():
		n = -dir
	var q := {}
	if is_instance_valid(f):
		if not _light_target(f) or not is_instance_valid(p) or p.fighter!=f or struck.has(f.get_instance_id()):
			return
		var h := skin_hit(f,p,dir,float(cfg.hit_k)*k,MirrorSkin.SILVER)
		if h==null:
			return
		h.heat = 0.2
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
		var cell := MirrorSkin.Forge.pick(f,p,at,float(cfg.patch_m)*f.S,false)
		q = skin.place(self,at+n*0.022,n,float(cfg.patch_m)*f.S,p,"thin",cell)
	else:
		var col: CollisionObject3D = hit.get("collider")
		var prop := SolidPieces.breakable_of(col) if is_instance_valid(col) else null
		q = skin.place(self,at+n*0.034,n,Tuning.f("alchemy.disc_m")*Tuning.f("combo.payload_share"),prop,"thin")
	if not q.is_empty() and not q.cold and not q.get("spent",false):
		q["spent"] = true
		skin.bank(self,self,at,dir,n,k)


func nova() -> void:
	super()
	var a := feet_point()
	if not a.is_finite():
		return
	for i in 6:
		var foot := ground(a+flat_aim().rotated(UP,TAU*i/6.0)*0.87+UP*0.23)
		if foot.is_finite() and sees(a+UP*0.45,foot+UP*0.076):
			skin.place(self,foot+UP*0.042,UP,0.59,null,"black")


func wall() -> void:
	super()
	for base: Vector3 in posts:
		skin.place(self,base+UP*0.97,-flat_aim(),0.72,null,"thin")


func rune() -> void:
	super()
	if not trap.is_empty():
		skin.place(self,trap.at+UP*0.073,UP,0.82,null,"tile")


func raise() -> void:
	super()
	if lamp.is_finite():
		skin.place(self,lamp,-flat_aim(),0.43,null,"prism")


func imbue() -> void:
	super()
	tip_patch = skin.place(self,ev.tip,flat_aim(),0.255,null,"tip")


func palm(_dt: float,_last: Vector3,tip: Vector3) -> void:
	if not tip_patch.is_empty():
		tip_patch.at = tip
		tip_patch.n = flat_aim()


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


func find_path(_ray: Node,a: Vector3,b: Vector3,flash := false) -> Dictionary:
	return skin.nearest(self,a,b,flash)


func consume_path(ray: Node,lens: Dictionary) -> void:
	skin.release(self,ray,lens)


func _chip(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	skin.chip(self,h,f,p,res)


func _clear_silver() -> void:
	if is_inside_tree() and is_in_group(&"ord_dark_wells"):
		remove_from_group(&"ord_dark_wells")
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_chip):
		court.hits.landed.disconnect(_chip)
	skin.plates.clear()
	skin.streaks.clear()


func unmake(at: Vector3,r: float) -> void:
	skin.reverse(self,at,r,false)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if not retired and school in ["alchemy","sound"]:
		skin.reverse(self,at,r,school=="sound")


func work(dt: float) -> void:
	super(dt)
	if not retired:
		_answer()
		skin.update(self)


func busy() -> bool:
	return super() or not reply.is_empty() or not skin.plates.is_empty() or not skin.streaks.is_empty()


func retire() -> void:
	_clear_silver()
	tip_patch.clear()
	reply.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	FacetTrace.facets(self,out,_facet_contacts,6,Color("68ccef"),Color("fefaf2"))
	paint_light(out,MirrorSkin.SILVER)
	skin.paint(self,out)

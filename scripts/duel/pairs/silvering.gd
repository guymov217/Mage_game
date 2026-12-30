extends "res://scripts/duel/pairs/transmute_cast.gd"
## Keep the mirror in local space. Its owner may move, turn, take off
## the piece or shatter it. It never turns into Glance's black patch.
const MirrorSkin := preload("res://scripts/duel/pairs/silver_skin.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Glare := preload("res://scripts/duel/pairs/glare_flash.gd")
var skin := MirrorSkin.new()
var shade_spots := []


const FacetTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _facet_contacts := []


func _facet_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	FacetTrace.inlay_contact(h,f,p,res,self,_facet_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_facet_strike)
	add_to_group(&"ord_dark_wells")
	court.hits.landed.connect(_chip)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Color("ffd257"),MirrorSkin.SILVER],"sparks":[MirrorSkin.HOT],"light":MirrorSkin.SILVER,"n":12}


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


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


func _dazzle(a: Vector3) -> void:
	for shadow: Dictionary in shade_spots:
		if age<float(shadow.end) and a.distance_to(shadow.at)<=float(shadow.r) and sees(a,shadow.at):
			note("dim",a)
			return
	for f: Fighter in others():
		if not eligible(f):
			continue
		Glare.flash(self,a,float(cfg.flash_m),float(cfg.blind_s)*Tuning.f("combo.payload_share"),1.0,false,f)
	for other: Node in home._alive():
		if other!=self and not other.retired and other.has_method(&"lit_segment"):
			other.lit_segment(a,a+UP*0.42,0.73,null)
	cue("snow_glint",a)
	splash(a,UP,9,2.12,0.061,[MirrorSkin.SILVER,MirrorSkin.HOT],0.64)
	note("gleam",a)


func dress(q: Dictionary) -> void:
	if not eligible(q.f):
		return
	var p: VoxelPart = q.p
	var point := p.to_global(q.lp)
	var cell := Plate.pick(q.f,p,point,float(cfg.plate_m)*float(q.f.S),false)
	var n: Vector3 = -q.d
	var r := maxf(p.half_ext.length(),float(cfg.plate_m)*float(q.f.S))
	var face := skin.place(self,point+n*0.024,n,r,p,"silver",cell)
	if not face.is_empty():
		note("piece",p)
		_dazzle(face.at)


func pave(_piece: SolidPieces.Piece,hit: Dictionary) -> bool:
	var col: CollisionObject3D = hit.get("collider")
	var prop := SolidPieces.breakable_of(col) if is_instance_valid(col) else null
	if is_instance_valid(prop):
		return true
	var n: Vector3 = hit.normal
	var a: Vector3 = hit.at+n*0.047
	if not skin.place(self,a,n,Tuning.f("alchemy.disc_m"),null,"silver").is_empty():
		_dazzle(a)
	return true


func obstacle(b: Breakable,a: Vector3,n: Vector3,_d: Vector3) -> void:
	if is_instance_valid(b) and not b.broken and not skin.place(self,a+n*0.039,n,Tuning.f("alchemy.disc_m"),b,"silver").is_empty():
		_dazzle(a+n*0.059)


func imbue() -> void:
	super()
	var n := flat_aim()
	skin.place(self,source.torso.global_position+n*0.46,n,0.68,source.torso,"shield")


func nova() -> void:
	super()
	var n := flat_aim()
	skin.place(self,source.torso.global_position+n*0.33,n,0.48,source.torso,"silver")
	for side: String in ["L","R"]:
		if source.arm.has(side):
			var p: VoxelPart = source.arm[side].fore
			if is_instance_valid(p) and not p.severed and not p.missing:
				skin.place(self,p.global_position+n*0.134,n,0.21,p,"silver")


func present(q: Dictionary) -> void:
	if spec.form in ["nova","imbue"]:
		return
	var flat: bool = spec.form=="rune"
	var n := UP if flat else -flat_aim()
	var a: Vector3 = q.at+UP*(0.065 if flat else 0.99)
	var face := skin.place(self,a,n,minf(float(q.r),1.29),null,"silver")
	if not face.is_empty() and spec.form=="rune":
		_dazzle(a)


func travel(_dt: float) -> void:
	skin.update(self)
	shade_spots = shade_spots.filter(func(s: Dictionary):return age<float(s.end))


func extra() -> bool:
	return not skin.plates.is_empty() or not skin.streaks.is_empty()


func counter(at: Vector3,r: float) -> void:
	skin.reverse(self,at,r,false)


func clear_all() -> void:
	_clear_silver()
	shade_spots.clear()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired:
		return
	if school=="sound":
		skin.reverse(self,at,r,true)
	elif school=="shadow":
		if shade_spots.size()>=8:
			shade_spots.pop_front()
		shade_spots.append({"at":at,"r":r+0.26,"end":age+float(cfg.dim_s)})


func details(out: Array) -> void:
	FacetTrace.facets(self,out,_facet_contacts,7,Color("aec7e7"),Color("fff6ef"))
	skin.paint(self,out)

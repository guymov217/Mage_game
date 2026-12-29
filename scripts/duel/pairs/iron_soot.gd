extends "res://scripts/duel/pairs/mass_front.gd"
## The slug keeps its real lodged receipt. Filings prefer actual iron
## plates and stay on the exact plate hit. A bare body sheds the cloud
## onto a nearby rail instead. A wizard's wand never counts as armour.
const IronWear := preload("res://scripts/duel/pairs/iron_shadow.gd")
const Mask := preload("res://scripts/duel/pairs/veil.gd")
const BLACK := Color("151120")
const BLUE := Color("a5bbd5")
const VIOLET := Color("684777")
const BRASS := Color("ecb650")
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Field := preload("res://scripts/duel/pairs/iron_field.gd")
var awaiting := []
var targets := []
var magnets := []
var read_iron := 0.0
var weights := {}
var shrouds := {}
var next_scan := 0.0


func start() -> void:
	super()
	add_to_group(&"pair_conceals_trace")


func release_look() -> Dictionary:
	return {"chunks":[BLACK,BLUE,VIOLET],"sparks":[BLUE,BRASS],"light":VIOLET,"n":10}


func _picture(t: float,_v: float,_lens: Dictionary) -> Array:
	var out := []
	Emblem.stud(out,Vector3.ZERO,1.03)
	for i in 10:
		var d := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/10.0+(0.0 if quiet else t*6.0))
		var at := d*0.137+Vector3.BACK*0.18
		out.append(VoxelShape.cube(at,0.082,BLACK,0.0))
		out.append(VoxelShape.cube(at+d*0.044+Vector3.BACK*0.087,0.044,VIOLET,0.4))
	return out


func imbue() -> void:
	set_coat(_shed)
	cue("palm_runes_seal",ev.tip)


func _send(dir: Vector3, part: float) -> void:
	var p := throw_body("metal", budget * part, _arrive, _picture.bind({"k":1.0}), ev.tip, dir, float(cfg.speed_mps))
	if p == null:
		return
	p.hits = p.bounces + 1
	p.kind = "blunt"
	p.can_sever = false
	p.g = 0.0
	p.g_after = 0.0
	p.radius = float(cfg.radius_m)
	p.clash_r = p.radius + 0.018
	p.size_m = float(cfg.slug_m)
	p.half = Vector3.ZERO
	note("launched", p.id)


func _size(_p: SolidPieces.Piece) -> void:
	# The steel keeps its size. Only a lodged stud adds mass.
	pass


func caught_magnet(p: SolidPieces.Piece, at: Vector3) -> void:
	if not retired and p in thrown and p.in_flight():
		p.state = SolidPieces.GONE
		flare(at,1.0)
		note("caught_iron", p.id)
		cue("brand_clang",at)


func spark(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"lightning_bent") and p.pos.distance_to(at) <= r + p.radius:
			p.set_meta(&"lightning_bent", true)
			p.vel = p.vel.rotated(UP,1.23)*0.63
			note("bent",p.id)
	for row: Dictionary in awaiting:
		if touches(row,at,r):
			row["released"] = true
	for q: Dictionary in weights.values():
		if touches(q,at,r):
			shrink_back(q)
			note("knocked_free",q.id)
	for q: Dictionary in fields.duplicate():
		if q.at.distance_to(at) <= r + float(q.r):
			finish(q)


func _attached(q: Dictionary) -> bool:
	if not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.fighter != q.f:
		return false
	return q.cell.holds() if q.piece == null else (q.piece.state == SolidPieces.LODGED and q.piece.part == q.p)


func setup_site(q: Dictionary) -> void:
	if spec.form == "raise":
		q["origin"] = q.at
		q["turn"] = 0.0


func update_site(q: Dictionary, dt: float) -> void:
	if not q.has("origin"):
		return
	var best := 4.2
	var goal: Vector3 = q.at
	for f: Fighter in others():
		if not eligible(f):
			continue
		var d := flat_gap(f,q.at)
		if d < best and sees(q.at+UP*0.19,f.torso.global_position):
			best = d
			goal = f.torso.global_position
	var at: Vector3 = q.at
	var next := ground(at.move_toward(Vector3(goal.x,at.y,goal.z),float(cfg.roll_mps)*dt))
	if next.is_finite() and absf(at.y-next.y) < 0.15 and next.distance_to(q.origin) < 3.1 and sees(at+UP*0.21,next+UP*0.21):
		q.turn += at.distance_to(next)*3.8
		q.at = next


func _travel_iron(dt: float) -> void:
	if not thrown.is_empty() and age >= read_iron:
		read_iron = age + float(cfg.read_s)
		targets = Iron.targets(self)
		magnets = Field.active(self)
	for p: SolidPieces.Piece in thrown:
		if p.state == SolidPieces.FLY and not Field.field(self,p,magnets,dt):
			if Iron.steer(self,p,targets,dt,float(cfg.turn_deg_s)):
				note("homed")
	for row: Dictionary in awaiting.duplicate():
		_receipt(row)


func _reserve_front(f: Fighter, p: VoxelPart, h: HitEvent) -> void:
	if f is Creature:
		return
	if p.severed or p.missing:
		return
	for row: Array in f._armor_near(p,p.to_local(h.point),0.069):
		if ClashSound.is_metal(row[0].mat) and not Fighter._cosmetic(row[0].id):
			note("plate",f.get_instance_id())
			return
	var caps: Dictionary = SolidPieces.r("lodge.proud_max_m")
	var length := minf(0.24,0.035 + float(caps.get(SolidPieces.part_group(String(p.part_name)),0.12)))
	var cubes := []
	Emblem.stud(cubes,Vector3.ZERO,length / 0.308)
	court.solid.after_strike(h, p, {"mat":"metal_needle", "school":"metal", "form":spec.form,
		"cast":cast_id, "caster":source, "owner_id":get_instance_id(), "kind":"blunt",
		"size_m":length, "thick_m":length*0.81, "mass_kg":minf(h.mass_kg,0.45), "cubes":cubes})
	awaiting.append({"p":p,"f":f,"until":age+0.3,"released":false,"approved":false})


func _receipt(row: Dictionary) -> void:
	if not is_instance_valid(row.f) or not row.f.alive or not is_instance_valid(row.p) or row.p.missing or row.p.severed:
		awaiting.erase(row)
		return
	if not row.approved:
		if age >= float(row.until):
			awaiting.erase(row)
		return
	for piece: SolidPieces.Piece in court.solid.lodged_on(row.f):
		if piece.owner_id != get_instance_id() or piece.cast != cast_id or piece.part != row.p:
			continue
		awaiting.erase(row)
		if row.released or not eligible(row.f):
			court.solid._fall_out(piece,true)
		else:
			_weight(row.f,row.p,piece,null)
		return
	if age >= float(row.until):
		awaiting.erase(row)
		note("glance",row.f.get_instance_id())


func _weight(f: Fighter,limb: VoxelPart,piece: SolidPieces.Piece,cell: RefCounted) -> void:
	var id := f.get_instance_id()
	if weights.has(id):
		return
	var kg := Tuning.f("metal.lodge_mass")
	var q := {"f":f,"p":limb,"piece":piece,"cell":cell,"id":id,"end":age+Tuning.f("metal.lodge_s"),"weight":kg}
	limb.mass += kg
	weights[id] = q
	note("weight",id)


func on_size(q: Dictionary,_dt: float) -> void:
	if not _attached(q):
		shrink_back(q)


func shrink_back(q: Dictionary) -> void:
	if not weights.has(q.id):
		return
	weights.erase(q.id)
	if is_instance_valid(q.p):
		q.p.mass = maxf(0.001,float(q.p.mass)-float(q.weight))
	if q.piece!=null and q.piece.state==SolidPieces.LODGED and is_instance_valid(court) and is_instance_valid(court.solid) and court.solid.is_inside_tree():
		court.solid._fall_out(q.piece,true)
	note("released",q.id)


func _duration() -> float:
	var span := Tuning.f("combo.iron_soot.duration_s")
	return span*(1.18 if spec.form=="beam" else 1.0)


func _clean(f: Fighter) -> bool:
	for c: Node in home._alive():
		if not c.retired and c.source==f and c.spec.subject=="metal" and c.spec.payload=="shadow" and c.spec.form=="imbue" and c.coat>0.0:
			return true
	return false


func _bind(q: Dictionary) -> void:
	q.end = age+_duration()
	q.r = float(cfg.duration_m)*(1.12 if spec.form=="burst" else 1.0)
	q.born = age
	if shrouds.has(q.id):
		return
	shrouds[q.id] = q
	if q.has("prop"):
		note("moved_to_iron",q.id)
		return
	var f: Fighter = q.f
	note("shroud",q.id)
	if home.blinded(f):
		return
	var span := control(f,float(cfg.blind_s)*Tuning.f("combo.payload_share"))
	if span<=0.0:
		return
	home.blind(f,span)
	q.blind = f.get_meta(&"pair_blind")
	if f is Creature:
		(f as Creature).stagger = maxf((f as Creature).stagger,minf(0.15,span))
	elif home.room.mine(f) and DisplayServer.get_name()!="headless":
		var style: Dictionary = Tuning.value("light.glare").duplicate()
		style.veil_top = cfg.veil_top
		style.veil_calm_top = cfg.veil_calm_top
		var overlay := Mask.over(home,home.room,f,style,span,quiet)
		overlay.layers = MagisterCam.caster_layer(f.slot)
		(overlay.material_override as ShaderMaterial).set_shader_parameter("rime",BLACK)
		q.mask = overlay
	note("soot_blind",q.id)


func _rail(at: Vector3) -> void:
	var gap := Tuning.f("metal.home_range")
	var best := {}
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or b.kind not in Iron.METAL or not court.is_ancestor_of(b):
			continue
		var box := Growth.box_of(b)
		var target := at.clamp(box.position,box.end)
		var dist := target.distance_to(at)
		if dist>gap:
			continue
		var face := target.move_toward(at,0.052)
		if not sees(at,face):
			continue
		gap = dist
		best = {"prop":b,"pin":b.to_local(face),"id":b.get_instance_id(),"at":face}
	if best.is_empty():
		note("shed_filings")
	else:
		_bind(best)


func rider(f: Fighter, p: VoxelPart, face: Vector3, d: Vector3, _k: float) -> void:
	# A creature has no physical armour stud. Keep the exact cell on
	# the surviving receiver and release the mass if that cell breaks.
	if f is Creature:
		var beast := f as Creature
		var key := beast._nearest(face)
		if key.x >= 0 and beast.body_for(beast._section(key)) == p and face.distance_to(beast.cell_world(key)) < 0.35:
			var link := Lodged.of_cell(beast, key, -d)
			if link.holds():
				_weight(f, p, null, link)
	else:
		for row: Dictionary in awaiting:
			if row.f == f and row.p == p:
				row.approved = true
	var q := IronWear.plate(f,face)
	if q.is_empty():
		_rail(face)
	elif not _clean(f):
		q.at = q.p.global_position
		_bind(q)


func world_contact(at: Vector3, _prop: Breakable, _k: float) -> void:
	_rail(at)


func on_surface(hit: Dictionary,_k: float) -> void:
	_rail(hit.at+hit.get("normal",UP)*0.082)


func _lift(q: Dictionary) -> void:
	shrouds.erase(q.id)
	if q.has("blind") and is_instance_valid(q.f) and q.f.get_meta(&"pair_blind",-1.0)==q.blind:
		q.f.remove_meta(&"pair_blind")
	if is_instance_valid(q.get("mask")):
		q.mask.hide()
		q.mask.queue_free()
	note("clean",q.id)


func _peel(at: Vector3,r: float) -> void:
	for q: Dictionary in shrouds.values():
		if q.at.distance_to(at)<=r+float(q.r) and sees(at,q.at):
			_lift(q)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="lightning":
		spark(at,r)
	elif school in ["light","metal"]:
		_peel(at,r)


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	for q: Dictionary in shrouds.values():
		var pt := Geometry3D.get_closest_point_to_segment(q.at,a,b)
		if pt.distance_to(q.at)<=width+float(q.r) and sees(pt,q.at):
			_lift(q)


func _guard() -> void:
	for p: SolidPieces.Piece in court.solid.live():
		if p.school=="shadow" and p.caster!=source and p.in_flight() and p.pos.distance_to(source.torso.global_position)<=float(cfg.clean_m) and sees(source.torso.global_position,p.pos):
			p.state = SolidPieces.GONE
			coat = 0.0
			note("clean_wisp")
			return


func upkeep(dt: float) -> void:
	_travel_iron(dt)
	for row: Dictionary in weights.values():
		if age >= float(row.end) or not is_instance_valid(row.f) or not BodyStep.hostile(self, row.f):
			shrink_back(row)
		else:
			on_size(row, dt)
	if coat>0.0:
		_guard()
	for q: Dictionary in shrouds.values():
		if age>=float(q.end):
			_lift(q)
		elif q.has("prop"):
			if not is_instance_valid(q.prop) or q.prop.broken:
				_lift(q)
			else:
				q.at = q.prop.to_global(q.pin)
		elif not IronWear.live(q) or _clean(q.f):
			_lift(q)
		else:
			q.at = q.p.global_position
	if shrouds.is_empty() or age<next_scan:
		return
	next_scan = age+float(cfg.scan_s)
	for item: Dictionary in Field.active(self):
		_peel(item.at,0.39)


func obscures(a: Vector3,b: Vector3) -> bool:
	for q: Dictionary in shrouds.values():
		if Geometry3D.get_closest_point_to_segment(q.at,a,b).distance_to(q.at)<=float(q.r):
			return true
	return false


func hides_trace(viewer: Wizard,owner: Wizard) -> bool:
	if not is_instance_valid(owner) or not is_instance_valid(viewer) or not is_instance_valid(owner.f) or not is_instance_valid(viewer.f):
		return false
	return shrouds.has(owner.f.get_instance_id()) or obscures(viewer.tip(),owner.tip())


func extra() -> bool:
	return not awaiting.is_empty() or not weights.is_empty() or not shrouds.is_empty()


func stop_all() -> void:
	awaiting.clear()
	for row: Dictionary in weights.values():
		shrink_back(row)
	for q: Dictionary in shrouds.values():
		_lift(q)


func _fur(out: Array,a: Vector3,r: float,time: float) -> void:
	for i in 58:
		var x := (i+0.5)/29.0-1.0
		var d := Vector3(sqrt(1.0-x*x),x,0.0).rotated(UP,i*2.39996+time*0.6)
		var h := (0.69+0.12*sin(time*3.7+i*1.23))*r
		out.append(VoxelShape.cube(a+d*h,r*0.26,BLACK if i%4 else VIOLET,0.0))
		out.append(VoxelShape.cube(a+d*(h+0.128),0.079,BLUE if i%5==0 else BLACK,0.23))
		if i%3==0:
			out.append(VoxelShape.cube(a+d*(h+0.23),0.042,BRASS,0.56))


func details(out: Array) -> void:
	for q: Dictionary in shrouds.values():
		_fur(out,q.at,q.r,0.0 if quiet else age-float(q.born))
	for q: Dictionary in weights.values():
		# SolidPieces already draws a wizard's embedded slug.
		if q.cell != null and q.cell.holds():
			Emblem.stud(out,q.cell.at(),0.64)
	if spec.form=="raise":
		for q: Dictionary in fields:
			var at: Vector3 = q.at+UP*0.79
			for sign_: int in [-1,1]:
				for i in 6:
					out.append(VoxelShape.cube(at+Vector3.RIGHT*float(sign_)*i*0.133+UP*i*0.057,0.169,BLACK if i<5 else BLUE,0.38))
			out.append(VoxelShape.cube(at+flat_aim()*0.13,0.179,BRASS,0.72))

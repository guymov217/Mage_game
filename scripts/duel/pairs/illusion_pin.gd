extends "res://scripts/duel/pairs/mass_front.gd"
## Actual iron missiles, deflection and skin or plate receipts for the two optical orders.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Field := preload("res://scripts/duel/pairs/iron_field.gd")
var awaiting := []
var targets := []
var magnets := []
var read_iron := 0.0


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
	# The receiver changes size, the steel does not.
	pass


func caught_magnet(p: SolidPieces.Piece, at: Vector3) -> void:
	if not retired and p in thrown and p.in_flight():
		p.state = SolidPieces.GONE
		flare(at,1.0)
		note("caught_iron", p.id)
		cue("brand_clang",at)


func _reserve_front(f: Fighter,p: VoxelPart,h: HitEvent) -> void:
	# Record only the native event that the paid front is submitting.
	note("iron_target",p)
	_pin_contact(f,p,h,h.velocity.normalized(),level)


func _pin_contact(f: Fighter, p: VoxelPart, h: HitEvent, _d: Vector3, _k: float) -> void:
	# VoxelParts on creatures are collision proxies. Attach to the actual
	# surviving skin cell there. Wizards must earn a SolidPieces receipt.
	if f is Creature:
		var beast := f as Creature
		var key := beast._nearest(h.point)
		if key.x >= 0 and trial_id > 0:
			var part := beast.body_for(beast._section(key))
			awaiting.append({"f":f, "p":part, "section":beast._section(key), "point":part.to_local(h.point),"cells":beast.visual.cell_count(),
				"out":-h.velocity.normalized(),"until":age+0.32,"released":false})
		return
	if p.severed or p.missing:
		return
	for row: Array in f._armor_near(p,p.to_local(h.point),0.069):
		if ClashSound.is_metal(row[0].mat) and not Fighter._cosmetic(row[0].id) and not h.has_meta(&"ord_plate_bore"):
			note("plate",f.get_instance_id())
			return
	var caps: Dictionary = SolidPieces.r("lodge.proud_max_m")
	var length := minf(0.24,0.035 + float(caps.get(SolidPieces.part_group(String(p.part_name)),0.12)))
	var cubes := []
	Emblem.stud(cubes,Vector3.ZERO,length / 0.308)
	var stud := {"mat":"metal_needle", "school":"metal", "form":spec.form,
		"cast":cast_id, "caster":source, "owner_id":get_instance_id(), "kind":"blunt",
		"size_m":length, "thick_m":length*0.81, "mass_kg":minf(h.mass_kg,0.45), "cubes":cubes}
	if spec.form=="bolt":
		if not court.solid._shard_target(source,h.caster_id,f,p):
			return
		var ticket := {"part":p.get_instance_id(),"target":f.get_instance_id(),"slot":f.slot,
			"caster":h.caster_id,"point":p.to_local(h.point),"piece":stud,
			"way":p.global_basis.inverse()*h.velocity.normalized()}
		court.hits.on_strike(h,f,p,cast_id,_seat_bolt.bind(ticket))
	else:
		court.solid.after_strike(h,p,stud)
	awaiting.append({"p":p,"f":f,"until":age+0.2,"released":false})


# A broad Bolt can open a hole under its hub. Check only the four leading
# teeth on this same stud, in the struck limb's frame after the hit.
func _seat_bolt(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary,ticket: Dictionary) -> void:
	if retired or not is_instance_valid(p) or not is_instance_valid(f) or not p.is_inside_tree():
		return
	if res.get("injured_part",0)!=ticket.part or res.get("blocked",false) or res.get("stopped",false) or res.get("cloth_only",false):
		return
	if f.get_instance_id()!=ticket.target or f.slot!=ticket.slot or p.get_instance_id()!=ticket.part or p.fighter!=f:
		return
	if h.caster_id!=ticket.caster or not court.solid._shard_target(source,h.caster_id,f,p):
		return
	var at := p.to_global(ticket.point)
	var way := (p.global_basis * (ticket.way as Vector3)).normalized()
	var stud: Dictionary = ticket.piece
	if court.solid.embed_spent(stud,p,at,way)!=null:
		return
	var frame := SolidPieces.basis_fwd(way)
	for cell: Array in stud.cubes:
		var offset: Vector3 = cell[0]
		if offset.z>=-0.30*float(stud.size_m) or offset.slide(Vector3.BACK).is_zero_approx():
			continue
		var edge := at+frame*offset.slide(Vector3.BACK)
		var covered := false
		for row: Array in f._armor_near(p,p.to_local(edge),0.069):
			if ClashSound.is_metal(row[0].mat) and not Fighter._cosmetic(row[0].id):
				covered = true
				break
		if not covered and court.solid.embed_spent(stud,p,edge,way)!=null:
			note("stud_tooth",p.get_instance_id())
			return


func _receipt(row: Dictionary) -> void:
	if not is_instance_valid(row.f) or not row.f.alive or not is_instance_valid(row.p) or row.p.missing or row.p.severed:
		awaiting.erase(row)
		return
	if row.f is Creature:
		var beast := row.f as Creature
		if row.released or age >= float(row.until) or not eligible(beast):
			awaiting.erase(row)
		elif beast.last_spell_id == trial_id and beast.visual.cell_count()<int(row.cells):
			awaiting.erase(row)
			var pt: Vector3 = row.p.to_global(row.point)
			var key := beast._nearest(pt,row.section)
			if key.x >= 0 and beast.body_for(beast._section(key)) == row.p and pt.distance_to(beast.cell_world(key)) < 0.35:
				var link := Lodged.of_cell(beast,key,row.out)
				if link.holds():
					_weight(beast,row.p,null,link)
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


func _weight(_f: Fighter, _limb: VoxelPart, _piece: SolidPieces.Piece, _cell: RefCounted) -> void: pass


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


func upkeep(dt: float) -> void:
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


func extra() -> bool:
	return not awaiting.is_empty()


func stop_all() -> void:
	awaiting.clear()

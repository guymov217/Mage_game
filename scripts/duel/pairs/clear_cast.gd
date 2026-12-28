extends "res://scripts/duel/pairs/transmute_cast.gd"
## Clear cover is solid until a second actual contact. A protected
## plate is leased on its original limb and breaks after HitQueue.
const Light := preload("res://scripts/duel/pairs/pane_light.gd")
const Cut := preload("res://scripts/duel/pairs/cut_panel.gd")
const SHELL := &"ord_glass_plate"
var panes := []
var shells := []
var chips := []
var _pending_slot := false
var _pane_fx: SpellFx
var _serial := 0


func start() -> void:
	if is_instance_valid(court.solid):
		court.solid.contacted.connect(_tap_glass)
	super()


func pane_slot() -> bool:
	if _pending_slot:
		return is_instance_valid(_pane_fx) and not _pane_fx.done and not _pane_fx.is_queued_for_deletion()
	_pending_slot = true
	_pane_fx = SpellFx.new()
	_pane_fx.name = "GlassCover"
	add_child(_pane_fx)
	var spells := court.get_node_or_null("DuelSpells") as DuelSpells
	if spells != null:
		spells._track_wall(ev.slot, _pane_fx)
	return true


func present(q: Dictionary) -> void:
	if spec.form not in ["wall", "raise"]:
		return
	var pane := Light.panel(self, q, _serial)
	if pane.is_empty():
		note("occupied", q.at)
		return
	_serial += 1
	_watch(pane)


func _watch(pane: Dictionary) -> void:
	pane["reply"] = _pane_hit.bind(pane)
	pane.b.hit.connect(pane.reply)
	panes.append(pane)
	note("clear", pane.at)
	cue("orb_seat", pane.at)


func _pane_hit(_b: Breakable, at: Vector3, _J: float, dir: Vector3, pane: Dictionary) -> void:
	if retired or pane.has("split") or at.distance_to(pane.at) > float(pane.range):
		return
	if not pane.own:
		var close := false
		for q: Dictionary in pane.cells:
			if at.distance_to(q.at) <= 0.57:
				close = true
				break
		if not close:
			return
	pane["split"] = at
	pane.d = dir.normalized() if not dir.is_zero_approx() else pane.d


func _tap_glass(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or (p.has_meta(&"unique_pair") and is_same(p.get_meta(&"unique_pair"), self)) or not is_instance_valid(hit.get("collider")):
		return
	var b := SolidPieces.breakable_of(hit.collider)
	for pane: Dictionary in panes.duplicate():
		if is_instance_valid(b) and is_instance_valid(pane.b) and pane.b == b and hit.at.distance_to(pane.at) <= float(pane.range):
			if p.school == "fire":
				_release_pane(pane, false)
				note("soft", hit.at)
			else:
				_pane_hit(b, hit.at, 1.0, hit.dir, pane)


func _release_pane(pane: Dictionary, broken: bool) -> void:
	panes.erase(pane)
	var b: Breakable = pane.b if is_instance_valid(pane.b) else null
	if b != null and b.hit.is_connected(pane.reply):
		b.hit.disconnect(pane.reply)
	pane.erase("reply")
	if pane.own:
		if b != null and not b.broken:
			b.away()
	else:
		for q: Dictionary in pane.cells:
			if is_instance_valid(q.shape) and q.shape.get_meta(Light.CLEAR, 0) == get_instance_id():
				q.shape.remove_meta(Light.CLEAR)
			# A separate blow can already have freed or thrown the
			# original mesh. Restore only our own transparency override.
			if is_instance_valid(q.mesh):
				if q.mesh is GeometryInstance3D:
					q.mesh.transparency = q.opacity
				else:
					q.mesh.visible = q.was_visible
		if broken:
			Cut.remove(self, pane.cells)
		Cut.release(self, pane.cells)
	if broken:
		var at: Vector3 = pane.get("split", pane.at)
		chips.append({"at":at, "dir":pane.d, "due":age + 0.028})
		glint(at, pane.d)
		cue("stone_burst", at)
		note("shattered", at)


func _splinters(q: Dictionary) -> void:
	var dir: Vector3 = q.dir
	var origin: Vector3 = q.at + dir * 0.055
	var reach := float(cfg.splinter_m)
	for f: Fighter in others():
		if not eligible(f) or struck.has(f.get_instance_id()):
			continue
		var p := brushes(f, origin, reach)
		if p == null:
			continue
		var at := p.to_global(p.to_local(origin).clamp(-p.half_ext, p.half_ext))
		var d := origin.direction_to(at)
		if dir.dot(d) >= 0.42 and sees(origin, at):
			chip_hit(f, p, at, d)


func chip_hit(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, hot := false) -> void:
	if not eligible(f) or not is_instance_valid(p) or p.fighter != f or p.missing or p.severed or warded(f, d, at, spec.subject):
		return
	var k := float(cfg.smelt_k if hot else cfg.chip_k)
	var before: int = (f as Creature).visual.cell_count() if _ordered_material and trial_id <= 0 and f is Creature else 0
	var h := blow(f, p, at, d, budget * k * (0.48 if p == f.head else 1.0), spec.subject, "burn" if hot else "stab")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"transmute_owner", get_instance_id())
	eats(h, float(cfg.pit_m) * 0.53)
	if _ordered_material:
		_mark_material({"f":f, "p":p, "lp":p.to_local(h.point), "chip":hot, "d":d}, h, before, 0.89, Etch.pay(true))
		return
	if not hot:
		pay_off(f, d, 0.89, Etch.pay(true), spec.subject)
	note("hot_step" if hot else "splinter", f.get_instance_id())


func _shell(f: Fighter, p: VoxelPart, cell: Dictionary, self_guard: bool) -> void:
	if not is_instance_valid(p) or p.has_meta(SHELL) or p.has_meta(&"kiln_skin") or p.missing or p.severed:
		return
	if not self_guard and not Plate.take(self, cell, full):
		return
	p.set_meta(SHELL, self)
	var q := {"p":p, "f":f, "cell":cell, "guard":self_guard, "end":age + float(cfg.span_s),
		"lp":Vector3.ZERO if self_guard else cell.lp, "crack":false}
	shells.append(q)
	note("glazed", p)


func dress(q: Dictionary) -> void:
	if spec.form not in ["rune", "imbue"] and not q.cell.is_empty():
		_shell(q.f, q.p, q.cell, false)


func glass_blow(part: VoxelPart, lp: Vector3, kind: String, J: float) -> bool:
	if retired or J <= 0.0:
		return false
	for q: Dictionary in shells:
		if not is_instance_valid(q.p) or q.p != part or q.crack or not is_instance_valid(q.f) or q.f != part.fighter or not q.f.alive:
			continue
		if q.guard:
			q.crack = true
			var stops := kind in ["edge", "point"] and J <= float(cfg.stop_J)
			note("parried" if stops else "cracked", part)
			return stops
		if not Plate.live(self, q.cell):
			continue
		if not full and lp.distance_to(q.lp) > float(cfg.plate_m) * q.f.S:
			continue
		if not full or (kind == "blunt" and J >= float(cfg.shatter_J)):
			q.crack = true
			q.lp = lp
	return false


func _drop_shell(q: Dictionary, broken: bool) -> void:
	shells.erase(q)
	if is_instance_valid(q.p) and q.p.has_meta(SHELL) and q.p.get_meta(SHELL) == self:
		q.p.remove_meta(SHELL)
	var cell: Dictionary = q.cell
	if broken and is_instance_valid(q.f) and q.f.alive and (q.guard or _still_opposed(q.f)) and is_instance_valid(q.p) and q.p.fighter == q.f and not q.p.missing and not q.p.severed:
		var at: Vector3 = q.p.to_global(q.lp)
		if not q.guard and Plate.live(self, cell):
			q.f._tuck_hold += 1
			for i in cell.ad.on.size():
				if cell.ad.on[i] and (full or i == int(cell.ci)):
					q.f._knock_plate(q.p, cell.ad, i, flat_aim(), 0.0, false)
			q.f._tuck_end()
			q.f.armor_changed()
		glint(at, UP)
		note("shattered", at)
		if not q.guard:
			chip_hit(q.f, q.p, at, flat_aim())
	Plate.release(self, cell)


func travel(_dt: float) -> void:
	for q: Dictionary in shells.duplicate():
		if not q.guard and (not is_instance_valid(q.f) or not _still_opposed(q.f)):
			_drop_shell(q, false)
		elif q.crack:
			_drop_shell(q, true)
		elif age >= float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.missing or q.p.severed or (not q.guard and not Plate.live(self, q.cell)) or (q.guard and coat <= 0.0):
			_drop_shell(q, false)
	for pane: Dictionary in panes.duplicate():
		if pane.has("split"):
			_release_pane(pane, true)
		elif age >= float(pane.born) + float(cfg.span_s) or not is_instance_valid(pane.b) or pane.b.broken or (pane.own and not pane_slot()):
			_release_pane(pane, false)
	for q: Dictionary in chips.duplicate():
		if age >= float(q.due):
			chips.erase(q)
			_splinters(q)


func _near_glass(at: Vector3, r: float, breaks: bool) -> void:
	for pane: Dictionary in panes.duplicate():
		if at.distance_to(pane.at) < r + float(pane.range):
			_release_pane(pane, breaks)
			note("shattered" if breaks else "undone", at)
	for q: Dictionary in shells.duplicate():
		if is_instance_valid(q.p) and at.distance_to(q.p.to_global(q.lp)) < r + 0.14:
			if breaks:
				q.crack = true
			else:
				_drop_shell(q, false)
				note("undone", at)


func counter(at: Vector3, r: float) -> void:
	_near_glass(at, r, false)


func shatter(at: Vector3, r: float) -> void:
	_near_glass(at, r, true)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "sound":
		shatter(at, r)


func closed(q: Dictionary) -> void:
	for pane: Dictionary in panes.duplicate():
		if pane.own and is_same(pane.q, q):
			_release_pane(pane, false)


func extra() -> bool:
	return not panes.is_empty() or not shells.is_empty() or not chips.is_empty()


func clear_all() -> void:
	if is_instance_valid(court) and is_instance_valid(court.solid) and court.solid.contacted.is_connected(_tap_glass):
		court.solid.contacted.disconnect(_tap_glass)
	for pane: Dictionary in panes.duplicate():
		_release_pane(pane, false)
	for q: Dictionary in shells.duplicate():
		_drop_shell(q, false)
	chips.clear()
	if is_instance_valid(_pane_fx) and not _pane_fx.done:
		_pane_fx.finish_now()


func details(out: Array) -> void:
	for pane: Dictionary in panes:
		Light.show(out, pane, 0.0 if quiet else age, full)
	for q: Dictionary in shells:
		if not is_instance_valid(q.p):
			continue
		var at: Vector3 = q.p.to_global(q.lp)
		var x: Vector3 = q.p.global_basis.x
		var z: Vector3 = q.p.global_basis.z
		for i in (9 if full else 5):
			var side := (x * cos(TAU * i / 9.0) + z * sin(TAU * i / 9.0))
			Etch.shard(out, at + side * (0.117 if full or q.guard else 0.071), UP, side, 0.251 if full else 0.143)

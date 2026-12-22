extends Control
## Open arena and co-op. Match time drives both the arrival cue and the attack
## hint. A personal warning need not reveal a concealed attacker's location.
const Storm := preload("res://scripts/duel/coop_storm.gd")
const Tome := preload("res://scripts/duel/coop_tome.gd")
const MASK := VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE
const INK := Color("0c172af0")
const DANGER := Color("ff9b78")
const TINT := {"alchemy_toad": Color("acee83"), "living_bell": Color("ffd680"), "glyph_moth": Color("d1a1ff"),
	"mirror_double": Color("7deafa"), "forgotten_lecturer": Color("ffb35a"), "moth_mother": Color("ff82dd"), "devouring_cloud": Storm.TINT, "open_tome": Tome.GOLD}
const Marks := preload("res://scripts/duel/beast_marks.gd")

var duel: DuelMatch
var slot: int
var cid := ""
var targeting := false
var due := 0.0
var _span := 0.0
var markers := {}
var _camera: Camera3D
var _font: Font
var _k := 1.0
var _titles := {}
var _tips := {}
var _marks: Marks


static func attach(m: DuelMatch) -> Control:
	if m.open_rules == null or m.opts.get("ranked", false):
		return null
	var hud := m.court.hud
	if hud.has_node("BeastView"):
		return hud.get_node("BeastView") as Control
	var view := new()
	view.name = "BeastView"
	view.duel = m
	view.slot = int(m.opts.get("local_slot", 0))
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(view)
	return view


func _ready() -> void:
	_font = OrdanFonts.name_font(Loc.code())
	_titles = {"alchemy_toad": Loc.t("Alchemy Toad"), "living_bell": Loc.t("Living Bell"), "glyph_moth": Loc.t("Glyph Moth"),
		"mirror_double": Loc.t("Mirror Double"), "forgotten_lecturer": Loc.t("The Forgotten Lecturer"), "moth_mother": Loc.t("Mother of Moths")}
	_tips = {"alchemy_toad": Loc.t("Leave the landing circle"), "living_bell": Loc.t("Dash through the shockwave"),
		"glyph_moth": Loc.t("Dodge the dive"), "mirror_double": Loc.t("Dodge the spell"),
		"forgotten_lecturer": Loc.t("Leave the blast circle"), "moth_mother": Loc.t("Leave the blast circle")}
	if duel.opts.get("coop", false) and duel.coop_rules.wave_boss(10) == Storm.ID:
		_titles[Storm.ID] = Storm.title()
		_tips[Storm.ID] = Loc.t("Dodge the lightning!")
	elif duel.opts.get("coop", false) and duel.coop_rules.wave_boss(10) == Tome.ID:
		_titles[Tome.ID] = Tome.title()
		_tips[Tome.ID] = Loc.t("Step off the glowing page!")
	if not duel.headless():
		_marks = Marks.new()
		duel.court.add_child(_marks)
	get_viewport().size_changed.connect(_fit)
	_fit()
	hide()


func _fit() -> void:
	var screen := get_viewport_rect().size
	_k = clampf(minf(screen.y / 900.0, screen.x / 1300.0), 0.65, 2.5)
	# Second row under PartyView. The roster and clock remain clear even
	# when a spectating wizard is waiting to return during a party pulse.
	position = Vector2(maxf(37 * _k, screen.x * 0.05) - 33 * _k,
		maxf(38 * _k, screen.y * Tuning.f("hud.dial_top_frac")) + 43 * _k)
	size = Vector2(330, 64) * _k
	if is_instance_valid(duel.court.hud.roster) and get_rect().intersects(duel.court.hud.roster.life_rect()):
		position.y = duel.court.hud.roster.life_rect().end.y + 6 * _k


func _physics_process(_dt: float) -> void:
	markers.clear()
	if duel.phase != "fight" or duel.decided or duel.court.rules.over or duel.open_rules.beasts.active.is_empty():
		return
	_camera = get_viewport().get_camera_3d()
	if not is_instance_valid(_camera):
		return
	var exclude: Array[RID] = []
	if _camera is MagisterCam:
		exclude = (_camera as MagisterCam).own_rids()
	var space := _camera.get_world_3d().direct_space_state
	var cover: Array[Node] = [duel.court.matter]
	for field in duel.court.get_node("DuelSpells").get_children():
		if field.has_method("obscures") and not field.is_queued_for_deletion():
			cover.append(field)
	for a: Creature in duel.open_rules.beasts.active:
		if not is_instance_valid(a) or not a.alive or not _camera.is_position_in_frustum(a.pos()):
			continue
		var ray := PhysicsRayQueryParameters3D.create(_camera.global_position, a.pos(), MASK, exclude)
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and not (hit.collider is VoxelPart and hit.collider.fighter == a):
			continue
		markers[a.serial] = a
		for field in cover:
			if field.obscures(_camera.global_position, a.pos()):
				markers.erase(a.serial)
				break


func _process(_dt: float) -> void:
	cid = ""
	targeting = false
	due = 0.0
	if duel.phase != "fight" or duel.decided or duel.court.rules.over:
		if is_instance_valid(_marks):
			_marks.hide()
		hide()
		return
	var next: Dictionary = duel.open_rules.beasts.upcoming()
	if is_instance_valid(_marks):
		_marks.present(next, duel.open_rules.beasts.active, duel.clock)
	# When two creatures attack, the earliest strike takes precedence.
	if not duel.is_out(slot) and duel.protected_until[slot] <= duel.clock:
		for a: Creature in duel.open_rules.beasts.active:
			if not is_instance_valid(a) or not a.alive or a.memory.get("target_slot", -1) != slot:
				continue
			var left := float(a.memory.get("warn_until", 0.0)) - duel.clock
			if left > 0 and (not targeting or left < due):
				targeting = true
				due = left
				_span = maxf(0.001, float(a.memory.warn_until) - float(a.memory.started))
				cid = a.cid
				if cid == Tome.ID:
					_tips[cid] = Loc.t("Step between the crossed pages!") if a.memory.phase == 2 else Loc.t("Step off the glowing page!")
				if cid == Storm.ID:
					_tips[cid] = Loc.t("Dodge the lightning!") if a.memory.phase == 1 else Loc.t("Get clear of the downdraft!")
	if not targeting and not next.is_empty():
		cid = next.cid
		due = next.due
		_span = Tuning.f("open.creature_warning_s")
		if duel.opts.coop:
			_span = 2.2 if cid in ["forgotten_lecturer", "moth_mother", Storm.ID, Tome.ID] else 1.4
	visible = not cid.is_empty() or not markers.is_empty()
	if visible:
		queue_redraw()


func _text(value: String, at: Vector2, width: float, px: float, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var fs := maxi(10, roundi(px * _k))
	while fs > 10 and _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	at.y += (_font.get_ascent(fs) - _font.get_descent(fs)) * 0.5
	draw_string(_font, at.round(), value, align, width, fs, col)


func _draw() -> void:
	if not cid.is_empty():
		var tone: Color = DANGER if targeting else TINT[cid]
		var label := Loc.t("Targeting you") if targeting else Loc.t("Arrives in %d s") % ceili(due)
		draw_rect(Rect2(Vector2.ZERO, size), INK)
		_text(_titles[cid], Vector2(62, 18) * _k, 136 * _k, 20, OrdanHud.ink())
		_text(label, Vector2(202, 18) * _k, 116 * _k, 16, tone, HORIZONTAL_ALIGNMENT_RIGHT)
		var hint: String = _tips[cid]
		if targeting and duel.opts.get("coop", false) and duel.opts.difficulty > 1 \
				and cid in ["forgotten_lecturer", "moth_mother", Storm.ID, Tome.ID]:
			hint = Loc.t("Ward") + " / " + hint
		_text(hint, Vector2(62, 45) * _k, 256 * _k, 18, tone)
		var remaining := clampf(due / _span, 0, 1)
		draw_line(Vector2(0, size.y), size, Color(tone, 0.3), _k * 2)
		draw_line(Vector2(0, size.y), Vector2(size.x * remaining, size.y), tone, _k * 2)
		draw_set_transform(Vector2(31, 32) * _k, 0, Vector2.ONE * _k)
		_sigil(tone)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if not is_instance_valid(_camera) or not _camera.current:
		return
	var free := get_viewport_rect().grow(-4 * _k)
	# Leave the central reticle and the permanent top row unobstructed.
	free.position.y += 110 * _k
	free.size.y -= 110 * _k
	var blocked := [Rect2(get_viewport_rect().get_center(), Vector2.ZERO).grow(14 * _k)]
	if is_instance_valid(duel.court.hud.roster):
		blocked.append(duel.court.hud.roster.get_rect())
		blocked.append(duel.court.hud.roster.life_rect())
	if duel.opts.coop:
		blocked.append(Rect2(Vector2(get_viewport_rect().size.x / 2 - 214 * _k, 0), Vector2(428, 185) * _k))
	if not cid.is_empty():
		blocked.append(get_rect())
	for key: int in markers:
		if not is_instance_valid(markers[key]):
			continue
		var a: Creature = markers[key]
		if not a.alive:
			continue
		var at := a.pos() + Vector3.UP * (a.extent.y * 0.5 + 0.16)
		if not _camera.is_position_in_frustum(at):
			continue
		var point := _camera.unproject_position(at)
		var rect := Rect2(point - Vector2(68, 35) * _k, Vector2(136, 24) * _k)
		if not free.encloses(rect) or blocked.any(func(other: Rect2): return other.intersects(rect)):
			continue
		blocked.append(rect.grow(6 * _k))
		var tone: Color = DANGER if float(a.memory.get("warn_until", 0.0)) > duel.clock else TINT[a.cid]
		rect.position -= position
		draw_rect(rect, INK)
		_text(_titles[a.cid], rect.position + Vector2(4, 12) * _k, 128 * _k, 16, tone, HORIZONTAL_ALIGNMENT_CENTER)
		if duel.opts.coop:
			var hp := clampf(float(a.memory.get("hp_ratio", 1.0)), 0, 1)
			var edge := Vector2(rect.position.x, rect.end.y)
			draw_line(edge, edge + Vector2(rect.size.x * hp, 0), tone, 3 * _k)
		var tip := point - position
		draw_colored_polygon([tip, tip + Vector2(-6, -8) * _k, tip + Vector2(6, -8) * _k], tone)


## Three recognizable silhouettes, even when the warning color is shared.
func _sigil(tone: Color) -> void:
	match cid:
		"alchemy_toad":
			draw_circle(Vector2(0, 3), 13, tone, true, -1, true)
			for x in [-10, 10]:
				draw_circle(Vector2(x, -8), 7, tone, true, -1, true)
				draw_circle(Vector2(x, -8), 3, INK, true, -1, true)
			draw_line(Vector2(-9, 3), Vector2(9, 3), INK, 3)
			draw_line(Vector2(1, 9), Vector2(6, 9), INK, 2)
		"living_bell":
			draw_circle(Vector2(0, -14), 3, tone)
			draw_circle(Vector2(0, -2), 10, tone, true, -1, true)
			draw_colored_polygon([Vector2(-10, -2), Vector2(10, -2), Vector2(15, 10), Vector2(-15, 10)], tone)
			draw_circle(Vector2(0, 14), 3, tone)
			for x in [-1, 1]:
				draw_line(Vector2(14*x, -9), Vector2(18*x, -3), tone, 2, true)
		"open_tome":
			for side: float in [-1.0, 1.0]:
				draw_colored_polygon([Vector2(0,-9), Vector2(17*side,-14), Vector2(17*side,9), Vector2(0,14)], tone)
				for y in [-4, 1, 6]:
					draw_line(Vector2(4*side, y), Vector2(14*side, y-3), INK, 1.7, true)
			draw_line(Vector2(0,-9),Vector2(0,14),INK,2.0)
			draw_colored_polygon([Vector2(4,-11),Vector2(8,-12),Vector2(8,9),Vector2(6,6),Vector2(4,10)],Tome.WINE)
		"devouring_cloud":
			for p in [Vector2(-10, -3), Vector2(0, -9), Vector2(10, -3)]:
				draw_circle(p, 8, tone, true, -1, true)
			draw_colored_polygon([Vector2(-1,-3), Vector2(7,-3), Vector2(1,5), Vector2(7,5),
				Vector2(-6,19), Vector2(-2,9), Vector2(-8,9)], Storm.WHITE)
		"mirror_double", "forgotten_lecturer":
			draw_colored_polygon([Vector2(-14, 7), Vector2(0, -16), Vector2(14, 7)], tone)
			draw_line(Vector2(-19, 8), Vector2(19, 8), tone, 3, true)
			draw_circle(Vector2(0, 0), 4, INK)
			if cid == "forgotten_lecturer":
				draw_arc(Vector2.ZERO, 18, 0, TAU, 32, tone, 2, true)
		"glyph_moth", "moth_mother":
			draw_line(Vector2(0, -10), Vector2(0, 10), tone, 3)
			for x in [-1, 1]:
				draw_colored_polygon([Vector2(2*x, -5), Vector2(19*x, -14), Vector2(14*x, 1), Vector2(3*x, 4)], tone)
				draw_circle(Vector2(10*x, -4), 2, INK)
				draw_colored_polygon([Vector2(3*x, 5), Vector2(13*x, 4), Vector2(9*x, 14)], tone)

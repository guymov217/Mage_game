extends CanvasLayer
## The foe's spell name, in practice only (FightKind; docs/tech/glyph_reading.md D4, B7): small, beside the glyph he drew,
## from the moment his stroke is read, in the reader's own language and the spell's school colour. It stands clear of both
## the glyph and the foe (`place`), never over his head, and goes out by itself. A wall between hides it as it hides him.
const Kind := preload("res://scripts/duel/fight_kind.gd")

var duel: DuelMatch
var court: Courtyard
var label: Label
var age := INF
var glyph: Array[Vector3] = []     ## the drawn glyph's corners where it hung
var foe: Wizard
var _ev: CastEvent
var _seen := true


static func attach(m: DuelMatch) -> void:
	if m.networked or m.opts.get("coop", false):
		return
	var tag := new()
	tag.name = "FoeNameTag"
	tag.duel = m
	tag.court = m.court
	m.court.add_child(tag)
	for slot in range(1, m.casters.size()):
		var cs: Caster = m.casters[slot]
		if cs != null and not m.same_team(0, slot):
			cs.charged.connect(tag._read.bind(cs))
			cs.cast.connect(tag._read.bind(cs))


func _ready() -> void:
	label = Label.new()
	label.name = "Name"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.09, 0.9))
	add_child(label)
	label.hide()


## The name shown now ("" when none).
func text() -> String:
	return label.text if label.visible else ""


func _read(ev: CastEvent, cs: Caster) -> void:
	if ev == null or ev.spec == null or ev == _ev or not Kind.names_foe(duel) or duel.decided:
		return   # (a charged spell is named when it is read, not again when it is fired)
	var trace: WandTrace = cs.input.last_trace if cs.input != null else null
	if trace == null or trace.pts.is_empty():
		return
	_ev = ev
	foe = cs.wizard
	var lo := trace.pts[0]
	var hi := lo
	for p in trace.pts:
		lo = lo.min(p)
		hi = hi.max(p)
	glyph = [trace.world_of(lo), trace.world_of(Vector2(hi.x, lo.y)), trace.world_of(hi), trace.world_of(Vector2(lo.x, hi.y))]
	var code: String = (duel.casters[0] as Caster).language
	var note := OrdanHud.outcome_note(ev)
	label.text = SpellNames.of(ev.spec, code) + ("  ·  " + note if note != "" else "")
	label.add_theme_font_override("font", OrdanFonts.name_font(code))
	label.add_theme_color_override("font_color", Color(Caster.school_color(ev.school()).lerp(Color(1.0, 0.97, 0.9), 0.45), 1.0))
	age = 0.0


func _physics_process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if age == INF or cam == null or glyph.is_empty():
		return
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position, (glyph[0] + glyph[2]) * 0.5, VoxelPart.LAYER_WORLD)
	_seen = court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _process(dt: float) -> void:
	age += dt
	var life := Tuning.f("name_label.foe_show_s")
	var cam := get_viewport().get_camera_3d()
	label.visible = age < life and _seen and cam != null and is_instance_valid(foe) and duel.phase in ["fight", "final_test"]
	if not label.visible:
		return
	var body: Array[Vector3] = [foe.f.head.global_position + Vector3.UP * 0.4, foe.f.torso.global_position,
		Vector3(foe.f.torso.global_position.x, foe.global_position.y, foe.f.torso.global_position.z)]
	for p: Vector3 in glyph + body:
		if cam.is_position_behind(p):
			label.hide()
			return
	var view := get_viewport().get_visible_rect().size
	var k := view.y / 900.0
	label.add_theme_font_size_override("font_size", int(round(Tuning.f("name_label.foe_px") * k)))
	label.add_theme_constant_override("outline_size", int(round(Tuning.f("name_label.outline_px") * k)))
	label.size = Vector2.ZERO
	label.size = label.get_combined_minimum_size()
	var man := _box(cam, body)
	# (a man is about a third as wide as he is tall, and his arms are out while he casts)
	man = man.grow_individual(man.size.y * 0.22, 0.0, man.size.y * 0.22, 0.0)
	label.position = place(_box(cam, glyph), man, label.size, view, Tuning.f("name_label.foe_gap_frac") * view.y)
	label.modulate.a = clampf((life - age) / maxf(0.01, Tuning.f("name_label.fade_s")), 0.0, 1.0)


static func _box(cam: Camera3D, points: Array[Vector3]) -> Rect2:
	var out := Rect2(cam.unproject_position(points[0]), Vector2.ZERO)
	for p in points:
		out = out.expand(cam.unproject_position(p))
	return out


## Where a name of `size` goes: level with the glyph's lower edge, on the side of it that is away from the foe, clear of
## both; on the other side when there is no room; under both when there is none there either.
static func place(drawn: Rect2, man: Rect2, size: Vector2, view: Vector2, gap: float) -> Vector2:
	var both := drawn.merge(man)
	var y := clampf(drawn.end.y - size.y, 0.0, view.y - size.y)
	var right := Vector2(both.end.x + gap, y)
	var left := Vector2(both.position.x - gap - size.x, y)
	var first := drawn.get_center().x >= man.get_center().x
	for at: Vector2 in ([right, left] if first else [left, right]):
		if at.x >= gap and at.x + size.x <= view.x - gap:
			return at
	return Vector2(clampf(both.get_center().x - size.x * 0.5, gap, maxf(gap, view.x - gap - size.x)), minf(both.end.y + gap, view.y - size.y))

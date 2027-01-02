extends RefCounted
## Round-local memory of actual releases. No latency credit for an orb that
## has only been drawn. The first shot leaves immediately. The second shot
## carries the ordered reaction, once, through the ordinary combat pipeline.
const Gust := preload("res://scripts/duel/team_gust.gd")
var _gust: Gust
var _duel: DuelMatch
var _last := {}


func _init(m: DuelMatch) -> void:
	_duel = m
	if Gust.enabled(m) and not m.opts.get("replica", false):
		_gust = Gust.new()
		_gust.bind(m)


func offer(ev: CastEvent) -> void:
	if ev == null or ev.spec == null or ev.result == null or ev.result.echo or ev.result.glyphs.size() != 1 \
			or ev.spec.quality != RecognitionResult.Quality.CLEAN or ev.spec.backfire or not ev.spec.payload.is_empty() \
			or not Grammar.school(ev.spec.subject).get("mvp", false) \
			or not ev.lock_point.is_finite() or _duel.phase not in ["fight", "final_test"] \
			or _duel.is_out(ev.slot) or ev.caster != _duel.wizard(ev.slot):
		return
	var at := ev.lock_point
	if ev.spec.form == "nova":
		at = ev.caster.f.torso.global_position
		at.y = 0.0
	elif ev.spec.form == "wall":
		at.y = 0.0
	# Either ally can open the spell. Prefer the closest aim, then the
	# more recent shot, then seat order. Consume just one opening shot.
	var other := -1
	var best := INF
	var latest := -INF
	var mix: SpellSpec
	for slot in _duel.score.size():
		if slot == ev.slot or not _duel.same_team(slot, ev.slot) or _duel.is_out(slot) or not _last.has(slot):
			continue
		var prev: Dictionary = _last[slot]
		var distance := at.distance_to(prev.at)
		if _duel.clock - float(prev.time) > Tuning.f("teams.shared_s") + 1e-6 or distance > Tuning.f("teams.shared_radius_m"):
			continue
		if distance > best or (distance == best and float(prev.time) <= latest):
			continue
		var candidate := _compose(prev.glyph, ev)
		if candidate == null or preload("res://scripts/spells/spell_mix.gd").profile(candidate).is_empty():
			continue
		other = slot
		best = distance
		latest = prev.time
		mix = candidate
	if other < 0:
		_last[ev.slot] = {"time": _duel.clock, "at": at, "glyph": ev.result.subject()}
		if _gust != null and ev.spec.subject == "air":
			_last[ev.slot].gust = _gust.arm(ev)
		return
	if _gust != null and _last[other].has("gust") and not _last[other].gust.is_empty():
		_gust.arm(ev, _last[other].gust)
	_last.erase(other)
	_last.erase(ev.slot)
	ev.spec = mix
	ev.name_local = SpellNames.of(mix, _duel.casters[ev.slot].language)
	ev.set_meta("shared_with", other)
	if _duel.opts.training and _duel.same_team(ev.slot, 0):
		show_pair(_duel.court.hud, mix.subject, mix.payload)
	_duel._log("shared", {"first": other, "second": ev.slot, "subject": mix.subject, "payload": mix.payload, "at": at})


## Only the school and polarity come from the opening glyph. The second
## player's drawing supplies the ending, size, speed, charge and copies.
## Keep both original readings intact for echoes and the two actual bills.
static func _compose(first: RecognitionResult.Glyph, ev: CastEvent) -> SpellSpec:
	var lead := RecognitionResult.Glyph.new()
	lead.symbol = first.symbol
	lead.school = first.school
	lead.polarity = first.polarity
	var r := RecognitionResult.new()
	r.glyphs = [lead, ev.result.subject()]
	r.ending = ev.spec.form
	r.size_class = ev.spec.size_class
	r.speed_class = ev.result.speed_class
	r.charge_s = ev.result.charge_s
	r.beam_hold_s = ev.result.beam_hold_s
	r.duration_s = ev.result.duration_s
	r.arc = ev.result.arc
	r.accuracy = ev.result.accuracy
	r.perfect = ev.spec.perfect
	var ctx := CastContext.new()
	ctx.hand = ev.hand
	ctx.stance = ev.stance
	ctx.aim_dir = ev.aim_dir
	var mix := Grammar.compose(r, ctx)
	mix.mana_cost = ev.spec.mana_cost
	mix.focus_cost = ev.spec.focus_cost
	mix.blood_debt = ev.spec.blood_debt
	if ev.fire_stance != "":
		Caster.retake_motion(mix, ev.fire_stance, ev.velocity, ev.aim_dir)
	return mix


## This receipt only goes on the participating team's HUD. The other
## team reads the same physical projectile and its contact in the world.
static func show_pair(hud: OrdanHud, first: String, second: String) -> void:
	if not is_instance_valid(hud):
		return
	var badge := hud.get_node_or_null("SharedSpell") as Badge
	if badge == null:
		badge = Badge.new()
		badge.name = "SharedSpell"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(badge)
	badge.symbols = [Grammar.school(first).symbol, Grammar.school(second).symbol]
	badge.age = 0.0
	badge.queue_redraw()


class Badge extends Control:
	var symbols: Array
	var age := 0.0

	func _process(dt: float) -> void:
		age += dt
		if age > 1.55:
			queue_free()
			return
		var screen := get_viewport_rect().size
		scale = Vector2.ONE * clampf(minf(screen.x / 1400.0, screen.y / 900.0), 0.65, 2.0)
		position = screen * Vector2(0.5, 0.76)
		modulate.a = minf(1.0, (1.55 - age) / 0.3)

	func _draw() -> void:
		var gold := Color("ecc378")
		draw_rect(Rect2(-152, -24, 304, 48), Color("10172be8"))
		draw_line(Vector2(-152, 24), Vector2(152, 24), gold, 1.5)
		for i in 2:
			var points := PackedVector2Array()
			var path := GlyphBank.canonical_path(symbols[i])
			if path.size() < 2:
				continue
			var box := Rect2(path[0], Vector2.ZERO)
			for p in path:
				box = box.expand(p)
			for p in path:
				points.append(Vector2(-132 + 64 * i, 0) + (p - box.get_center()) * 28)
			draw_polyline(points, GlyphBank.color_of(symbols[i]).lightened(0.25), 3.0, true)
		var font := OrdanFonts.name_font(Loc.code())
		draw_string(font, Vector2(-111, 6), "+", HORIZONTAL_ALIGNMENT_CENTER, 22, 21, gold)
		var label := Loc.t("Shared spell")
		var fs := 20
		while fs > 11 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 190:
			fs -= 1
		draw_string(font, Vector2(-50, fs * 0.33), label, HORIZONTAL_ALIGNMENT_CENTER, 190, fs, Color("fff0cf"))

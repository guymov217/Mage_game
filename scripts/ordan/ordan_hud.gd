class_name OrdanHud
extends CanvasLayer
## The local heart and percentage persist above the resource cluster.
## Opponents still read physical injuries on the robe and body (docs/style/hud_hub.md).
## v1 (trials and practice) also shows two slim bars below the heart.
##   mana   the longer, thicker bar: a saturated arcane blue (hud.mana_hex) that glows; what a cast took stays pale for
##          hud.ghost_s, then drains away; while it refills its leading edge is lit
##   focus  the thinner bar under it, candle gold (hud.focus_hex); below focus.low_tremor_below it trembles
## Both modes report the local wand's charge and actual release briefly above the self cluster (CastReadout).
## v2 (a duel: bind_duel; hud_hub.md B11 step 1): NO FOCUS BAR (the line's tremor and the breath say focus). One ink family
## (hud.ink over the dark rim hud.rim), no plates, no frames; each transient element fades in over hud.fade_in_s, holds while its
## value changes and fades out over hud.fade_out_s from hud.linger_s after its last change (A2); nothing in the centre box
## (hud.centre_box) but the crosshair / reticle (package A's) and his own spell's name, which may reach into its lower part; a calm frame holds at most hud.calm_max elements:
##   the mana QUILL      bottom left, only while mana is not full, while drawing (the COST PREVIEW once the trace took its
##                       colour: Caster.preview; a cost past what he has is a HATCHED debt segment left of zero) and when
##                       low (under hud.low_mana its end pulses in value at hud.low_pulse_hz)
##   the WARD ARC        above the quill's left end, 4 segments, only when not full (DuelWard.state): broken = shattered,
##                       then refilling; the final test = the sealed mark
##   the DASH DIAMONDS   above the quill's right end, two, only after a dash (DuelDodge.state): spent = outline, refilling
##                       = filled from the bottom
##   the DUEL DIAL       top centre at hud.dial_alpha: the ring empties clockwise over the round, the final test's notch,
##                       two pips each side (left you, right the foe); full and with numerals the last hud.dial_bright_s
##                       before the final test and before the end; x hud.dial_start at a round's start; at a round's end
##                       it moves down and grows (hud.round_end_dial) while the rest fades out (hud.fade_s)
##   the DAMAGE CRESCENT on the screen's edge toward the foe, only when he was more than hud.dmg_offview_deg off the view
##   the CAST LINE       your own spell's name and what became of it, by your wizard, on your screen alone (NameSpot,
##                       SpellLabel.caption_kind; docs/tech/glyph_reading.md part B)
##   CAPTIONS            (Loc, 16 languages) "That form has no power in a duel
##                       yet." (Caster.refused), the final test's line in a player's first matches, the round and the foe's
##                       name at the bow, the bow prompt, the time-out verdict (the world cannot show who lost fewer
##                       voxels), "Round drawn", and Victory / Defeat / Draw. Wrapped, never cut.
## It reads only: the Caster (pool, preview), DuelWard.state(), DuelDodge.state(), DuelMatch (phase, clock, score), the
## player's Fighter.hit_taken and the round's verdict. It writes nothing.

const Readout := preload("res://scripts/ordan/cast_readout.gd")
const Vision := preload("res://scripts/ordan/vision.gd")
const Spot := preload("res://scripts/ordan/name_spot.gd")
const Teams := preload("res://scripts/duel/team_insignia.gd")

var _profile := "standard"
var reduce_motion := false
var pool: ManaPool
var bars: Control
var readout := Readout.new()
var shown := {"mana": 0.0, "focus": 0.0}      # the value drawn (eased a little)
var ghost := {"mana": 0.0, "focus": 0.0}      # the pale mark of what was just taken
var ghost_t := {"mana": 0.0, "focus": 0.0}    # how long the ghost has waited
var t := 0.0

# v2 (the duel)
var v2 := false
var duel: DuelMatch
var slot := 0
var roster: Variant                     # group rooms share one score list
var caster: Caster
var alpha := {"quill": 0.0, "ward": 0.0, "dash": 0.0}   # each fading element's opacity now
var last_change := {"quill": -1e9, "ward": -1e9, "dash": -1e9}
var crescent_t := -1e9                 # when the damage crescent was last struck
var crescent_ang := 0.0                # its direction round the screen (0: ahead/top, +: clockwise)
var caption: Label                     # one caption line (the refusal, the final test, the verdict...)
var word: Label                        # Victory / Defeat / Draw
var foe_label: Label                   # the foe's name under the dial's right pips (the bow)
var prompt: Label                      # "Bow (click)"
var caption_until := -1.0
var word_until := -1.0
var foe_until := -1.0
var caption_kind := ""                 # what the caption says now: "refused", "guide", "final_test", "verdict", "round"
var cast_name: Label                   # the cast line: your own spell's name in its school's colour...
var cast_note: Label                   # ... and after it what became of it ("Crumbled", "Fizzled  ·  why"), in ink
var cast_until := -1.0
var _cast := {}                        # the cast line's spell: {ev, name, note, color, wait (charged, not fired yet)}
var _cast_side := -1                   # where it stands (NameSpot): -1 new, 0 over his hat, 1 left of his head, 2 right, 3 on his back
var _pending_caption := {}             # {ev, text, at}: an instant spell's line waits hud.caption_s[0] after the release
var _seen := {}                        # combinations cast cleanly (SpellLabel.caption_kind)
var _prev := {}                        # the values each element showed last tick (change detection)
var _start_t := -1e9                   # the round's start (the dial's scale)
var _end_t := -1e9                     # the round's end (the fade, the dial's move)


## The HUD for `p` (a Caster's pool), under `parent`.
static func attach(parent: Node, p: ManaPool) -> OrdanHud:
	var h := OrdanHud.new()
	h.name = "OrdanHud"
	h.layer = 5
	h.pool = p
	h.bars = Control.new()
	h.bars.name = "Bars"
	h.bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.bars.draw.connect(h._draw_bars)
	h.add_child(h.bars)
	h.add_child(h.readout)
	if parent is Courtyard:
		h.readout.bind_caster((parent as Courtyard).casting, false)
	parent.add_child(h)
	if p != null:
		for k: String in ["mana", "focus"]:
			h.shown[k] = h._value(k)
			h.ghost[k] = h.shown[k]
	return h


func _ready() -> void:
	add_to_group(&"ordan_motion_preferences")
	var save := get_node_or_null("/root/Save")
	var prefs: Variant = save.get_value("settings", {}) if save != null else {}
	if prefs is Dictionary and prefs.has("camera_motion"):
		set_motion_preference(str(prefs.camera_motion))


## A11: use the same live choice as the camera. Only presentation changes.
## Keep the player's real focus penalty, combat clock, resource costs and cues.
func set_motion_preference(mode: String) -> void:
	reduce_motion = mode in ["reduced", "off"]
	if v2 and is_instance_valid(duel):
		_place_labels()
	if bars != null:
		bars.queue_redraw()


## The HUD's ink (cream) and the dark soft rim under it (hud_hub.md A2 rule 6).
static func ink(a := 1.0) -> Color:
	var c := Tuning.arr("hud.ink")
	return Color(float(c[0]), float(c[1]), float(c[2]), a)


static func rim(a := -1.0) -> Color:
	var c := Tuning.arr("hud.rim")
	return Color(float(c[0]), float(c[1]), float(c[2]), float(c[3]) if a < 0.0 else a)


## v2: the duel's HUD for `m`'s duellist in `slot_` (the player's).
func bind_duel(m: DuelMatch, slot_ := 0) -> void:
	v2 = true
	duel = m
	slot = slot_
	caster = m.casters[slot_]
	readout.bind_caster(caster, true)
	readout.changed.connect(_retire_spell_caption)
	if caster != null:
		pool = caster.pool
		caster.cast.connect(_on_cast)
		if caster.has_signal("refused"):
			caster.connect("refused", _on_refused)
		caster.charged.connect(_on_charged)
		caster.charge_ended.connect(_on_charge_ended)
		caster.fizzled.connect(func(_s: Stroke, _at: Vector3, why: String) -> void: _fizzle(why))
	var w := m.wizard(slot_)
	if w != null and w.f != null:
		w.f.hit_taken.connect(_on_hit)
	m.phase_changed.connect(_on_phase)
	m.round_ended.connect(_on_round_ended)
	m.match_ended.connect(_on_match_ended)
	if m.opts.get("open_arena", false) or m.opts.get("coop", false):
		m.respawned.connect(_on_respawned)
	caption = _label("Caption", Tuning.f("hud.caption_px"))
	cast_name = _label("CastName", Tuning.f("name_label.px"))
	cast_note = _label("CastNote", Tuning.f("name_label.note_px"))
	for l: Label in [cast_name, cast_note]:
		l.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.09, 0.9))
		l.autowrap_mode = TextServer.AUTOWRAP_OFF   # (one line in every language: test_cast_caption)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	word = _label("Word", Tuning.f("hud.word_px"))
	foe_label = _label("FoeName", Tuning.f("hud.caption_px"))
	prompt = _label("BowPrompt", Tuning.f("hud.caption_px"))
	if m.score.size() > 2 or (m.opts.get("coop", false) and m.score.size() > 1):
		roster = load("res://scripts/duel/party_roster.gd").attach(self)
	for l: Label in [caption, cast_name, cast_note, word, foe_label, prompt]:
		l.visible = false
	_on_phase(m.phase, m.round_i)


## A fresh body shares the seat's wand, pool, camera and spell history.
## Reconnect the hit cue once, without adding duplicate HUDs or listeners.
func _on_respawned(seat: int) -> void:
	if seat != slot:
		return
	var body := duel.wizard(slot).f
	if is_instance_valid(body) and not body.hit_taken.is_connected(_on_hit):
		body.hit_taken.connect(_on_hit)
	pool = caster.pool
	for key: String in ["mana", "focus"]:
		shown[key] = _value(key)
		ghost[key] = shown[key]
		ghost_t[key] = 0.0
	_prev.clear()
	readout.clear()
	_pending_caption.clear()
	_clear_cast()
	caption_until = t
	crescent_t = -1e9
	for key: String in alpha:
		alpha[key] = 0.0
		last_change[key] = -1e9


func _label(n: String, px: float) -> Label:
	var l := Label.new()
	l.name = n
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", OrdanFonts.name_font(Loc.code()))
	l.add_theme_font_size_override("font_size", int(round(px * _k())))
	l.add_theme_constant_override("outline_size", int(Tuning.f("hud.outline_px")))
	l.add_theme_color_override("font_color", ink())
	l.add_theme_color_override("font_outline_color", rim(Tuning.f("hud.scrim_a")))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # (never cut: wrap; Thai and CJK break by the TextServer's rules)
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	add_child(l)
	return l


func _value(k: String) -> float:
	if pool == null:
		return 0.0
	return pool.mana if k == "mana" else pool.focus


func _max(k: String) -> float:
	return Tuning.f("mana.max" if k == "mana" else "focus.max")


func _vs() -> Vector2:
	return bars.get_viewport_rect().size if bars != null and bars.is_inside_tree() else Vector2(1600, 900)


func _k() -> float:
	return _vs().y / 900.0


func _process(dt: float) -> void:
	tick(dt)


## One HUD step of `dt` seconds (the tests drive it by hand).
func tick(dt: float) -> void:
	t += dt
	readout.tick(dt)
	_place_readout()
	for k: String in ["mana", "focus"]:
		var v := clampf(_value(k), 0.0, _max(k))
		shown[k] = v
		if v >= float(ghost[k]):
			ghost[k] = v
			ghost_t[k] = 0.0
		else:
			ghost_t[k] = float(ghost_t[k]) + dt
			if float(ghost_t[k]) > Tuning.f("hud.ghost_s"):
				ghost[k] = maxf(v, float(ghost[k]) - _max(k) * dt * 1.5)
	if v2:
		_tick_v2(dt)
	bars.queue_redraw()


# ------------------------------------------------------------------------------------------------ v2: states

func _ward() -> DuelWard:
	return DuelWard.of(duel.wizard(slot)) if duel != null else null


func _dodge() -> DuelDodge:
	var w := duel.wizard(slot) if duel != null else null
	return DuelDodge.of_fighter(w.f) if w != null else null


func _tick_v2(dt: float) -> void:
	if duel == null or not is_instance_valid(duel):
		return
	if roster != null:
		roster.refresh()
	# the quill: not full, drawing (the cost preview), low
	var mana := float(shown["mana"])
	var prev_mana := float(_prev.get("mana", mana))
	var pv: Dictionary = caster.preview if caster != null and is_instance_valid(caster) else {}
	_fade("quill", mana < _max("mana") - 0.01 or not pv.is_empty() or mana < Tuning.f("hud.low_mana") or absf(mana - prev_mana) > 1e-4, dt)
	_prev["mana"] = mana
	# the Ward arc: not full, broken, sealed
	var wd := _ward()
	var ws: Dictionary = wd.state() if wd != null else {}
	_fade("ward", not ws.is_empty() and (float(ws.hp) < float(ws.max) - 0.01 or float(ws.broken_left_s) > 0.0 or bool(ws.sealed)), dt)
	# the dash diamonds: only after a dash (a charge spent, refilling)
	var dd := _dodge()
	var ds: Dictionary = dd.state() if dd != null else {}
	_fade("dash", not ds.is_empty() and int(ds.charges) < int(ds["max"]), dt)
	# captions
	if caption_kind == "guide" and is_instance_valid(caster) and is_instance_valid(caster.input) and caster.input.drawing:
		caption_until = t
	if not _pending_caption.is_empty() and t >= float(_pending_caption.at):
		if _pending_caption.get("ev") != null:
			_name_cast(_pending_caption.ev, false)
		_pending_caption = {}
	caption.visible = t < caption_until
	# a streaming Beam keeps its name while it streams
	if not _cast.is_empty() and _cast.ev != null and is_instance_valid(caster) and caster.beam_held() and caster.last_event == _cast.ev:
		cast_until = maxf(cast_until, t + Tuning.f("hud.cast_line_after_beam_s"))
	# (a partner's spell joined this one after it was named: TeamCast gives it its new name)
	if not _cast.is_empty() and _cast.ev != null and _cast.name != "" and _cast.name != _cast.ev.name_local:
		_name_cast(_cast.ev, _cast.wait)
	cast_name.visible = cast_text() != ""
	cast_note.visible = cast_name.visible
	word.visible = t < word_until
	foe_label.visible = t < foe_until and duel.phase == "bow"
	prompt.visible = duel.phase == "bow" and not bool(duel.bowed[slot]) and (roster == null or not duel.is_out(slot))
	_place_labels()


## An element that fades (hud_hub.md A2 rule 3): in over hud.fade_in_s, held while `active` (changing), out over
## hud.fade_out_s from hud.linger_s after its last change.
func _fade(e: String, active: bool, dt: float) -> void:
	if active:
		last_change[e] = t
	var hold := t - float(last_change[e]) <= Tuning.f("hud.linger_s")
	var a := float(alpha[e])
	if hold:
		a = minf(1.0, a + dt / maxf(1e-3, Tuning.f("hud.fade_in_s")))
	else:
		a = maxf(0.0, a - dt / maxf(1e-3, Tuning.f("hud.fade_out_s")))
	alpha[e] = a


## The round's end fades the self cluster out (hud.fade_s); 1 while the round is fought.
func _end_k() -> float:
	if roster != null and duel.is_out(slot):
		return 0.0
	if duel == null or (duel.phase != "over" and duel.phase != "match_over"):
		return 1.0
	return clampf(1.0 - (t - _end_t) / maxf(1e-3, Tuning.f("hud.fade_s")), 0.0, 1.0)


func _on_phase(p: String, round_i: int) -> void:
	if p in ["bow", "over", "match_over"]:
		readout.clear()
		if p == "bow":
			_retire_spell_caption()
	match p:
		"bow":
			_start_t = t
			_end_t = -1e9
			_clear_cast()
			prompt.text = Loc.t("Bow (click)")
			if round_i == 1 and DuelMatch.HatHand.offered(duel):
				prompt.text += "\n" + Loc.t("H: straighten your hat")
			if duel.opts.get("coop", false):
				return
			var title := Loc.t("Round %d") % (round_i + int(duel.opts.get("cup_offset", 0)))
			if duel.opts.get("open_arena", false):
				title = Loc.t("Deathmatch") + "    /    " + Loc.t("You") + "  " + Teams.LETTERS[slot]
			elif duel.opts.get("teams", false):
				title += "    /    " + Teams.title(duel.score.size()) + "    /    " + Loc.t("You") + "  " + Teams.LETTERS[slot]
			elif roster != null:
				title += "    /    " + Loc.t("Last wizard standing")
			else:
				foe_label.text = Loc.t(duel.foe_name())
				foe_until = t + Tuning.f("hud.foe_name_s")
			_show_caption(title, "round", Tuning.f("hud.foe_name_s"))
		"final_test":
			if duel.first_matches:
				_show_caption(Loc.t("Final test: Wards are sealed, mana flows twice as fast."), "final_test", Tuning.f("hud.final_caption_s"))
		"over", "match_over":
			if _end_t < 0.0:
				_end_t = t


## The verdict the world cannot show: the time-out's (who lost fewer voxels) and a drawn round.
func _on_round_ended(info: Dictionary) -> void:
	_end_t = t
	# (a spell that left in the round's last moment is still named, under the verdict: the two never share a line)
	if _pending_caption.get("ev") != null:
		_name_cast(_pending_caption.ev, false)
	_pending_caption = {}
	caption_until = t
	if duel.opts.get("coop", false):
		return
	if roster != null:
		var winner := int(info.get("winner_slot", -1))
		var verdict := Loc.t("Round drawn")
		if duel.opts.get("open_arena", false):
			verdict = _group_winner(winner) if winner >= 0 else Loc.t("Draw")
		elif duel.opts.get("teams", false) and info.get("cause") == "time" and winner >= 0:
			verdict = Loc.t("Time. %s lost fewer voxels.") % Teams.lineup(winner, duel.score.size())
		elif winner >= 0:
			verdict = (Loc.t("Round %d") % duel.round_i) + "    /    " + _group_winner(winner)
		_show_caption(verdict, "verdict", Tuning.f("hud.verdict_s"))
		return
	var v := verdict_of(info, slot)
	if v != "":
		_show_caption(Loc.t(v), "verdict", Tuning.f("hud.verdict_s"))
	elif info.get("contact") is Dictionary:
		var contact: Dictionary = info.contact
		var cause := String(info.get("cause", "")).capitalize()
		var school := String(contact.get("school", "")).capitalize()
		var part := String(contact.get("part", "")).capitalize()
		var who := Loc.t("You fell") if info.get("loser_slot") == slot else Loc.t("Your foe fell")
		var detail := "%s  ·  %s\n%s   %s  /  %s" % [who, Loc.t(cause), Loc.t("Last hit"), Loc.t(school), Loc.t(part)]
		_show_caption(detail, "verdict", Tuning.f("hud.verdict_s"))


## The English verdict line for a round's `info` as `slot_` sees it ("" when the world says it: a body out).
static func verdict_of(info: Dictionary, slot_: int) -> String:
	var c := String(info.get("cause", ""))
	var w := int(info.get("winner_slot", -1))
	if c == "time":
		return "Time. You were wounded less." if w == slot_ else "Time. Your foe was wounded less."
	if c == "draw":
		return "Time. Equal wounds: a draw."
	if w < 0:
		return "Round drawn"
	return ""


## The match's word as `slot_` sees it.
static func word_of(winner: int, slot_: int) -> String:
	if winner < 0:
		return "Draw"
	return "Victory" if winner == slot_ else "Defeat"


func _group_winner(winner: int) -> String:
	if duel.opts.get("teams", false):
		var side := Loc.t("Your team") if duel.same_team(winner, slot) else Loc.t("Opponents")
		return Loc.t("Winner") + "    " + Teams.lineup(winner, duel.score.size()) + "    ·    " + side
	var title := Loc.t("Winner") + "    " + Teams.LETTERS.substr(winner, 1)
	if winner == slot:
		title += "    ·    " + Loc.t("You")
	return title


func _on_match_ended(winner: int, score: Array) -> void:
	if duel.opts.get("coop", false):
		word.text = Loc.t("Victory") if winner == 0 else Loc.t("Defeat")
		word_until = t + Tuning.f("duel.match_end_s")
		return
	var won_together := winner >= 0 and score.size() > 2 and duel.same_team(winner, slot)
	word.text = Loc.t("Victory") if won_together else Loc.t(word_of(winner, slot))
	word_until = t + Tuning.f("duel.match_end_s")
	if score.size() > 2:
		if winner >= 0:
			_show_caption(_group_winner(winner), "verdict", Tuning.f("duel.match_end_s"))
		return
	# The caption can award the last round to one wizard while the match is tied.
	if winner < 0 and score[slot] > 0:
		word.text += "   %d – %d" % [score[slot], score[1 - slot]]
	# A drawn last round can still give one player the match on score.
	# Say which result is the draw, using the existing localized line.
	if winner >= 0 and duel != null and duel.last.get("cause", "") == "draw":
		_show_caption(Loc.t("Round drawn"), "verdict", Tuning.f("duel.match_end_s"))


# Reuse the local spell caption, including its outline, wrapping and
# position. No new camera marker, learner history entry or network notice.
static func guide_line(order: String, spell: String, tip: String, face: Font, px: int, width: float) -> String:
	var title := order if spell.is_empty() else order + "   ·   " + spell
	if face.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x < width - 8.0 \
			and face.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x < width - 8.0:
		return title + "\n" + tip
	# On a narrow canvas leave both lines to the order and the advice.
	return order + "   ·   " + tip


func guide_bolt(ev: CastEvent, order: String, tip: String) -> void:
	if not v2 or slot != 0 or duel.networked or not duel.opts.get("school_lab", false) \
			or duel.phase not in ["fight", "final_test"] or caster.charge == null or caster.charge.ev != ev:
		return
	if t < caption_until and caption_kind not in ["round", "spell", "guide"]:
		return
	var face := caption.get_theme_font("font")
	var px := roundi(Tuning.f("hud.caption_px") * _k())
	var width := _vs().x * Tuning.f("hud.caption_max_w_frac")
	_pending_caption.clear()
	var title := ev.name_local if not SpellLabel.caption_kind(ev, _seen, false, name_mode()).is_empty() else ""
	_show_caption(guide_line(order, title, tip, face, px, width), "guide", caster.charge.duration_s)
	caster.charge_ended.connect(_end_guide, CONNECT_ONE_SHOT)


func dismiss_guide() -> void:
	if caption_kind == "guide":
		caption_until = t
		caption.visible = false


func _end_guide(_ev: CastEvent, how: String) -> void:
	if caption_kind != "guide":
		return
	if how in ["fired", "auto"] and duel.phase in ["fight", "final_test"]:
		# cast already counted the discovery. Keep the same title and tip
		# together instead of replacing them with the name alone.
		_pending_caption.clear()
		caption_until = t + 2.8
	else:
		dismiss_guide()


## A previous name must not arrive over a new charge or a refused cast.
## The guide, objectives, warnings and verdict have independent lifetimes.
## The duel receipt and the persistent heart share the same left edge.
## Keep the receipt above the heart on release and after a viewport resize.
func _place_readout() -> void:
	if v2 and readout.visible:
		var top := _health_rect().position.y
		readout.position.y = roundf(top - 6.0 * _k() - readout.size.y)


func _retire_spell_caption() -> void:
	_place_readout()
	_pending_caption.clear()
	if readout.stage == "cancelled":
		_clear_cast()
	if caption_kind == "spell":
		caption_until = t
		caption.visible = false


# ------------------------------------------------------------------------------------------------ v2: the cast line
# (docs/tech/glyph_reading.md part B: your own spell is always named, on a line of its own that no notice takes)

## The player's "Spell names" setting: "always" (the default), "discoveries" (new, mixed, backfired and still being
## learned) or "off" (no names; what went wrong is still said).
static func name_mode() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var save := tree.root.get_node_or_null("Save") if tree != null else null
	var prefs: Variant = save.get_value("settings", {}) if save != null else {}
	var mode: String = str(prefs.get("spell_names", "always")) if prefs is Dictionary else "always"
	return mode if mode in ["off", "discoveries"] else "always"


## What became of a cast that did not come out clean, in the player's language ("" for a clean one).
static func outcome_note(ev: CastEvent) -> String:
	if ev == null or ev.spec == null:
		return ""
	var q := ev.result.quality if ev.result != null else ev.spec.quality
	# Composition may stabilize a backfire or turn a clean stroke weak.
	if ev.spec.quality == RecognitionResult.Quality.CRUMBLE:
		q = ev.spec.quality
	if ev.spec.backfire or q == RecognitionResult.Quality.BACKFIRE:
		return Loc.t("Backfire")
	if q == RecognitionResult.Quality.CRUMBLE:
		return Loc.t("Unclear ending") if ev.result != null and ev.result.unclear & RecognitionResult.UNCLEAR_ENDING else Loc.t("Crumbled")
	return Loc.t("Mixture") if q == RecognitionResult.Quality.MIXTURE else ""


## The line each fizzle says after "Fizzled": the Caster's fizzled reasons, and a charge that ended unfired.
static func fizzle_line(why: String) -> String:
	match why:
		"no_echo": return Loc.t("Nothing to repeat")
		"wand_lost", "fizzled": return Loc.t("The charge was lost with the wand")
		"round_end", "dropped": return Loc.t("The charge faded as the round ended")
	return Loc.t("The line could not be read")


## The cast line now: the name and what became of it ("" when none shows).
func cast_text() -> String:
	if cast_name == null or t >= cast_until or _cast.is_empty():
		return ""
	if caption_kind == "guide" and t < caption_until and _cast.name != "" and caption.text.contains(_cast.name):
		return ""   # (the guide's own title carries the name)
	return "  ·  ".join(PackedStringArray([_cast.name, _cast.note])) if _cast.name != "" and _cast.note != "" else String(_cast.name) + String(_cast.note)


func _clear_cast() -> void:
	_cast = {}
	cast_until = t


func _name_cast(ev: CastEvent, wait: bool) -> void:
	var c := Caster.school_color(ev.school())
	# Separate the order from the title so a long localized name can
	# wrap onto two rows without changing the spell or its book entry.
	var note := outcome_note(ev)
	var ordered := Readout.ordered_title(ev.name_local, ev.spec.subject, ev.spec.payload)
	if ordered != ev.name_local:
		var order := ordered.trim_prefix(ev.name_local).strip_edges().trim_prefix("·").strip_edges()
		note = order if note == "" else order + "  ·  " + note
	_set_cast(ev, ev.name_local, note, c, 1e9 if wait else t + float((Tuning.arr("hud.caption_s"))[1]))
	_cast.wait = wait


func _set_cast(ev: CastEvent, title: String, note: String, c: Color, until: float) -> void:
	if ev == null or _cast.get("ev") != ev:
		_cast_side = -1
	_cast = {"ev": ev, "name": title, "note": note, "wait": false}
	cast_name.text = title
	cast_note.text = note
	cast_name.add_theme_color_override("font_color", Color(c.lerp(Color(1.0, 0.97, 0.9), 0.45), 1.0))
	cast_until = until
	_place_labels()


## A charged spell is named at once: its name was fixed at the release, and it stays until it is fired and a moment after.
func _on_charged(ev: CastEvent) -> void:
	_pending_caption = {}
	if SpellLabel.caption_kind(ev, _seen, false, name_mode()) != "" and ev.name_local != "":
		_name_cast(ev, true)
	else:
		_clear_cast()


func _on_charge_ended(ev: CastEvent, how: String) -> void:
	if how in ["fired", "auto"]:
		if not _cast.is_empty() and _cast.ev == ev:
			cast_until = t + Tuning.f("hud.cast_line_after_fire_s")
			_cast.wait = false
	else:
		_fizzle(how)


func _fizzle(why: String) -> void:
	_pending_caption = {}
	_set_cast(null, "", Loc.t("Fizzled") + "  ·  " + fizzle_line(why), ink(), t + Tuning.f("hud.verdict_s"))


func _on_cast(ev: CastEvent) -> void:
	# The receipt shows the actual release and ending. Only the line by the
	# wizard carries the name, leaving the lesson and verdict lane untouched.
	readout.released(ev)
	var kind := SpellLabel.caption_kind(ev, _seen, true, name_mode())
	if kind == "" or ev.name_local == "":
		_clear_cast()
		return
	if not _cast.is_empty() and _cast.ev == ev:
		_name_cast(ev, true)      # (named at the charge; read again, a partner's spell may have joined it: TeamCast)
		return
	_pending_caption = {"ev": ev, "text": ev.name_local, "at": t + float((Tuning.arr("hud.caption_s"))[0])}


func _on_refused(ev: CastEvent) -> void:
	if ev == null:
		_refusal("")
		return
	_refusal(ev.get_meta("banned_school", ""), refused_form(ev))


## The form a refused cast asked for.
static func refused_form(ev: CastEvent) -> String:
	if ev.has_meta(&"unavailable_form"):
		return str(ev.get_meta(&"unavailable_form"))
	return ev.spec.form if ev.spec != null else ""


func _refusal(ban: Variant, form: Variant = "") -> void:
	var line := Loc.t("That form has no power in a duel yet.")
	if ban is String and ban in VfxData.arr("vfx.bolt_schools"):
		line = Loc.t("%s is banned for this duel.") % Loc.t(ban.capitalize())
	elif form is String and not Grammar.ending(form).is_empty():
		line = Loc.t(form.capitalize()) + "  ·  " + line
	_pending_caption = {}
	_clear_cast()
	_show_caption(line, "refused", Tuning.f("hud.verdict_s"))


## A one-shot HUD event for the guest's own spell. Send only naming inputs.
## The recipient uses its own language and teaching history, never the host's.
## `charge`: "" a spell that left the wand, "wait" one that waits charged (named at once, like the host's own).
static func duel_notice(ev: CastEvent, refused := false, charge := "") -> Dictionary:
	if refused:
		if ev != null and ev.has_meta("banned_school"):
			return {"refused": true, "ban": ev.get_meta("banned_school")}
		var form := refused_form(ev) if ev != null else ""
		return {"refused": true, "form": form} if form != "" else {"refused": true}
	if ev == null or ev.spec == null:
		return {}
	var s := ev.spec
	var parts: Dictionary = Grammar.extras(s).get("name_parts", {})
	# A head hit or Arcane stabilization can change the raw reading.
	# Send the actual spell's quality so both seats describe the same result.
	return {"school": s.subject, "payload": s.payload, "form": s.form, "size": s.size_class,
		"inverse": s.polarity != RecognitionResult.Polarity.NORMAL, "third": parts.get("third", ""), "charge": charge,
		"unclear": ev.result.unclear if ev.result != null else 0,
		"quality": RecognitionResult.Quality.BACKFIRE if s.backfire else s.quality}


func apply_notice(data: Variant) -> void:
	if not v2 or not data is Dictionary or duel == null or duel.phase not in ["fight", "final_test"]:
		return
	if data.get("refused") is bool and data.refused:
		readout.no_cast()
		_refusal(data.get("ban", ""), data.get("form", ""))
		return
	if data.get("fizzled") is String:
		readout.no_cast()
		_fizzle(data.fizzled)
		return
	for key in ["school", "payload", "form", "third"]:
		if not data.get(key) is String or data[key].length() > 64:
			return
	if not data.get("inverse") is bool or not data.get("size") is int or not data.get("quality") is int \
			or not data.get("unclear", 0) is int or not data.get("charge", "") is String:
		return
	if data["size"] not in RecognitionResult.Size.values() or data.quality not in RecognitionResult.Quality.values():
		return
	if Grammar.school(data.school).is_empty() or Grammar.ending(data.form).is_empty():
		return
	if data.payload != "" and Grammar.school(data.payload).is_empty():
		return
	var parts := Grammar.name_parts(data.school, data.payload, data.form, data.inverse, "", data["size"])
	if data.third != "":
		if not SpellNames.catalog().has(data.third):
			return
		parts.third = data.third
	# Presentation only, including the local wand readout. No cast,
	# mana charge or signal is executed on a replicated court.
	var ev := CastEvent.new()
	ev.spec = SpellSpec.new()
	ev.spec.subject = data.school
	ev.spec.payload = data.payload
	ev.spec.form = data.form
	ev.spec.quality = data.quality
	ev.spec.polarity = RecognitionResult.Polarity.REVERSED if data.inverse else RecognitionResult.Polarity.NORMAL
	ev.result = RecognitionResult.new()
	ev.result.quality = data.quality
	ev.result.unclear = data.get("unclear", 0)
	ev.name_local = SpellNames.render(parts, caster.language)
	if data.get("charge", "") == "wait":
		readout._charged(ev)
		_on_charged(ev)
		return
	if not _cast.is_empty() and _cast.wait and _cast.ev != null and _cast.ev.spec.form == ev.spec.form:
		_cast.ev = ev   # (the charge he was told of has left the wand)
		_on_cast(ev)
		_on_charge_ended(ev, "fired")
		return
	_on_cast(ev)


## A blow on the player: the crescent toward the foe, only when he was off the view.
func _on_hit(_f: Fighter, res: Dictionary) -> void:
	# Beast attacks have no opposing wizard to point at.
	if not is_instance_valid(duel) or duel.opts.get("coop", false):
		return
	var source: int
	if duel.score.size() > 2:
		# Replica hurt notifications carry no attacker. Never suggest the
		# player opposite the local seat dealt an unattributed blow.
		if not res.get("source_slot") is int or res.source_slot == slot or duel.is_out(slot):
			return
		source = res.source_slot
	else:
		source = 1 - slot
	var me := duel.wizard(slot)
	var foe := duel.wizard(source)
	var cam: Variant = duel.cams[slot]
	if me == null or foe == null or me.f == null or foe.f == null or not (cam is MagisterCam):
		return
	var d := foe.f.torso.global_position - me.f.torso.global_position
	var fwd := (cam as MagisterCam).flat_forward()
	var ang := atan2(fwd.cross(Vector3(d.x, 0.0, d.z).normalized()).y, fwd.dot(Vector3(d.x, 0.0, d.z).normalized()))
	if absf(rad_to_deg(ang)) > Tuning.f("hud.dmg_offview_deg"):
		crescent_t = t
		crescent_ang = -ang


# A short exercise prompt belongs under the dial. The first Light name
# can arrive after the hit, so let its result name the spell once.
func lesson_notice(line: String, life: float, revealed: bool) -> void:
	if not v2 or not is_instance_valid(duel) or not duel.opts.get("school_lab", false) \
			or duel.phase != "fight" or (caption_text() != "" and caption_kind in ["verdict","refused","final_test"]):
		return
	if revealed:
		_pending_caption.clear()
	_show_caption(line, "round", life, true)


func _show_caption(text: String, kind: String, life: float, lesson := false) -> void:
	var px := roundi((23.0 if lesson else Tuning.f("hud.caption_px")) * _k())
	if caption.get_theme_font_size("font_size") != px:
		caption.add_theme_font_size_override("font_size", px)
	caption.text = text
	caption_kind = kind
	caption_until = t + life
	caption.visible = true
	_place_labels()


## What the caption says now ("" when none shows).
func caption_text() -> String:
	return caption.text if caption != null and t < caption_until else ""


func _place_labels() -> void:
	var vs := _vs()
	var k := _k()
	var mw := vs.x * Tuning.f("hud.caption_max_w_frac")
	var lines := Tuning.f("hud.caption_max_lines")
	var dial := _dial_centre()
	var r := Tuning.f("hud.dial_r_px") * k
	var line_h := Tuning.f("hud.caption_px") * k * 1.4
	var cap_h := line_h * lines
	var q := _quill_rect()
	_place_cast(vs, k)
	if caption_kind in ["refused", "guide"]:
		# While aiming, both school seals project below the reticle. Keep
		# the two-line guide between the seals and the self cluster.
		caption.position = Vector2(q.position.x, q.position.y - vs.y * 0.09 - cap_h if caption_kind == "guide" \
			else q.position.y - vs.y * Tuning.f("hud.caption_above_frac") - cap_h)
		caption.size = Vector2(mw, cap_h)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	else:
		caption.position = Vector2(vs.x * 0.5 - mw * 0.5, dial.y + r * 2.6)
		caption.size = Vector2(mw, cap_h)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var wh := Tuning.f("hud.word_px") * k * 1.5
	word.size = Vector2(mw, wh)
	word.position = Vector2(vs.x * 0.5 - mw * 0.5, vs.y * Tuning.f("hud.word_y_frac") - wh * 0.5)
	# Reserve the word's line as soon as the last round is decided. A time
	# verdict then stays below it from the slow-motion beat to the fade.
	if caption_kind == "verdict" and (word.visible or (duel != null and duel.decided)):
		# (a system's CJK and Thai fallback faces make both lines taller than their boxes: raise the pair off the centre box)
		var over := maxf(0.0, word.size.y + caption.size.y - (vs.y * float(Tuning.arr("hud.centre_box")[0]) - word.position.y))
		word.position.y = maxf(0.0, word.position.y - over)
		caption.position.y = word.get_rect().end.y
	foe_label.size = Vector2(mw * 0.5, cap_h * 0.5)
	foe_label.position = Vector2(dial.x + r * 1.5, dial.y + r * 1.4)
	foe_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	prompt.size = Vector2(mw, cap_h)
	prompt.position = Vector2(vs.x * 0.5 - mw * 0.5, vs.y * Tuning.f("hud.prompt_y_frac"))


## The cast line stands where the campaign's name does, by the same rule (NameSpot; docs/tech/glyph_reading.md B9): over
## his hat, clear of his aim, his glyph, everyone else, their glyphs and the foe's name tag. With no view of himself, above
## the self cluster. What became of the spell stands beside the name, or under it when both are too long for one row.
func _place_cast(vs: Vector2, k: float) -> void:
	for pair: Array in [[cast_name, "name_label.px"], [cast_note, "name_label.note_px"]]:
		var l: Label = pair[0]
		var px := roundi(Tuning.f(pair[1]) * k)
		if l.get_theme_font_size("font_size") != px:
			l.add_theme_font_size_override("font_size", px)
		l.add_theme_constant_override("outline_size", roundi(Tuning.f("name_label.outline_px") * k))
		l.size = Vector2.ZERO
		l.size = l.get_combined_minimum_size() if l.text != "" else Vector2.ZERO
	var a := cast_name.size
	var b := cast_note.size
	var space := Tuning.f("name_label.gap_px") * k if a.x > 0.0 and b.x > 0.0 else 0.0
	var row := a.x + space + b.x <= vs.x * Tuning.f("name_label.max_w_frac")
	var size := Vector2(a.x + space + b.x, maxf(a.y, b.y)) if row else Vector2(maxf(a.x, b.x), a.y + b.y)
	var at := Vector2(_quill_rect().position.x, _quill_rect().position.y - vs.y * Tuning.f("hud.caption_above_frac") - size.y)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var w: Wizard = duel.wizard(slot) if is_instance_valid(duel) else null
	if cam != null and w != null and is_instance_valid(w) and w.f != null and is_instance_valid(w.f.head):
		var head := w.f.head.global_position
		var hat := head + Vector3.UP * Tuning.f("name_label.above_head_m")
		if not cam.is_position_behind(head) and not cam.is_position_behind(hat):
			var got := Spot.place(cam.unproject_position(hat), cam.unproject_position(head), size, vs, _not_over(cam, vs), 0.0, _cast_side)
			_cast_side = got.side
			at = got.at
	cast_name.position = at + (Vector2(0.0, (size.y - a.y) * 0.5) if row else Vector2((size.x - a.x) * 0.5, 0.0))
	cast_note.position = at + (Vector2(a.x + space, (size.y - b.y) * 0.5) if row else Vector2((size.x - b.x) * 0.5, a.y))


## What the cast line may not cover on `cam`'s screen.
func _not_over(cam: Camera3D, vs: Vector2) -> Array[Rect2]:
	var out: Array[Rect2] = [Spot.aim_box(vs)]
	for i in duel.casters.size():
		out.append(Spot.glyph_box(cam, duel.inputs[i] if i < duel.inputs.size() else null))
		var w: Wizard = duel.wizard(i)
		if i != slot and w != null and is_instance_valid(w) and w.f != null and is_instance_valid(w.f.head) and is_instance_valid(w.f.torso):
			out.append(Spot.body_box(cam, w))
	var hand := DuelMatch.Book.of(duel.wizard(slot))
	if hand != null and hand.open:
		out.append(hand.volume.screen_box(cam))   # (the open pages in his other hand)
	var tag := duel.court.get_node_or_null("FoeNameTag") if is_instance_valid(duel.court) else null
	if tag != null and tag.text() != "":
		out.append(tag.label.get_global_rect())
	return out


# ------------------------------------------------------------------------------------------------ v2: what is seen

## The elements on the screen now (the calm budget, A2 rule 1): "health", "crosshair" (package A's, always), "dial", "quill",
## "ward", "dash", "crescent", "cast" (your spell's name), "caption", "word", "foe", "prompt", "roster", "life".
func visible_elements() -> Array:
	var out := ["crosshair"]
	if health_fraction() >= 0.0:
		out.append("health")
	if readout.visible:
		out.append("cast")
	if not v2:
		return out + ["mana", "focus"]
	if is_instance_valid(duel) and duel.opts.get("coop", false):
		out.append("waves")
	else:
		out.append("dial")
	if roster != null and roster.visible:
		out.append("roster")
		if not roster.life_notice().is_empty():
			out.append("life")
	var ek := _end_k()
	for e: String in ["quill", "ward", "dash"]:
		if float(alpha[e]) * ek > 0.01:
			out.append(e)
	if _crescent_a() > 0.01:
		out.append("crescent")
	if not readout.visible and cast_text() != "":
		out.append("cast")
	for pair: Array in [["caption", caption], ["word", word], ["foe", foe_label], ["prompt", prompt]]:
		if pair[1] != null and (pair[1] as Label).visible and (pair[1] as Label).text != "":
			out.append(pair[0])
	return out


## The screen rectangles of the elements (tests, probes). v1: {"health", "mana", "focus"}; v2: one per element in visible_elements.
func rects() -> Dictionary:
	if not v2:
		var practice := _rects_v1()
		if health_fraction() >= 0.0:
			practice["health"] = _health_rect()
		if readout.visible:
			practice["cast"] = readout.get_rect()
		return practice
	var k := _k()
	var q := _quill_rect()
	var r := Tuning.f("hud.ward_arc_r_px") * k
	var dp := Tuning.f("hud.dash_px") * k
	var dc := _dial_centre()
	var dr := Tuning.f("hud.dial_r_px") * k * _dial_scale()
	var dw := Tuning.f("hud.dial_w_px") * k * _dial_scale()
	var out := {"quill": q.grow(2.0 * k),
		"ward": Rect2(Vector2(q.position.x, q.position.y - Tuning.f("hud.cluster_gap_px") * k - 2.0 * r), Vector2(2.0 * r, 2.0 * r)),
		"dash": Rect2(Vector2(q.end.x - 3.0 * dp, q.position.y - Tuning.f("hud.cluster_gap_px") * k - dp), Vector2(3.0 * dp, dp)),
		"dial": Rect2(dc - Vector2(dw * 0.5, dr), Vector2(dw, 2.0 * dr))}
	if health_fraction() >= 0.0:
		out["health"] = _health_rect()
	if readout.visible:
		out["cast"] = readout.get_rect()
	var cr := Tuning.f("hud.crescent_px") * k
	if is_instance_valid(duel) and duel.opts.get("coop", false):
		out.erase("dial")
		var waves := get_node_or_null("CoopView") as Control
		if waves != null:
			out["waves"] = waves.get_rect()
	if roster != null:
		out["roster"] = roster.get_rect()
		if duel.opts.get("open_arena", false):
			out["dial"] = Rect2(dc - Vector2(51, 19) * k, Vector2(102, 38) * k)
			if not roster.life_notice().is_empty():
				out["life"] = roster.life_rect()
	out["crescent"] = Rect2(_crescent_at() - Vector2(cr, cr) * 0.5, Vector2(cr, cr))
	if cast_name != null and (not readout.visible or cast_text() != ""):
		out["cast"] = cast_name.get_global_rect().merge(cast_note.get_global_rect())
	for pair: Array in [["caption", caption], ["word", word], ["foe", foe_label], ["prompt", prompt]]:
		if pair[1] != null:
			out[pair[0]] = (pair[1] as Label).get_global_rect()
	return out


func _rects_v1() -> Dictionary:
	var vs := _vs()
	var k := vs.y / 900.0
	var w := Tuning.f("hud.width_px") * k
	var mh := Tuning.f("hud.mana_h_px") * k
	var fh := Tuning.f("hud.focus_h_px") * k
	var m := Tuning.f("hud.margin_px") * k
	var gap := Tuning.f("hud.gap_px") * k
	var focus_r := Rect2(m, vs.y - m - fh, w, fh)
	var mana_r := Rect2(m, focus_r.position.y - gap - mh, w, mh)
	var tremor := pool.tremor() if not reduce_motion and pool != null else 0.0
	if tremor > 0.0:
		var amp := Tuning.f("hud.shake_px") * k * tremor
		focus_r.position += Vector2(sin(t * 53.0), cos(t * 41.0)) * amp
	return {"mana": mana_r, "focus": focus_r}


func _quill_rect() -> Rect2:
	var vs := _vs()
	var k := _k()
	var qs := Tuning.arr("hud.quill_px")
	var mg := Tuning.arr("hud.self_margin_px")
	var w := float(qs[0]) * k
	var h := float(qs[1]) * k
	return Rect2(float(mg[0]) * k, vs.y - float(mg[1]) * k - h, w, h)


## The dial's scale now: x hud.dial_start[0] for hud.dial_start[1] s at a round's start; x hud.round_end_dial[1] at its end.
func _dial_scale() -> float:
	if reduce_motion:
		return 1.0
	if duel != null and (duel.phase == "over" or duel.phase == "match_over"):
		var u := clampf((t - _end_t) / maxf(1e-3, Tuning.f("hud.fade_s")), 0.0, 1.0)
		return lerpf(1.0, float(Tuning.arr("hud.round_end_dial")[1]), u)
	var ds := Tuning.arr("hud.dial_start")
	if t - _start_t < float(ds[1]):
		return float(ds[0])
	return 1.0


func _dial_centre() -> Vector2:
	var vs := _vs()
	var y := vs.y * Tuning.f("hud.dial_top_frac")
	if not reduce_motion and duel != null and (duel.phase == "over" or duel.phase == "match_over"):
		var u := clampf((t - _end_t) / maxf(1e-3, Tuning.f("hud.fade_s")), 0.0, 1.0)
		y = lerpf(y, vs.y * float(Tuning.arr("hud.round_end_dial")[0]), u)
	return Vector2(vs.x * 0.5, y)


## The dial's opacity: hud.dial_alpha, full the last hud.dial_bright_s before the final test and before the end.
func dial_alpha() -> float:
	return 1.0 if dial_numeral() >= 0 or (duel != null and duel.phase in ["over", "match_over"]) else Tuning.f("hud.dial_alpha")


## The numeral inside the dial (seconds to the final test or to the end, in their last hud.dial_bright_s), -1 none.
func dial_numeral() -> int:
	if duel == null or not (duel.phase == "fight" or duel.phase == "final_test"):
		return -1
	var b := Tuning.f("hud.dial_bright_s")
	var to_ft := duel.final_test_at_s() - duel.clock
	if not duel.opts.get("open_arena", false) and duel.phase == "fight" and to_ft > 0.0 and to_ft <= b:
		return int(ceil(to_ft))
	var to_end := duel.round_s() - duel.clock
	if to_end > 0.0 and to_end <= b:
		return int(ceil(to_end))
	return -1


func _crescent_a() -> float:
	var life := Tuning.f("hud.dmg_crescent_s")
	var age := t - crescent_t
	return clampf(1.0 - age / maxf(1e-3, life), 0.0, 1.0) if age >= 0.0 and age < life else 0.0


## The crescent's place on the screen's edge band toward crescent_ang.
func _crescent_at() -> Vector2:
	var vs := _vs()
	var band := Tuning.f("hud.edge_band")
	var c := vs * 0.5
	var d := Vector2(sin(crescent_ang), -cos(crescent_ang))
	var half := vs * (0.5 - band * 0.5)
	var s := minf(half.x / maxf(1e-3, absf(d.x)), half.y / maxf(1e-3, absf(d.y)))
	return c + d * s


# ------------------------------------------------------------------------------------------------ drawing

static func _hex(key: String, a := 1.0) -> Color:
	var c := Color.hex((Tuning.i(key) << 8) | 0xff)
	return Color(c.r, c.g, c.b, a)


## The current body owns its health. Never follow the spectator camera, keep
## the last fighter across a return, or infer health from the Ward or mana.
func health_fraction() -> float:
	var w: Wizard
	if v2:
		if not is_instance_valid(duel):
			return -1.0
		w = duel.wizard(slot)
	else:
		var yard := get_parent() as Courtyard
		if not is_instance_valid(yard) or yard.wizards.is_empty():
			return -1.0
		w = yard.wizards[0]
	if not is_instance_valid(w) or not is_instance_valid(w.f):
		return -1.0
	if v2 and duel.opts.get("replica", false):
		return float(w.f.get_meta(&"ord_remote_vitality", -1.0))
	return w.f.vitality()


## Preserve both endpoints. A sliver of remaining life must never read as death.
static func health_percent(value: float) -> int:
	if value <= 0.0:
		return 0
	return 100 if value >= 1.0 else clampi(roundi(value * 100.0), 1, 99)


func _health_rect() -> Rect2:
	var k := _k()
	var anchor: Rect2 = _quill_rect() if v2 else _rects_v1().mana
	var above := Tuning.f("hud.cluster_gap_px") + 2.0 * Tuning.f("hud.ward_arc_r_px") if v2 else 0.0
	return Rect2(anchor.position - Vector2(0, 45 + above) * k, Vector2(260, 34) * k)


## A cut ruby, a quartered track and a number. The warning also reads in
## greyscale and with motion disabled. No easing or delay on a killing blow.
func _draw_health() -> void:
	var value := health_fraction()
	if value < 0.0:
		return
	var k := _k()
	var box := _health_rect()
	var low := value > 0.0 and value <= 0.25
	var metal := Color("ffe19a") if low else Color("c39860")
	var ruby := Vision.tone(_profile, true, Color("ff635b") if low else Color("e04358"))
	var dark := Color("100f20")
	var paper := Color("fff1ce")
	var origin := box.position
	var cut := 8.0 * k
	var plate := PackedVector2Array([origin + Vector2(cut, 0), Vector2(box.end.x - cut, origin.y),
		Vector2(box.end.x, origin.y + cut), box.end - Vector2(0, cut), box.end - Vector2(cut, 0),
		Vector2(origin.x + cut, box.end.y), Vector2(origin.x, box.end.y - cut), origin + Vector2(0, cut)])
	bars.draw_colored_polygon(plate, Color(dark, 0.93))
	plate.append(plate[0])
	bars.draw_polyline(plate, metal, maxf(1.0, k), true)
	var centre := origin + Vector2(20, 17) * k
	var heart := PackedVector2Array()
	for offset: Vector2 in [Vector2(0, 10), Vector2(-11, -1), Vector2(-11, -6),
			Vector2(-7, -10), Vector2(-3, -10), Vector2(0, -7), Vector2(3, -10),
			Vector2(7, -10), Vector2(11, -6), Vector2(11, -1)]:
		heart.append(centre + offset * k)
	bars.draw_colored_polygon(heart, ruby if value > 0.0 else dark)
	heart.append(heart[0])
	bars.draw_polyline(heart, paper, maxf(1.0, k), true)
	if low:
		bars.draw_line(centre - Vector2(0, 5) * k, centre, dark, 2.8 * k, true)
		bars.draw_circle(centre + Vector2(0, 3.5) * k, 1.5 * k, dark, true, -1.0, true)
	elif value > 0.0:
		bars.draw_line(centre - Vector2(8, 4) * k, centre - Vector2(5, 7) * k, paper, 2.0 * k, true)
	var track := Rect2(origin + Vector2(39, 11) * k, Vector2(153, 12) * k)
	bars.draw_rect(track, Color("493143"))
	if value > 0.0:
		var fill := Rect2(track.position, Vector2(maxf(1, track.size.x * value), track.size.y))
		bars.draw_rect(fill, ruby)
		bars.draw_rect(Rect2(fill.position, Vector2(fill.size.x, 3 * k)), ruby.lightened(0.43))
	for i in range(1, 4):
		var point := track.position + Vector2(track.size.x * i / 4.0, 0)
		bars.draw_line(point, point + Vector2(0, track.size.y), dark, maxf(1.0, 2 * k))
	bars.draw_rect(track.grow(k), metal, false, maxf(1.0, k))
	var font := OrdanFonts.name_font("en")
	var px := maxi(10, roundi(21 * k))
	var baseline := box.get_center().y + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	bars.draw_string(font, Vector2(origin.x + 197 * k, roundf(baseline)), "%d%%" % health_percent(value),
		HORIZONTAL_ALIGNMENT_CENTER, 56 * k, px, metal if low else paper)


func _draw_bars() -> void:
	_profile = Vision.mode()
	_draw_health()
	if v2:
		_draw_v2()
		return
	if pool == null:
		return
	var rs := _rects_v1()
	var k := bars.get_viewport_rect().size.y / 900.0
	if pool.has_meta(&"soot_ink"):
		_draw_soot(rs["mana"], k)
	else:
		_bar(rs["mana"], "mana", _hex("hud.mana_hex"), k)
	_bar(rs["focus"], "focus", _hex("hud.focus_hex"), k)
	_draw_warning(rs["focus"], "focus", 1.0)


## A still chevron points at the recovery threshold. It stays visible at zero
## and clear of the sliding resource tip, the cost preview and the debt hatches.
func _warning_points(r: Rect2, key: String) -> PackedVector2Array:
	var low := Tuning.f("focus.low_tremor_below" if key == "focus" else "hud.low_mana")
	if not reduce_motion or float(shown[key]) >= low:
		return PackedVector2Array()
	var k := _k()
	var tip := Vector2(r.position.x + r.size.x * low / _max(key), r.end.y + 8.0 * k)
	return PackedVector2Array([tip + Vector2(-6, 5) * k, tip, tip + Vector2(6, 5) * k])


func _draw_warning(r: Rect2, key: String, a: float) -> void:
	if not reduce_motion:
		return
	var points := _warning_points(r, key)
	if points.is_empty():
		return
	var k := _k()
	var warn := Vision.tone(_profile, true, _hex("hud.focus_hex", a))
	bars.draw_polyline(points, Color(Vision.RIM, a), maxf(4.0, 6.0 * k), true)
	bars.draw_polyline(points, warn, maxf(1.75, 2.75 * k), true)


func _bar(r: Rect2, key: String, c: Color, k: float) -> void:
	c = Vision.tone(_profile,key=="focus",c)
	var mx := _max(key)
	var u := clampf(float(shown[key]) / mx, 0.0, 1.0)
	var g := clampf(float(ghost[key]) / mx, 0.0, 1.0)
	var pad := maxf(1.0, 2.0 * k)
	var plate := r.grow(pad)
	# a soft dark shadow so it reads on the moonlit stone, then the plate and its brass rim
	bars.draw_rect(plate.grow(2.0 * k), Color(0, 0, 0, 0.25))
	bars.draw_rect(plate, _hex("hud.plate_hex", 0.82) if _profile=="standard" else Vision.RIM)
	bars.draw_rect(plate, _hex("hud.frame_hex", 0.55), false, maxf(1.0, 1.0 * k))
	# what was just taken, pale
	if g > u:
		bars.draw_rect(Rect2(r.position + Vector2(r.size.x * u, 0.0), Vector2(r.size.x * (g - u), r.size.y)), Color(c.lerp(Color.WHITE, 0.6), 0.45))
	if u <= 0.0:
		return
	var fill := Rect2(r.position, Vector2(r.size.x * u, r.size.y))
	# the glow round the fill, the fill, a lighter line along its top
	bars.draw_rect(fill.grow(1.5 * k), Color(c, 0.22))
	bars.draw_rect(fill, c)
	bars.draw_rect(Rect2(fill.position, Vector2(fill.size.x, maxf(1.0, fill.size.y * 0.3))), Color(c.lerp(Color.WHITE, 0.45), 0.8))
	if _profile!="standard":
		if key=="focus":
			# Short diagonal cuts distinguish focus from mana even when grey.
			var x := r.position.x+r.size.y
			while x<fill.end.x:
				bars.draw_line(Vector2(x-r.size.y,fill.end.y),Vector2(x,r.position.y),Vision.RIM,maxf(1.05,k*1.5),true)
				x += maxf(8.0,14.0*k)
		else:
			_quarters(r,u,1.0)
	# mana refilling: its leading edge lit
	if key == "mana" and pool.time >= pool.last_cast_time + Tuning.f("mana.regen_delay_s") and u < 1.0 and not pool.ward_up:
		var ex := r.position.x + r.size.x * u
		bars.draw_rect(Rect2(Vector2(ex - 2.0 * k, r.position.y - 1.0 * k), Vector2(3.0 * k, r.size.y + 2.0 * k)), Color(c.lerp(Color.WHITE, 0.7), 0.9))


func _quarters(q: Rect2, fraction: float, alpha_: float) -> void:
	for i in range(1,4):
		if fraction<=i*0.25:
			break
		var x := roundf(q.position.x+q.size.x*i*0.25)
		bars.draw_line(Vector2(x,q.position.y),Vector2(x,q.end.y),Color(Vision.RIM,alpha_),maxf(1.0,q.size.y*0.25))


func _draw_v2() -> void:
	if duel == null or not is_instance_valid(duel):
		return
	var k := _k()
	var ek := _end_k()
	_draw_quill(k, float(alpha["quill"]) * ek)
	_draw_ward(k, float(alpha["ward"]) * ek)
	_draw_dash(k, float(alpha["dash"]) * ek)
	if not duel.opts.get("coop", false):
		_draw_dial(k)
	var ca := _crescent_a()
	if ca > 0.0:
		var at := _crescent_at()
		var r := Tuning.f("hud.crescent_px") * k * 0.5
		var a0 := crescent_ang - PI * 0.5 - 0.6
		if _profile=="standard":
			bars.draw_arc(at, r, a0, a0 + 1.2, 16, rim(0.55 * ca), 6.0 * k, true)
			bars.draw_arc(at, r, a0, a0 + 1.2, 16, Color(_hex("hud.crescent_rim_hex"), 0.8 * ca), 2.0 * k, true)
		else:
			var direction := Vector2(sin(crescent_ang),-cos(crescent_ang))
			var point := at+direction*r*0.76
			var side := direction.orthogonal()
			var arrow := PackedVector2Array([point-(direction+side)*r*0.29,point,point-(direction-side)*r*0.29])
			var warn := Vision.tone(_profile,true,Color(Color.WHITE,ca))
			for pass_i in 2:
				var width := maxf(5.6,8.0*k) if pass_i==0 else maxf(2.0,3.55*k)
				bars.draw_arc(at,r,a0,a0+1.2,16,Color(Vision.RIM,ca) if pass_i==0 else warn,width,true)
				bars.draw_polyline(arrow,Color(Vision.RIM,ca) if pass_i==0 else Color(Color.WHITE,ca),width,true)


func _quill_tip_alpha(a: float) -> float:
	if reduce_motion or float(shown["mana"]) >= Tuning.f("hud.low_mana"):
		return a
	return a * lerpf(0.45, 1.0, 0.5 + 0.5 * sin(TAU * Tuning.f("hud.low_pulse_hz") * t))


## The charcoal brush masks the precise fill, never the low-reserve cue.
func _draw_soot(rect: Rect2, k: float) -> void:
	var low := pool.mana < Tuning.f("hud.low_mana")
	var mid := rect.get_center()
	var inked := Color("1e152a")
	var edge := Color("f2c7ff") if not low else Color("ffbe62")
	var height := maxf(rect.size.y, 10.0 * k)
	var a := Vector2(rect.position.x, mid.y)
	var b := Vector2(rect.end.x, mid.y)
	bars.draw_line(a, b, Color("856a95"), height + 2.0 * k, true)
	bars.draw_line(a, b, inked, height, true)
	for i in 13:
		var tip := a.lerp(b, (i + 0.5) / 13.0)
		bars.draw_line(tip + Vector2(-3, 4) * k, tip + Vector2(3, -4) * k, Color("735387"), 2.2 * k, true)
	for side: float in [-1.0, 1.0]:
		var head := mid + Vector2(27.0 * side, 0.0) * k
		bars.draw_line(mid, head, edge, 2.4 * k, true)
		for end: float in [-1.0,1.0]:
			bars.draw_line(head, head + Vector2(-side * 6.0, end * 4.5) * k, edge, 2.1 * k, true)
	if low:
		# Constant warning at one end, no flashing and no numerical hint.
		var at := a + Vector2.RIGHT * 9.0 * k
		bars.draw_line(at - Vector2.UP * 0.4 * k, at + Vector2.UP * 5.0 * k, edge, 3.0 * k, true)
		bars.draw_circle(at + Vector2.DOWN * 3.8 * k, 1.65 * k, edge)
		_draw_warning(rect, "mana", 1.0)


func _draw_quill(k: float, a: float) -> void:
	if pool != null and pool.has_meta(&"soot_ink"):
		_draw_soot(_quill_rect(), k)
		return
	if a <= 0.0 or pool == null:
		return
	var q := _quill_rect()
	var mx := _max("mana")
	var u := clampf(float(shown["mana"]) / mx, 0.0, 1.0)
	var g := clampf(float(ghost["mana"]) / mx, 0.0, 1.0)
	var c := Vision.tone(_profile,false,_hex("hud.mana_hex"))
	var assist := _profile!="standard"
	var y := q.get_center().y
	var th := q.size.y
	# the soft dark shadow under the whole quill (no plate, no frame)
	bars.draw_line(Vector2(q.position.x, y), Vector2(q.end.x, y), rim((0.96 if assist else 0.55) * a), th + 4.0 * k, true)
	if g > u:
		bars.draw_line(Vector2(q.position.x + q.size.x * u, y), Vector2(q.position.x + q.size.x * g, y), Color(c.lerp(Color.WHITE, 0.6), 0.45 * a), th, true)
	var pv: Dictionary = caster.preview if caster != null and is_instance_valid(caster) else {}
	var cost := float(pv.get("cost", 0.0)) / mx
	var debt := float(pv.get("debt", 0.0)) / mx
	var end_a := _quill_tip_alpha(a)
	if u > 0.0:
		bars.draw_line(Vector2(q.position.x, y), Vector2(q.position.x + q.size.x * u, y), Color(c, a), th, true)
		bars.draw_circle(Vector2(q.position.x + q.size.x * u, y), th * 0.5, Color(c.lerp(Color.WHITE, 0.3), end_a))
	if cost > 0.0:
		# the cost preview: a pale segment at the end of the fill; a perfect cast glints white
		var from := maxf(0.0, u - cost)
		bars.draw_line(Vector2(q.position.x + q.size.x * from, y), Vector2(q.position.x + q.size.x * u, y), Color(ink(), 0.75 * a), th, true)
		if bool(pv.get("perfect", false)):
			bars.draw_circle(Vector2(q.position.x + q.size.x * from, y), th, Color(1, 1, 1, 0.9 * a))
	if assist:
		_quarters(q,maxf(0.0,u-cost),a)
		if cost>0.0:
			var start := Vector2(q.position.x+q.size.x*maxf(0.0,u-cost),y)
			bars.draw_line(start-Vector2.UP*th,start+Vector2.UP*th,Color(Vision.RIM,a),maxf(2.9,4.3*k))
			bars.draw_line(start-Vector2.UP*th,start+Vector2.UP*th,Color(Color.WHITE,a),maxf(1.3,1.95*k))
		if float(shown["mana"])<Tuning.f("hud.low_mana"):
			# The last drop remains visible even at the dimmest pulse.
			var tip := Vector2(q.position.x+q.size.x*u,y)
			bars.draw_circle(tip,th*1.25,Color(Vision.RIM,a))
			bars.draw_circle(tip,th*0.85,Vision.tone(_profile,true,Color(Color.WHITE,a)))
	if debt > 0.0:
		# the debt: hatched, left of zero, past the quill's start ("this will cut your arm")
		var x0 := q.position.x - q.size.x * debt
		var step := 4.0 * k
		var x := maxf(0.0,x0) if assist else x0
		if assist:
			bars.draw_line(Vector2(x,y),Vector2(q.position.x,y),Color(Vision.RIM,a),th*2.3)
		while x < q.position.x:
			var stroke := Vision.tone(_profile,true,Color(_hex("hud.debt_hex"),a))
			bars.draw_line(Vector2(x,y+th),Vector2(minf(x+th*2.0,q.position.x),y-th),stroke,maxf(1.0,k*(1.65 if assist else 1.0)),true)
			x += step
	_draw_warning(q, "mana", a)


func _draw_ward(k: float, a: float) -> void:
	var wd := _ward()
	if a <= 0.0 or wd == null:
		return
	var st := wd.state()
	var rr := rects()
	var box: Rect2 = rr["ward"]
	var c := box.position + Vector2(box.size.x, box.size.y)   # the arc's centre: its quarter opens up and to the right of it
	var r := box.size.x * 0.5
	c = Vector2(box.position.x + r, box.end.y)
	var n := Tuning.i("hud.ward_segments")
	var lit := int(ceil(clampf(float(st.hp) / maxf(1.0, float(st["max"])), 0.0, 1.0) * n - 1e-4))
	var broken := float(st.broken_left_s) > 0.0
	for i in n:
		var a0 := PI + (PI * 0.5) * float(i) / n + 0.06
		var a1 := PI + (PI * 0.5) * float(i + 1) / n - 0.06
		var off := Vector2.ZERO
		var col := ink(a)
		if broken:
			off = Vector2(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5)) * 2.5 * k
			col = rim(0.8 * a)
		elif i >= lit:
			col = ink(0.2 * a)
		if _profile=="standard":
			bars.draw_arc(c + off, r, a0, a1, 6, rim(0.55 * a), 4.0 * k, true)
			bars.draw_arc(c + off, r, a0, a1, 6, col, 2.0 * k, true)
		else:
			bars.draw_arc(c+off,r,a0,a1,6,Color(Vision.RIM,a),maxf(4.1,6.4*k),true)
			var lit_up := not broken and i<lit
			bars.draw_arc(c+off,r,a0,a1,6,Color(Color.WHITE,a if lit_up else a*0.44),maxf(1.0,3.0*k) if lit_up else 1.0,true)
	if _profile!="standard" and broken and not bool(st.sealed):
		# Shattered Ward. A cross is distinct from the single seal slash.
		var p := c+Vector2(-0.25,-0.35)*r
		for sign_x: float in [-1.0,1.0]:
			var d := Vector2(sign_x,1.0)*r*0.31
			bars.draw_line(p-d,p+d,Color(Vision.RIM,a),maxf(4.1,6.0*k),true)
			bars.draw_line(p-d,p+d,Vision.tone(_profile,true,Color(Color.WHITE,a)),maxf(1.65,2.3*k),true)
	if bool(st.sealed):
		# the sealed mark: a bar through the arc
		bars.draw_line(c + Vector2(-r * 1.1, -r * 0.2), c + Vector2(r * 0.2, -r * 1.1), rim((0.6 if _profile=="standard" else 1.0)*a), (4.0 if _profile=="standard" else 6.0)*k, true)
		bars.draw_line(c+Vector2(-r*1.1,-r*0.2),c+Vector2(r*0.2,-r*1.1),Vision.tone(_profile,true,Color(_hex("hud.seal_hex"),a)),(2.0 if _profile=="standard" else 2.8)*k,true)


func _draw_dash(k: float, a: float) -> void:
	var dd := _dodge()
	if a <= 0.0 or dd == null:
		return
	var st := dd.state()
	var box: Rect2 = rects()["dash"]
	var s := box.size.y
	var refill: Array = st.refill
	for i in int(st["max"]):
		var cx := box.position.x + s * 0.5 + float(i) * s * 1.5
		var cy := box.get_center().y
		var pts := PackedVector2Array([Vector2(cx, cy - s * 0.5), Vector2(cx + s * 0.5, cy), Vector2(cx, cy + s * 0.5), Vector2(cx - s * 0.5, cy), Vector2(cx, cy - s * 0.5)])
		if _profile!="standard":
			bars.draw_colored_polygon(pts.slice(0,4),Color(Vision.RIM,a))
			bars.draw_polyline(pts,Color(Vision.RIM,a),maxf(3.6,5.2*k),true)
			bars.draw_polyline(pts,Color(Color.WHITE,a),maxf(1.1,1.55*k),true)
		else:
			bars.draw_polyline(pts, rim(0.55 * a), 3.0 * k, true)
			bars.draw_polyline(pts, ink(a), 1.4 * k, true)
		var spent := int(st["max"]) - int(st.charges)
		var full := 1.0
		if i >= int(st.charges):
			var ri := i - int(st.charges)
			full = float(refill[ri]) if ri < refill.size() and spent > 0 else 0.0
		if full > 0.0:
			var h := s * full
			var y0 := cy + s * 0.5 - h
			# filled from the bottom: the diamond clipped at the fill line
			var poly := PackedVector2Array()
			for p: Vector2 in [Vector2(cx, cy - s * 0.5), Vector2(cx + s * 0.5, cy), Vector2(cx, cy + s * 0.5), Vector2(cx - s * 0.5, cy)]:
				poly.append(Vector2(p.x, maxf(p.y, y0)))
			bars.draw_colored_polygon(poly, ink(0.85 * a))


func _draw_dial(k: float) -> void:
	var c := _dial_centre()
	if duel.opts.get("open_arena", false):
		# One continuous clock. There is no final-test notch or round pip.
		var font := OrdanFonts.name_font("en")
		var seconds := duel.time_left()
		var line := Teams.time_text(seconds)
		var px := maxi(12, roundi(k * 26))
		var at := (c + Vector2(-54, 9) * k).round()
		var color := Teams.tint(false) if seconds <= Tuning.f("hud.dial_bright_s") else ink()
		bars.draw_rect(Rect2(c - Vector2(51, 19) * k, Vector2(102, 38) * k), Teams.BASE)
		bars.draw_string(font, at, line, HORIZONTAL_ALIGNMENT_CENTER, 108 * k, px, color)
		return
	var sc := _dial_scale()
	var r := Tuning.f("hud.dial_r_px") * k * sc
	var a := dial_alpha()
	if _profile!="standard":
		a = maxf(0.86,a)
	var left := clampf(duel.time_left() / maxf(1e-3, duel.round_s()), 0.0, 1.0) if duel.phase != "bow" else 1.0
	var top := -PI * 0.5
	bars.draw_arc(c, r, 0.0, TAU, 32, rim((0.55 if _profile=="standard" else 1.0) * a), (4.0 if _profile=="standard" else 6.0) * k, true)
	if left > 0.0:
		# empties clockwise: what is left runs from the hand's place on to the top
		bars.draw_arc(c, r, top + TAU * (1.0 - left), top + TAU, 32, ink(a), 2.0 * k, true)
	var nf := duel.final_test_at_s() / maxf(1e-3, duel.round_s())
	var na := top + TAU * nf
	var nd := Vector2(cos(na), sin(na))
	var notch_c := ink(a) if duel.phase != "fight" or duel.final_test_at_s() - duel.clock > Tuning.f("hud.dial_bright_s") else Color(_hex("hud.seal_hex"), a)
	bars.draw_line(c + nd * (r - 4.0 * k), c + nd * (r + 4.0 * k), notch_c, 2.0 * k, true)
	if duel.phase == "final_test":
		# hatched ring: the final test is on
		for i in 12:
			var ha := top + TAU * float(i) / 12.0
			var hd := Vector2(cos(ha), sin(ha))
			bars.draw_line(c + hd * (r - 2.0 * k), c + hd * (r + 2.0 * k), ink(0.6 * a), 1.0 * k, true)
	if duel.score.size() == 2:
		_draw_pips(c, r, k, sc, a)
	var num := dial_numeral()
	if num >= 0:
		var f := OrdanFonts.name_font("en")
		var fs := int(round(Tuning.f("hud.numeral_px") * k))
		var s := str(num)
		var sz := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var at := c + Vector2(-sz.x * 0.5, sz.y * 0.32)
		bars.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, rim(0.7))
		bars.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink())


func _draw_pips(c: Vector2, r: float, k: float, sc: float, a: float) -> void:
	var n := duel.rounds_to_win()
	var pr := Tuning.f("hud.pip_px") * k * sc
	for side in 2:
		var who := slot if side == 0 else 1 - slot
		var sgn := -1.0 if side == 0 else 1.0
		for i in n:
			var p := c + Vector2(sgn * (r + pr * 3.0 + float(i) * pr * 3.0), 0.0)
			if _profile!="standard":
				var radius := maxf(2.0,pr)
				Teams.mark(bars,p,radius,side==0)
				if i<int(duel.score[who]):
					if side==0:
						bars.draw_circle(p,radius,Teams.tint(true))
					else:
						var d := radius*1.2
						bars.draw_colored_polygon(PackedVector2Array([p+Vector2.UP*d,p+Vector2.RIGHT*d,p+Vector2.DOWN*d,p+Vector2.LEFT*d]),Teams.tint(false))
				continue
			bars.draw_circle(p, pr + 1.5 * k, rim(0.55 * a))
			if i < int(duel.score[who]):
				bars.draw_circle(p, pr, ink(a))
			else:
				bars.draw_arc(p, pr, 0.0, TAU, 12, ink(a), 1.2 * k, true)

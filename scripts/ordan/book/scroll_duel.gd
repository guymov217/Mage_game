extends CanvasLayer
## An optional one-round school exhibition in the Academy. The stamp is
## separate from deciphering, discoveries, graduation and competitive wins.
const Scrolls := preload("res://scripts/ordan/book/ink_scrolls.gd")
const SAVE := "academy_scroll_duels_v1"
const VENUES := ["courtyard", "greenhouse", "lake", "library", "graveyard",
		"bell_market", "library", "alchemy_lab"]
var school := ""
var cast := false
var _duel: DuelMatch
var _banner: Label
var _serial := 0


static func options(id: String) -> Dictionary:
	if not Scrolls.record().has(id):
		return {}
	for chapter in Scrolls.PAGES.size():
		if id in Scrolls.PAGES[chapter]:
			return {"mode":"bot", "party":true, "foe":"bot", "bot_tier":2 if chapter < 4 else 3,
				"school_lab":true, "school_symbols":[Grammar.school(id).symbol], "scroll_trial":id,
				"rounds_to_win":1, "max_rounds":1, "full_replay":false, "arena":VENUES[chapter]}
	return {}


static func won(id: String) -> bool:
	var wins: Variant = Save.get_value(SAVE, {})
	return wins is Dictionary and is_same(wins.get(id), true) and Scrolls.record().has(id)


## A standalone F2 lab can still experiment with every school. Only a
## deciphered scroll issued by the player's Academy opens a stamp attempt.
static func start(m: DuelMatch) -> Node:
	if not m.opts.has("scroll_trial") or not m.opts.scroll_trial is String:
		return null
	var session := m.get_parent() as AcademySession
	if session == null or session.boot == "demo" or m.networked or m.rector or m.opts.players != 2 \
			or m.opts.get("mode") != "bot" or not m.opts.school_lab or not m.opts.party \
			or m.opts.get("foe") != "bot" or m.max_rounds() != 1 or m.rounds_to_win() != 1:
		return null
	for flag in ["cup","ranked","coop","replica","dedicated","probe"]:
		if m.opts.get(flag, false):
			return null
	var plan := options(m.opts.scroll_trial)
	if plan.is_empty() or plan.arena != m.opts.arena or plan.bot_tier != m.opts.get("bot_tier"):
		return null
	var trial := new()
	trial.name = "ScrollDuel"
	trial.school = m.opts.scroll_trial
	trial._duel = m
	trial._serial = m.court.get_node("PartyMagic").lab.serial
	m.add_child(trial)
	m.court.get_node("DuelSpells").released.connect(trial._released)
	m.match_ended.connect(trial._ended, CONNECT_ONE_SHOT)
	return trial


func _released(ev: CastEvent, effects: Array) -> void:
	if cast or ev.slot != 0 or _duel.decided or _duel.phase not in ["fight", "final_test"]:
		return
	var lab: Node = _duel.court.get_node("PartyMagic").lab
	var advanced: bool = lab.serial > _serial
	_serial = lab.serial
	var s := ev.spec
	if s == null or s.quality != RecognitionResult.Quality.CLEAN or s.backfire \
			or ev.result == null or ev.result.echo or school not in [s.subject, s.payload]:
		return
	# School Bolts use a swept body in place of the ordinary spell effect.
	# A paid charge, a fizzle or a cancelled placement is not a release.
	if s.form == "bolt":
		if not advanced or not is_instance_valid(lab.last_body) or lab.last_body.cast != _serial:
			return
	elif s.form not in ["raise","rune"] or effects.is_empty():
		return
	cast = true
	_caption(Loc.t("Win the duel"))


func _ended(winner: int, _score: Array) -> void:
	if winner != 0 or _duel.last.get("cause") == "forfeit":
		_caption(Loc.t("Try again"))
		return
	if not cast or not Scrolls.record().has(school):
		_caption(Loc.t("Cast %s and win") % Loc.t(school.capitalize()))
		return
	if not won(school):
		var previous: Variant = Save.get_value(SAVE, {})
		var wins: Dictionary = previous.duplicate() if previous is Dictionary else {}
		wins[school] = true
		Save.set_value(SAVE, wins)
	_caption(Loc.t("Scroll sealed"))


func _ready() -> void:
	if _duel.headless():
		return
	layer = 17
	_banner = Label.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)
	_banner.add_theme_font_override("font", HubFonts.face(true))
	_banner.add_theme_color_override("font_outline_color", Color("0b1322"))
	_banner.add_theme_constant_override("outline_size", 6)
	_caption(Loc.t("Cast %s and win") % Loc.t(school.capitalize()))


func _caption(line: String) -> void:
	if _banner == null:
		return
	var size_px := get_viewport().get_visible_rect().size
	var k := minf(size_px.x / 1600.0, size_px.y / 900.0)
	_banner.position = Vector2(36, 38) * k
	_banner.add_theme_color_override("font_color", Color("93e5d5") if cast else Color("e1b875"))
	_banner.add_theme_font_size_override("font_size", maxi(13, int(23*k)))
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.size = Vector2(422, 112) * k
	_banner.text = "F2    ·    " + line

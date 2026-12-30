class_name Recognizer
extends RefCounted
## Reads one wand stroke: Recognizer.recognize(stroke, opts) -> RecognitionResult (docs/DESIGN.md "מערכת ההטלה: ההנפה
## היא הקלט", "פרמטרי התנועה ומה כל אחד קובע", "הסיומים", "כשל הטלה", "איך מזהים סמל: החלטה טכנית").
##
## STROKE ANATOMY (canonical order):
##   glyph1 [dots inside it] [comma glyph2 [comma glyph3]] [loops] [charge hold] [ending tail] [beam hold] release
## 1. StrokeFeatures: uniform-time samples, pen speed, stops, the final hold, echo (pen never left the press point).
## 2. Stops >= casting.comma_pause_s split the stroke. The last one is a CHARGE (not a comma) when all that follows it
##    is an ending tail (a straight flick, a hook, a loop around the glyph); every other one is a COMMA: the next part
##    is the next glyph (subject, payload, third). Parts beyond casting.max_glyphs stay in the last glyph.
## 3. The final part: where does the glyph end? Candidate cuts: every stop in its second half, the corners, a hook (the
##    corner before a sharp last corner), the start of the fast final run (a flick: back to where the pen sped up), the
##    start of the straight run that ends the stroke (loose and tight) and two cuts along it when it is long (the glyph's
##    last line carried on by the flick), the doc's fixed cut at casting.ending_tail_fraction from the end, the start of a
##    closing loop (nova). Each tail is classified by its geometry (endings.json rules). "No ending" (burst) wins unless
##    some cut's glyph matches better: conf(glyph) + ending.bias x cue >= conf(whole part) + ending.min_gain
##    + (1 - cue) x ending.nocue_gain, where the cue that a flick starts there is a stop, a closing loop, or a speed-up
##    and a corner (ending.speed_cue_weight). So the flick never spoils the shape, and a glyph's own last stroke (M's last
##    leg, the square's last side) is not mistaken for a flick: cutting it off does not make the match clearly better.
## 4. Per glyph: $Q symbol + confidence + runner-up, mirror image (MIRRORED), drawing order vs the player's habit
##    (REVERSED), dots (stops casting.dot_pause_min_s .. comma inside it), modifier loops (small closed loops at the
##    glyph's end before the ending; counted only when taking them off matches clearly better: "לולאות של הסמל עצמו לא
##    נספרות").
## 5. Adverbs: size (glyph bbox diagonal / screen height, largest glyph; a flick does not make a glyph bigger, a nova's
##    loop does: "עיגול ענק = נובה רחבה"), speed (mean moving speed), charge (the stop before the ending; for a burst, or
##    any ending but bolt/beam, also the final hold), beam hold, arc (released above the crosshair), tremor, quality
##    (from the subject's confidence), perfect / accuracy (after hand and injury).
## Never empty for a real drawing: a crooked drawing still names its best symbol, with a low confidence.
## Confidence: the $Q score (QPointRecognizer: with the corner check), less what the reading lacks in margin over its
## runner-up (casting.ambiguity_gap): a drawing halfway between two symbols is a mixture or a crumble, not a clean cast.
## Holds: StrokeFeatures absorbs twitches (casting.twitch_max_frac) into the stop around them, so a still hand that moves
## one pixel keeps its beam or charge; what follows a long stop and is no flick at all leaves a Burst with that charge.
## Screens: the stroke is read in its network form rebuilt at READ_H, so client and server read the same numbers.
## Calibration: add_player_template() forks the shared bank for this recognizer only (see GlyphBank).
##
## opts: symbols (Array: the symbols this caster may draw; default the 17 launch symbols), habit_winding ({symbol: +-1}
## from calibration; default the canonical winding of data/glyphs.json), off_hand (bool; default stroke.hand !=
## stroke.dominant_hand), head_hit (bool), accessibility (bool), gamepad (bool), ranked (bool), full_resolution (bool:
## read every raw sample instead of the network form, Stroke.to_net's 64 points).

const ENDING_IDS := ["burst", "bolt", "beam", "wall", "nova", "rune", "raise", "imbue", "mark", "tether", "orbit"]
## The three designed endings (docs/DESIGN.md "שלוש צורות חדשות: סימן, קשירה, מסלול", "סמלי הסיום"):
##   mark    a tick: a short straight dip, its corner the tail's lowest point, then a diagonal rise (_mark_of). The dip
##           needs its own cue where it starts (a stop, a closing modifier loop, a speed-up, or a kink against the
##           glyph's last direction); after a glyph that ends going down (ends_going_down) only the stop or the loop.
##   tether  a lasso: a straight lead with a cue at its start, one small loop at its tip (_tether_of); a second loop at
##           the tip is one duration loop more.
##   orbit   a flat wide ring just under the glyph, holding almost none of it (_orbit_of).
## They have cuts of their own: the tick's dip start (the straight run before the straight rise), the lasso's lead
## start (back from the end to where the final loop starts, then to the start of the straight run before it), the
## ring's start (the final loop). A long stop at a tick's corner is neither a comma nor a charge (_tick_corner_stop).
## Loops at the end of a glyph are modifier loops only if taking them off improves the match by more than this
## (score): otherwise they are the glyph's own (the eye's pupil, a spiral's turn). Matcher tolerance, not gameplay.
const LOOP_KEEP_MARGIN := 0.02
## Geometry tolerances of the ending search (shape-reading constants, not gameplay numbers):
const CLOSED_END_FRAC := 0.12    ## a part whose end is this close to its start (x its bbox diagonal) is closed
const NOVA_CLEARANCE := 0.85     ## a nova loop keeps this x the glyph's half-diagonal from the glyph's centre
const NOVA_MAX_SWEEP := 420.0    ## how far back (degrees) a nova loop may overlap itself
const SETTLE_FRAC := 0.03        ## a tiny movement after a hold cannot make a new glyph
const TAIL_BEND_SPAN := 0.15     ## a tail's inner corner is measured over chords of this share of its length
const CLOSING_STRAIGHT := 0.9     ## a tail that runs this straight (chord / length) back to the glyph's start closes it
const OUTSIDE_FRAC := 0.7        ## a point this far out (x the farthest point's distance from the centre) is outside
## Strokes are read at this screen height (px): the network form is rebuilt at it, so a reading does not depend on the
## screen it was drawn on (client and server agree bit for bit). Pixel outputs (Glyph.bbox, last_parts) are scaled back.
const READ_H := 900.0
const FLICKS := ["bolt", "wall", "rune", "raise"]   ## the endings that are one straight line
## live() reads only this many symbols (by the cheap chamfer pre-ranking), one template each: it runs while drawing.
const LIVE_SHORTLIST := 3

var symbols: Array = []
var q: QPointRecognizer
var last_debug: Dictionary = {}
## Loop-walk geometry (shape-reading constants): a final loop's start is where the smoothed tangent stops turning more
## than LOOP_CURVE_DEG over LOOP_CURVE_STEPS samples; a closing loop must turn NOVA_FINAL_LOOP_DEG to be measured alone.
const LOOP_CURVE_DEG := 12.0
const LOOP_CURVE_STEPS := 4
const NOVA_FINAL_LOOP_DEG := 340.0
const TICK_SEARCH_FRAC := 0.4  ## a tick's corner is looked for in the stroke's last this share of length
const RUN_TURN_DEG := 22.0  ## a straight run (a lead, a dip, a rise) turns less than this per chord
const TICK_STOP_NEAR_FRAC := 0.05  ## a stop this near (x the glyph's diagonal) a tick's dip start is its cue
const RUN_CHORD_FRAC := 0.03  ## a run's direction chords span at least this x the part's size
## Fill last_debug with readable strings (cut hypotheses, structure features): tools set it; off in play (the strings
## cost ~0.1 ms a stroke).
var debug := false
## The geometry of the last recognize(): {glyphs: [PackedVector2Array per glyph], tail: PackedVector2Array (the ending
## tail, empty for a burst)} in screen px, for tools (the glyph lab draws the cut).
var last_parts: Dictionary = {}
var last_us: int = 0
var stats_pruned: int = 0        ## searches skipped by the lower bounds (profiling)
var stats_searches: int = 0      ## _search calls since the last reset (profiling)
var stats_search_us: int = 0     ## time spent in them (profiling)
var _own_bank := false   ## q is a fork of the shared bank holding this player's calibration templates

# tuning (read once)
var _comma: float
var _dot_min: float
var _full_charge: float
var _beam_hold: float
var _echo_frac: float
var _tail_frac: float
var _size_small: float
var _size_medium: float
var _max_dots: int
var _max_glyphs: int
var _straight: float
var _bow: float
var _strong := {}   ## the strong flick's weights (ending.strong_*: _flick_need)
var _unclear_margin: float
var _forms: Array = []        ## opts.forms: the forms that have power here ([]: every form); another is read only from its core
var _core: float
var _core_hook: float
var _core_tick: float
var _tick_clear_turn: float
var _tick_clear_ratio: float
var _imbue_out: float
var _hook_clear: float
var _hook_outs: Array
var _hook_deep: Array          ## ending.hook_deep_fracs
var _hook_deep_gain: float
var _mark_deep: Array          ## ending.mark_deep_fracs
var _mark_deep_gain: float
var _mark_deep_rise: float
var _nova_deep: Array          ## ending.nova_deep_cuts: from, to, step
var _nova_deep_gain: float
var _nova_deep_floor: float
var _teth_deep_gain: float
var _nova_deep_near: float
var _nova_deep_far: float
var _nova_deep_size: float
var _recoil_max: float
var _recoil_max_h: float
var _recoil_turn: float
var _tail_min: float
var _wall_angle: float
var _wall_frac: float
var _cone: float
var _imbue_turn: float
var _imbue_aim: float
var _imbue_size: float
var _nova_sweep: float
var _nova_enclose: float
var _nova_round: float
var _corner: float
var _jump: float
var _bias: float
var _min_gain: float
var _nocue_gain: float
var _speed_w: float
var _mirror_margin: float
var _loop_turn: float
var _loop_max: float
var _ambiguity: float
var _ambiguity_slope: float
var _mixture_floor: float
var _structure_w: float
var _tail_bend: float
var _tail_curve: float
var _closing_pen: float
var _closing_cue: float
var _skip_margin: float
var _lead_cue: float
var _mark_turn_min: float
var _mark_turn_max: float
var _mark_turn_max_steep: float
var _mark_steep_rise: float
var _mark_cap_rise: float
var _mark_pre_dir: float
var _mark_dip_cone: float
var _mark_rise_min: float
var _mark_rise_max: float
var _mark_dip_ratio: float
var _mark_dip_max_ratio: float
var _mark_dip_min: float
var _mark_dip_max: float
var _mark_kink: float
var _mark_size: float
var _mark_own_leg: float
var _teth_sweep: float
var _teth_loop_min: float
var _teth_loop_max: float
var _teth_loop_abs: float
var _teth_aspect: float
var _teth_tip: float
var _teth_core: float
var _orb_sweep: float
var _orb_aspect: float
var _orb_width: float
var _orb_width_gp: float
var _orb_below: float
var _orb_lead: float
var _orb_enclose: float
var _nova_loop_round: float
var _nova_stretch: float
var _nova_margin: float
var _why_tag := ""        ## debug: the cut kind being classified
var _gamepad := false     ## the stroke being read was drawn with a stick (opts.gamepad): the lasso's and ring's sizes


## A player's calibration drawing of `symbol` (doc "כיול"), as an extra template of THIS recognizer only: the shared
## bank is forked on the first one (the shared templates are not copied), so other players' recognizers never see it.
## points: the glyph part of a stroke, any scale.
func add_player_template(symbol: String, points: PackedVector2Array) -> void:
	if not _own_bank:
		q = q.fork()
		_own_bank = true
	var c := QPointRecognizer.Cloud.new()
	c.pts = QPointRecognizer.normalize(points)
	c.cells = QPointRecognizer._cells(c.pts)
	QPointRecognizer._build_lut(c)
	c.label = symbol
	c.closed = GlyphBank.is_closed(symbol)
	c.own = true
	q._add_cloud(c)


func player_template_count() -> int:
	return q.templates.size() - q._base_count if _own_bank else 0


static func _scaled(s: Stroke, k: float) -> Stroke:
	var o := Stroke.new()
	o.screen_size = s.screen_size * k
	o.crosshair = s.crosshair * k
	o.caster_screen = s.caster_screen * k
	o.hand = s.hand
	o.dominant_hand = s.dominant_hand
	o.released_at = s.released_at
	o.points = _scale_pts(s.points, k)
	o.times = s.times.duplicate()
	return o


static func _scale_pts(pts: PackedVector2Array, k: float) -> PackedVector2Array:
	var out := pts.duplicate()
	for i in out.size():
		out[i] *= k
	return out


func _init(symbol_set: Array = []) -> void:
	symbols = symbol_set.duplicate() if not symbol_set.is_empty() else GlyphBank.launch_symbols()
	q = GlyphBank.recognizer(symbols)
	_comma = Tuning.f("casting.comma_pause_s")
	_dot_min = Tuning.f("casting.dot_pause_min_s")
	_full_charge = Tuning.f("casting.full_charge_s")
	_beam_hold = Tuning.f("casting.beam_hold_s")
	_echo_frac = Tuning.f("casting.echo_move_max_frac")
	_tail_frac = Tuning.f("casting.ending_tail_fraction")
	_size_small = Tuning.f("casting.size_small_max")
	_size_medium = Tuning.f("casting.size_medium_max")
	_max_dots = Tuning.i("casting.max_copies")
	_max_glyphs = Tuning.i("casting.max_glyphs")
	_straight = Tuning.f("ending.tail_straightness")
	_bow = Tuning.f("ending.tail_max_bow")
	for k: String in ["base", "whole", "exit", "speed", "len", "closes", "home", "slack"]:
		_strong[k] = Tuning.f("ending.strong_" + k)
	_unclear_margin = Tuning.f("ending.unclear_margin")
	_core = Tuning.f("ending.prior_core_deg")
	_core_hook = Tuning.f("ending.prior_hook_min")
	_core_tick = Tuning.f("ending.prior_tick_ratio")
	_tick_clear_turn = Tuning.f("ending.mark_clear_turn_deg")
	_tick_clear_ratio = Tuning.f("ending.mark_clear_ratio")
	_imbue_out = Tuning.f("ending.imbue_min_out_frac")
	_hook_clear = Tuning.f("ending.hook_clear_margin")
	_hook_outs = Tuning.arr("ending.hook_out_fracs")
	_hook_deep = Tuning.arr("ending.hook_deep_fracs")
	_hook_deep_gain = Tuning.f("ending.hook_deep_gain")
	_mark_deep = Tuning.arr("ending.mark_deep_fracs")
	_mark_deep_gain = Tuning.f("ending.mark_deep_gain")
	_mark_deep_rise = Tuning.f("ending.mark_deep_max_rise")
	_nova_deep = Tuning.arr("ending.nova_deep_cuts")
	_nova_deep_gain = Tuning.f("ending.nova_deep_gain")
	_nova_deep_floor = Tuning.f("ending.nova_deep_floor")
	_teth_deep_gain = Tuning.f("ending.tether_deep_gain")
	_nova_deep_near = Tuning.f("ending.nova_deep_near")
	_nova_deep_far = Tuning.f("ending.nova_deep_far")
	_nova_deep_size = Tuning.f("ending.nova_deep_size")
	_recoil_max = Tuning.f("ending.recoil_max_frac")
	_recoil_max_h = Tuning.f("ending.recoil_max_h")
	_recoil_turn = Tuning.f("ending.recoil_min_turn_deg")
	_tail_min = Tuning.f("ending.tail_min_frac")
	_wall_angle = Tuning.f("ending.wall_max_angle_deg")
	_wall_frac = Tuning.f("ending.wall_min_width_frac")
	_cone = Tuning.f("ending.vertical_cone_deg")
	_imbue_turn = Tuning.f("ending.imbue_turn_deg")
	_imbue_aim = Tuning.f("ending.imbue_aim_deg")
	_imbue_size = Tuning.f("ending.imbue_max_size_frac")
	_nova_sweep = Tuning.f("ending.nova_sweep_deg")
	_nova_enclose = Tuning.f("ending.nova_enclose_frac")
	_nova_round = Tuning.f("ending.nova_roundness")
	_corner = Tuning.f("ending.corner_deg")
	_jump = Tuning.f("ending.speed_jump")
	_bias = Tuning.f("ending.bias")
	_min_gain = Tuning.f("ending.min_gain")
	_nocue_gain = Tuning.f("ending.nocue_gain")
	_speed_w = Tuning.f("ending.speed_cue_weight")
	_mirror_margin = Tuning.f("casting.mirror_margin")
	_loop_turn = Tuning.f("casting.loop_turn_deg")
	_loop_max = Tuning.f("casting.loop_max_frac")
	_ambiguity = Tuning.f("casting.ambiguity_gap")
	_ambiguity_slope = Tuning.f("casting.ambiguity_slope")
	_mixture_floor = Tuning.f("quality.mixture_min")
	_structure_w = Tuning.f("casting.structure_weight")
	_tail_bend = Tuning.f("ending.tail_bend_deg")
	_tail_curve = Tuning.f("ending.tail_curve_deg")
	_closing_pen = Tuning.f("ending.closing_tail_penalty")
	_closing_cue = Tuning.f("ending.closing_cue")
	_skip_margin = Tuning.f("casting.search_skip_margin")
	_lead_cue = Tuning.f("ending.lead_cue")
	_mark_turn_min = Tuning.f("ending.mark_turn_min_deg")
	_mark_turn_max = Tuning.f("ending.mark_turn_max_deg")
	_mark_turn_max_steep = Tuning.f("ending.mark_turn_max_steep_deg")
	_mark_steep_rise = Tuning.f("ending.mark_steep_rise_deg")
	_mark_cap_rise = Tuning.f("ending.mark_turn_cap_rise_deg")
	_mark_pre_dir = Tuning.f("ending.mark_pre_dir_frac")
	_mark_dip_cone = Tuning.f("ending.mark_dip_cone_deg")
	_mark_rise_min = Tuning.f("ending.mark_rise_min_deg")
	_mark_rise_max = Tuning.f("ending.mark_rise_max_deg")
	_mark_dip_ratio = Tuning.f("ending.mark_dip_ratio")
	_mark_dip_max_ratio = Tuning.f("ending.mark_dip_max_ratio")
	_mark_dip_min = Tuning.f("ending.mark_dip_min_frac")
	_mark_dip_max = Tuning.f("ending.mark_dip_max_frac")
	_mark_kink = Tuning.f("ending.mark_dip_kink_deg")
	_mark_size = Tuning.f("ending.mark_max_size_frac")
	_mark_own_leg = Tuning.f("ending.mark_own_leg_margin")
	_teth_sweep = Tuning.f("ending.tether_loop_sweep_deg")
	_teth_loop_min = Tuning.f("ending.tether_loop_min_frac")
	_teth_loop_max = Tuning.f("ending.tether_loop_max_frac")
	_teth_loop_abs = Tuning.f("ending.tether_loop_max_abs_frac")
	_teth_aspect = Tuning.f("ending.tether_loop_min_aspect")
	_teth_tip = Tuning.f("ending.tether_tip_frac")
	_teth_core = Tuning.f("ending.tether_lead_core")
	_orb_sweep = Tuning.f("ending.orbit_sweep_deg")
	_orb_aspect = Tuning.f("ending.orbit_max_aspect")
	_orb_width = Tuning.f("ending.orbit_min_width_frac")
	_orb_width_gp = Tuning.f("ending.orbit_min_width_gamepad_frac")
	_orb_below = Tuning.f("ending.orbit_below_frac")
	_orb_lead = Tuning.f("ending.orbit_lead_max_frac")
	_orb_enclose = Tuning.f("ending.orbit_max_enclose_frac")
	_nova_loop_round = Tuning.f("ending.nova_loop_roundness")
	_nova_stretch = Tuning.f("ending.nova_loop_stretch_max")
	_nova_margin = Tuning.f("ending.nova_enclose_margin_frac")


# =====================================================================================================================

## The live brush needs the same bank as release, even on the very
## first academy symbol. A player's private templates stay on its fork.
func prepare_symbols(syms: Array) -> void:
	if syms != symbols and not syms.is_empty():
		GlyphBank.recognizer(syms)
		if _own_bank:
			q.sync()


func recognize(stroke: Stroke, opts: Dictionary = {}) -> RecognitionResult:
	var t_start := Time.get_ticks_usec()
	var res := RecognitionResult.new()
	last_debug = {}
	var syms: Array = opts.get("symbols", symbols)
	prepare_symbols(syms)
	var strict: float = Tuning.f("casting.head_hit_error_scale") if opts.get("head_hit", false) else 1.0
	# a head hit only ever lowers the confidence: its stricter reading can widen the gap to an alternative reading of
	# the ending (e.g. a nova cut read as another symbol scores lower still), so each glyph is capped at its reading
	# without the head hit
	var caps: Array = []
	if opts.get("head_hit", false):
		var plain_opts := opts.duplicate()
		plain_opts.erase("head_hit")
		for g in recognize(stroke, plain_opts).glyphs:
			caps.append(g.confidence)
		last_debug = {}
	# read the stroke as the network carries it (Stroke.to_net), rebuilt at one canonical height (READ_H), so the
	# caster's client and the server that reads it again ("זיהוי חוזר בשרת") work on the very same numbers whatever
	# either screen is; full_resolution reads every raw sample (scaled to READ_H). Pixel outputs are scaled back.
	var px_back := 1.0
	if stroke.size() > 0:
		px_back = stroke.screen_height() / READ_H
		if not opts.get("full_resolution", false):
			stroke = Stroke.from_net(stroke.to_net(), READ_H)
		else:
			stroke = _scaled(stroke, 1.0 / px_back)
	var f := StrokeFeatures.new(stroke)
	_gamepad = bool(opts.get("gamepad", false))
	_forms = opts.get("forms", [])
	res.duration_s = stroke.duration()
	last_parts = {"glyphs": [], "tail": PackedVector2Array()}
	if f.empty or f.max_excursion < _echo_frac or f.last_k < f.first_k:
		res.echo = true
		res.ending = "burst"
		res.ending_confidence = 1.0
		res.charge_s = 0.0
		res.quality = RecognitionResult.Quality.CLEAN
		last_us = Time.get_ticks_usec() - t_start
		return res
	# --- commas vs charge -------------------------------------------------------------------------------------------
	var long_stops: Array = []
	for st: Dictionary in f.stops:
		if float(st["dur"]) >= _comma and int(st["k0"]) > f.first_k and int(st["k1"]) < f.last_k:
			long_stops.append(st)
	# a long stop followed by almost nothing before the next long stop is one hold, not two parts
	var merged: Array = []
	for st: Dictionary in long_stops:
		if not merged.is_empty():
			var prev: Dictionary = merged[merged.size() - 1]
			var between := f.path(int(prev["k1"]) + 1, int(st["k0"]) - 1)
			if float(between["len"]) < 0.02 * f.h:
				prev["k1"] = st["k1"]
				prev["dur"] = float(prev["dur"]) + float(st["dur"])
				continue
		merged.append(st.duplicate())
	long_stops = merged
	# a long stop at a tick's corner (the hand rests at the bottom of the tick) is neither a comma nor a charge: the
	# part goes on through it, and the tick is read from its dip's start ("עצירה בפינה התחתונה של וי")
	if not long_stops.is_empty():
		var ls: Dictionary = long_stops[long_stops.size() - 1]
		var ls_from: int = f.first_k if long_stops.size() == 1 else int((long_stops[long_stops.size() - 2] as Dictionary)["k1"]) + 1
		if _tick_corner_stop(f, ls_from, ls, stroke):
			long_stops.pop_back()
	var charge_stop: Dictionary = {}
	if not long_stops.is_empty():
		var last_stop: Dictionary = long_stops[long_stops.size() - 1]
		var prev_start: int = f.first_k if long_stops.size() == 1 else int((long_stops[long_stops.size() - 2] as Dictionary)["k1"]) + 1
		var before := f.path(prev_start, int(last_stop["k0"]) - 1)
		var after := f.path(int(last_stop["k1"]) + 1, f.last_k)
		if _is_tail_only(after, before, stroke):
			var second_sign := false
			if long_stops.size() == 1 and "eye" in syms and not q._own_labels.has("eye") and _outline_and_pupil(after.pts) \
					and _after_hold(after, before, stroke).get("ending", "") == "orbit":
				var inner := _search(after.pts, syms, opts, strict)
				second_sign = inner.label == "eye" and float(inner.score) >= 0.88
			if not second_sign:
				charge_stop = last_stop
				long_stops.pop_back()
	# parts (uniform-sample ranges)
	var ranges: Array = []
	var a := f.first_k
	for st: Dictionary in long_stops:
		ranges.append([a, int(st["k0"]) - 1, st])
		a = int(st["k1"]) + 1
	var last_end: int = int(charge_stop["k0"]) - 1 if not charge_stop.is_empty() else f.last_k
	ranges.append([a, last_end, null])
	while ranges.size() > _max_glyphs:
		var tail_r: Array = ranges.pop_back()
		(ranges[ranges.size() - 1] as Array)[1] = tail_r[1]
	# --- glyphs before the last ---------------------------------------------------------------------------------------
	var glyph_paths: Array = []
	for gi in ranges.size() - 1:
		var rg: Array = ranges[gi]
		var pth := f.path(int(rg[0]), int(rg[1]))
		# A closed figure before a comma has no flick to cut off. Resampling
		# can put a sharp tip between the shortlist's coarse samples.
		# Compare extra templates on the intact line, keeping every rival.
		var ink: PackedVector2Array = pth["pts"]
		var tight := ink.size() >= 4 and ink[0].distance_to(ink[-1]) < 0.5 * CLOSED_END_FRAC * _bbox(ink).size.length()
		var stops := f.stops_in(int(rg[0]), int(rg[1]))
		var lead := _glyph(ink, _search(ink, syms, opts, strict), syms, opts, strict, stops, 0)
		# Extra templates may confirm a doubtful read. Never replace a
		# clean result or change the symbol to a different interpretation.
		# Give the runner-up a full six-template corner check as well.
		# On crossed loops a coarse X can otherwise force a mixture.
		if tight and q.per_label in [1, 2, 3] and lead.confidence < Tuning.f("quality.clean_min"):
			var checked := _search(ink, syms, opts, strict, [], 6)
			var deeper := _glyph(ink, checked, syms, opts, strict, stops, 0)
			if deeper.symbol == lead.symbol and deeper.confidence > lead.confidence and deeper.polarity == lead.polarity:
				lead = deeper
			# On a tightly closed, crossed outline the first sample can
			# fall on any corner. Recheck at the sharpest one when an
			# open rival alone spoils the reading. Keep every competitor.
			if stops.is_empty() and lead.confidence < Tuning.f("quality.clean_min") and lead.confidence > _mixture_floor \
					and checked.label == lead.symbol and deeper.polarity == lead.polarity and float(checked.score) >= Tuning.f("quality.clean_min") \
					and GlyphBank.is_closed(lead.symbol) and lead.runner_up != "" and not GlyphBank.is_closed(lead.runner_up) \
					and checked.feat[GlyphStructure.F_CROSS] > 0.0 and not q._own_labels.has(lead.symbol):
				var pivot := -1
				var sharp := 90.0
				for corner: Dictionary in _corners(ink, pth.cum, pth.len):
					if absf(float(corner.turn)) > sharp:
						sharp = absf(float(corner.turn))
						pivot = int(corner.i)
				if pivot > 0:
					var rotated := ink.slice(pivot)
					rotated.append_array(ink.slice(0, pivot + 1))
					var same := _glyph(rotated, _search(rotated, syms, opts, strict, [], 6), syms, opts, strict, stops, 0)
					if same.symbol == lead.symbol and same.polarity == lead.polarity and same.confidence >= Tuning.f("quality.clean_min"):
						lead = same
		# A coarse bars or cross match can leave the first Claws template with
		# just one search start. Compare more templates on the same ink.
		if gi == 0 and lead.symbol == "claws" and lead.runner_up in ["two_bars", "X"] \
				and lead.confidence >= _mixture_floor and lead.confidence < Tuning.f("quality.clean_min") \
				and stops.is_empty() and q.per_label in [1, 2, 3] \
				and not q._own_labels.has(lead.symbol) and not q._own_labels.has(lead.runner_up) \
				and _full_lead_teeth(ink, pth.cum, pth.len, lead.bbox):
			var wider := _glyph(ink, _search(ink, syms, opts, strict, [], 6), syms, opts, strict, stops, 0)
			if wider.symbol == lead.symbol and wider.polarity == lead.polarity and wider.confidence >= Tuning.f("quality.clean_min"):
				lead = wider
		res.glyphs.append(lead)
		glyph_paths.append(pth["pts"])
	# --- the last part: glyph [loops] [charge] [tail] [beam hold] ----------------------------------------------------
	var lr: Array = ranges[ranges.size() - 1]
	var fin: Dictionary
	if not charge_stop.is_empty():
		fin = _final_with_charge(f, int(lr[0]), int(lr[1]), charge_stop, stroke, syms, opts, strict)
	else:
		fin = _final_part(f, int(lr[0]), int(lr[1]), stroke, syms, opts, strict)
	res.glyphs.append(fin["glyph"])
	glyph_paths.append(fin["glyph_pts"])
	last_parts = {"glyphs": glyph_paths, "tail": fin.get("tail_pts", PackedVector2Array())}
	res.ending = fin["ending"]
	res.ending_confidence = fin["ending_conf"]
	res.ending_direction = fin["dir"]
	res.ending_runner_up = fin.get("other", "")
	res.ending_margin = clampf(float(fin.get("margin", 1.0)), 0.0, 1.0)
	if res.ending_runner_up != "" and res.ending_margin < _unclear_margin:
		res.unclear |= RecognitionResult.UNCLEAR_ENDING
	var pre_charge: float = fin["charge"]
	# --- holds: charge, beam ----------------------------------------------------------------------------------------
	var end_hold: float = float(fin.get("hold", f.final_hold))
	if res.ending == "bolt" and roundi(end_hold * 1000.0) >= roundi(_beam_hold * 1000.0):
		res.ending = "beam"
	if res.ending == "bolt" or res.ending == "beam":
		res.beam_hold_s = end_hold
		res.charge_s = minf(pre_charge, _full_charge)
	else:
		res.charge_s = minf(pre_charge + end_hold, _full_charge)
	# --- adverbs ----------------------------------------------------------------------------------------------------
	var max_diag := 0.0
	for gp: PackedVector2Array in glyph_paths:
		max_diag = maxf(max_diag, _bbox(gp).size.length())
	var size_diag := max_diag
	if res.ending == "nova":
		# A charge stop ends the glyph, not the enclosing ring.
		size_diag = maxf(size_diag, _bbox(f.path(int(lr[0]), f.last_k)["pts"]).size.length())
	res.size_ratio = size_diag / f.h
	res.size_class = RecognitionResult.Size.SMALL if res.size_ratio < _size_small else (RecognitionResult.Size.MEDIUM if res.size_ratio <= _size_medium else RecognitionResult.Size.LARGE)
	res.speed = f.mean_speed(f.first_k, f.last_k)
	res.speed_class = RecognitionResult.Speed.SLOW if res.speed < Tuning.f("casting.speed_slow_max") else (RecognitionResult.Speed.FAST if res.speed >= Tuning.f("casting.speed_fast_min") else RecognitionResult.Speed.MEDIUM)
	var release := stroke.points[stroke.points.size() - 1]
	res.arc = (stroke.crosshair.y - release.y) > Tuning.f("casting.arc_margin_frac") * f.h
	res.tremor = f.tremor_of(f.first_k, f.last_k, max_diag)
	# --- quality, accuracy, perfect ----------------------------------------------------------------------------------
	for gi in mini(caps.size(), res.glyphs.size()):
		var gl: RecognitionResult.Glyph = res.glyphs[gi]
		gl.confidence = minf(gl.confidence, float(caps[gi]))
	var subj: RecognitionResult.Glyph = res.glyphs[0]
	_quality(res, subj, stroke, opts, glyph_paths[0], syms, strict)
	if px_back != 1.0:
		for g in res.glyphs:
			g.bbox = Rect2(g.bbox.position * px_back, g.bbox.size * px_back)
		var gl: Array = []
		for gp: PackedVector2Array in last_parts["glyphs"]:
			gl.append(_scale_pts(gp, px_back))
		last_parts = {"glyphs": gl, "tail": _scale_pts(last_parts["tail"], px_back)}
	last_us = Time.get_ticks_usec() - t_start
	last_debug["us"] = last_us
	return res


## Live reading while drawing (the trail turns the school colour above casting.color_confidence): $Q on everything drawn
## since the last comma, no ending analysis. {symbol, confidence, school}
func live(stroke: Stroke, opts: Dictionary = {}) -> Dictionary:
	var f := StrokeFeatures.new(stroke)
	if f.empty or f.max_excursion < _echo_frac or f.last_k < f.first_k:
		return {"symbol": "", "confidence": 0.0, "school": ""}
	var a := f.first_k
	for st: Dictionary in f.stops:
		if float(st["dur"]) >= _comma and int(st["k1"]) < f.last_k:
			a = int(st["k1"]) + 1
	var pth := f.path(a, f.last_k)
	if (pth["pts"] as PackedVector2Array).size() < 4:
		return {"symbol": "", "confidence": 0.0, "school": ""}
	# a quick read (the trail colour only): the best template of the best LIVE_SHORTLIST symbols
	var syms: Array = opts.get("symbols", symbols)
	prepare_symbols(syms)
	var sr := _search(pth["pts"], syms, opts, 1.0, [], 1, 0.0, LIVE_SHORTLIST)
	return {"symbol": sr["label"], "confidence": sr["score"], "school": GlyphBank.school_of(sr["label"])}


# =====================================================================================================================
# glyph shape

## A short leg, a shallow notch or a slight tilt can make an M's unordered
## cloud look like Space. Test the *ordered* stroke first. Both feet must
## drop below their own tip, with a substantial notch between the tips.
## Reversing or mirroring two bars still leaves one high endpoint.
static func _fire_variant(p: PackedVector2Array) -> PackedVector2Array:
	var none := PackedVector2Array()
	var n := p.size()
	if n < 12:
		return none
	var box := _bbox(p)
	var h := box.size.y
	var dx := p[-1].x - p[0].x
	if h <= 0.0 or absf(dx) < maxf(0.6 * box.size.x, 0.38 * h) or absf(dx) > 1.8 * h:
		return none
	var a := 0
	var b := n - 1
	for j in range(1, n >> 1):
		if p[j].y < p[a].y:
			a = j
		if p[n - 1 - j].y < p[b].y:
			b = n - 1 - j
	if a < 3 or b > n - 4 or b - a < 6:
		return none
	var v := a
	for j in range(a + 1, b):
		if p[j].y > p[v].y:
			v = j
	var x1 := (p[a].x - p[0].x) / dx
	var x2 := (p[v].x - p[0].x) / dx
	var x3 := (p[b].x - p[0].x) / dx
	if x1 < -0.16 or x3 > 1.16 or x2 < 0.28 or x2 > 0.72 or minf(x2 - x1, x3 - x2) < 0.12:
		return none
	if minf(p[0].y - p[a].y, p[-1].y - p[b].y) < 0.36 * h or p[v].y - maxf(p[a].y, p[b].y) < 0.22 * h:
		return none
	# Level the peaks and allow uneven legs. Keep the actual line's
	# deviations and require the ordinary template matcher to confirm it.
	var angle := (p[b] - p[a]).angle() if dx > 0.0 else (p[a] - p[b]).angle()
	if absf(angle) > deg_to_rad(22.0):
		return none
	var out := PackedVector2Array()
	for pt in p:
		out.append((pt - p[a]).rotated(-angle))
	var height := maxf(out[0].y, out[-1].y)
	if height <= 0.0 or minf(out[0].y, out[-1].y) < 0.33 * height or out[v].y < 0.20 * height:
		return none
	# Very narrow legs otherwise still overlap Space's two uprights.
	var spread := clampf(0.85 * height / maxf(_bbox(out).size.x, 1e-7), 1.0, 1.5)
	var left := height / out[0].y
	var right := height / out[-1].y
	var middle := 0.70 * height / out[v].y
	for j in n:
		out[j].x *= spread
		out[j].y *= left if j < a else (right if j > b else middle)
	return out


func _search(pts: PackedVector2Array, syms: Array, opts: Dictionary, strict: float, restrict: Array = [], per_label: int = -1, min_score: float = 0.0, shortlist: int = -1) -> Dictionary:
	stats_searches += 1
	var t_s := Time.get_ticks_usec()
	if pts.size() < 2:
		return {"label": "", "score": 0.0, "runner_up": "", "runner_up_score": 0.0, "mirrored": false, "template": -1, "cloud": null}
	var o := {"labels": restrict if not restrict.is_empty() else syms, "strictness": strict}
	if per_label > 0:
		o["per_label"] = per_label
	if shortlist > 0:
		o["shortlist"] = shortlist
	if min_score > 0.0:
		o["min_score"] = min_score
	var cloud := QPointRecognizer.make_cloud(pts)
	# every label's union chamfer (the shortlist's ranking): the score it stands for is, in practice, never below the
	# label's match, so when no label's comes within casting.search_skip_margin of min_score nothing would be found (a
	# cut hypothesis that cannot beat the best so far costs ~0.05 ms instead of a search)
	var ch := q.chamfers(cloud, o["labels"], true)
	o["chamfers"] = ch
	if min_score > 0.0:
		var reachable := false
		for key: String in ch.keys():
			if key != "~cloud" and q.score_from_distance(float(ch[key]) * QPointRecognizer.W_SUM, strict) >= min_score - _skip_margin:
				reachable = true
				break
		if not reachable:
			stats_search_us += Time.get_ticks_usec() - t_s
			stats_pruned += 1
			return {"label": "", "score": 0.0, "runner_up": "", "runner_up_score": 0.0, "mirrored": false, "template": -1,
				"cloud": cloud, "base_cloud": cloud, "feat": PackedFloat32Array(), "penalty": {}}
	# the line's structure (GlyphStructure): a symbol it contradicts competes casting.structure_weight x that below
	var feat := GlyphStructure.features(cloud.pts)
	var pen := GlyphStructure.contradictions(feat, o["labels"])
	for lb: String in pen.keys():
		pen[lb] = float(pen[lb]) * _structure_w
	o["penalty"] = pen
	var r := q.recognize_cloud(cloud, o)
	# A second read is limited to an uncertain Fire/Space candidate.
	# Keep the same label pool, strictness, ranking and casting thresholds.
	if r.label in ["M", "two_bars"] and "M" in o.labels and "two_bars" in o.labels and not q._own_labels.has(r.label) \
			and (float(r.score) < 0.90 or float(r.score) - float(r.runner_up_score) < _ambiguity) \
			and feat[GlyphStructure.F_CROSS] == 0.0:
		var variant := _fire_variant(cloud.pts)
		if not variant.is_empty():
			var retry := o.duplicate()
			retry.erase("chamfers")
			var other := q.recognize_cloud(QPointRecognizer.make_cloud(variant), retry)
			if other.label == "M" and float(other.score) > float(r.score):
				r = other
	r["base_cloud"] = cloud
	r["feat"] = feat
	r["penalty"] = pen
	# Only try to rescue a failed cast. Never replace a plausible glyph
	# with Space, and keep all original competitors for the second read.
	if r.label in ["X", "T", "two_bars"] and float(r.score) < _mixture_floor and "two_bars" in o.labels \
			and feat[GlyphStructure.F_CROSS] == 0.0 and not q._own_labels.has(r.label) and not q._own_labels.has("two_bars"):
		var bars := _shallow_bars(cloud.pts)
		if not bars.is_empty():
			var options := o.duplicate()
			options.erase("chamfers")
			var check := q.recognize_cloud(QPointRecognizer.make_cloud(bars), options)
			if check.label == "two_bars" and float(check.score) >= Tuning.f("quality.clean_min") \
					and float(check.score) - float(check.runner_up_score) >= _ambiguity:
				r.merge(check, true)
	stats_search_us += Time.get_ticks_usec() - t_s
	return r


## A short rising join can leave Space's corner signature far from the
## template. Require the two vertical bars and a straight reverse slope.
## Work from start to end so both mirror and reverse traces still work.
static func _shallow_bars(p: PackedVector2Array) -> PackedVector2Array:
	var none := PackedVector2Array()
	var n := p.size()
	var delta := p[-1] - p[0]
	var h := absf(delta.y)
	if h <= 0.0 or absf(delta.x) < 0.30 * h or absf(delta.x) > 0.85 * h:
		return none
	var uv := PackedVector2Array()
	for pt in p:
		uv.append((pt - p[0]) / delta)
	var a := 0
	var b := n - 1
	for j in range(1, n >> 1):
		if uv[j].y > uv[a].y:
			a = j
		if uv[n - 1 - j].y < uv[b].y:
			b = n - 1 - j
	var rise := uv[a].y - uv[b].y
	if a < 5 or b > n - 6 or b - a < 4 or rise < 0.11 or rise > 0.60 \
			or uv[a].y < 0.45 or uv[b].y > 0.55 or uv[a].y > 0.95 or uv[b].y < 0.05 \
			or absf(uv[a].x) > 0.18 or absf(uv[b].x - 1.0) > 0.18:
		return none
	# Restore just the missing height, preserving the original deviations.
	var out := PackedVector2Array()
	for j in n:
		var v := uv[j]
		if j <= a or j >= b:
			if absf(v.x - (0.0 if j <= a else 1.0)) > 0.18 or v.y < -0.05 or v.y > 1.05 \
					or (j > 0 and j != b and v.y + 0.04 < uv[j - 1].y):
				return none
			v.y = v.y / uv[a].y if j <= a else (v.y - uv[b].y) / (1.0 - uv[b].y)
		else:
			var t := inverse_lerp(uv[a].x, uv[b].x, v.x)
			if t < -0.05 or t > 1.05 or v.x + 0.05 < uv[j - 1].x or absf(v.y - (uv[a].y - rise * t)) > 0.10:
				return none
			v.y += lerpf(1.0 - uv[a].y, -uv[b].y, t)
		out.append(v * delta + p[0])
	return out


# A lightning zigzag and a mirrored S cover similar pixels. Only the
# zigzag makes two tight reversals joining three straight strokes.
# Check traversal and corner positions before discounting the S.
static func _angular_z(pts: PackedVector2Array, box: Rect2) -> bool:
	if pts.size() < 7 or minf(box.size.x,box.size.y) < 1.0:
		return false
	var span := pts[-1] - pts[0]
	if absf(span.x) < box.size.x*0.68 or absf(span.y) < box.size.y*0.68:
		return false
	var top := Vector2(pts[-1].x,pts[0].y)
	var bottom := Vector2(pts[0].x,pts[-1].y)
	var a := 0
	var b := 0
	for i in range(1,pts.size()-1):
		if pts[i].distance_squared_to(top) < pts[a].distance_squared_to(top):
			a = i
		if pts[i].distance_squared_to(bottom) < pts[b].distance_squared_to(bottom):
			b = i
	if a < 2 or b < a+2 or b > pts.size()-3:
		return false
	var h := box.size.length()
	if pts[a].distance_to(top) > 0.17*h or pts[b].distance_to(bottom) > 0.17*h:
		return false
	var begin := 0
	for end_at: int in [a,b,pts.size()-1]:
		var dir := pts[begin].direction_to(pts[end_at])
		for i in range(begin+1,end_at):
			if absf(dir.cross(pts[i]-pts[begin])) > h*0.087:
				return false
		begin = end_at
	return true


func _glyph(pts: PackedVector2Array, sr: Dictionary, syms: Array, opts: Dictionary, strict: float, inner_stops: Array, skip_last_stop: int) -> RecognitionResult.Glyph:
	var g := RecognitionResult.Glyph.new()
	g.bbox = _bbox(pts)
	var label: String = sr.get("label", "")
	if label == "":
		# not even a shape (a dot): still a glyph, the closest symbol at zero confidence
		label = String(syms[0]) if not syms.is_empty() else ""
	g.symbol = label
	g.school = GlyphBank.school_of(label)
	g.runner_up = sr.get("runner_up", "")
	g.runner_up_confidence = sr.get("runner_up_score", 0.0)
	var conf: float = sr.get("score", 0.0)
	var cloud: QPointRecognizer.Cloud = sr.get("base_cloud", null)
	var tmpl: int = sr.get("template", -1)
	var mirrored: bool = sr.get("mirrored", false)
	if cloud != null and label != "":
		# MIRRORED only when the mirror image is clearly better than the glyph itself (exact plain score)
		# (the search already ranks a mirror image casting.mirror_margin below its raw match; confirm against the exact
		# plain score, and report the raw mirror match as the confidence)
		if mirrored:
			var plain := q.score_label(cloud, label, false, 0.0, strict, float((sr.get("penalty", {}) as Dictionary).get(label, 0.0)))
			var mir_raw: float = maxf(conf, float(sr.get("mirror_score", conf)) + _mirror_margin)
			if mir_raw - float(plain["score"]) < _mirror_margin:
				mirrored = false
				conf = plain["score"]
				tmpl = plain["template"]
			else:
				conf = mir_raw
		var matched: QPointRecognizer.Cloud = QPointRecognizer.mirror_cloud(cloud) if mirrored else cloud
		if mirrored:
			g.polarity = RecognitionResult.Polarity.MIRRORED
		else:
			var order := q.order_sign(matched, tmpl)
			var canon := GlyphBank.canonical_winding(label)
			var habit: int = int((opts.get("habit_winding", {}) as Dictionary).get(label, canon))
			if order != 0 and order * canon != habit:
				g.polarity = RecognitionResult.Polarity.REVERSED
	if g.runner_up == label:
		g.runner_up = ""
		g.runner_up_confidence = 0.0
	# an ambiguous drawing is not a confident spell ("כשל הטלה": two close symbols make a mixture, not a clean cast of
	# the wrong one): the gap to the closest other symbol - its own runner-up, or another symbol read from another cut
	# of the same stroke (_final_part: cut_gap) - below casting.ambiguity_gap costs casting.ambiguity_slope x the
	# shortfall (the gap is measured without the head-hit strictness, so a head hit only ever lowers the confidence)
	var gap_r := 1.0
	if g.runner_up != "":
		gap_r = q.score_from_distance(float(sr.get("distance", INF))) - q.score_from_distance(float(sr.get("runner_up_distance", INF)))
		if label != String(sr.get("label", "")):
			gap_r = conf - g.runner_up_confidence
	if label == "Z" and g.runner_up == "S" and conf >= 0.75 and _angular_z(pts,g.bbox):
		gap_r = maxf(gap_r, _ambiguity)
	var gap := minf(gap_r, float(sr.get("cut_gap", 1.0)))
	# the penalty takes an ambiguous reading down INTO the mixture band and no further ("0.45 עד 0.65, ושני סמלים קרובים:
	# תערובת"; "מתחת ל-0.45 הקסם מתפורר"): a near tie of two well-drawn symbols is their mixture, never a crumble or a
	# backfire of the one that happened to rank first. The runner-up is judged on the same scale (the same penalty, the
	# same floor) and never above the symbol read, so the reading and its runner-up are never inverted.
	var raw := conf
	var ru_raw := g.runner_up_confidence
	if gap < _ambiguity:
		var pen := _ambiguity_slope * (_ambiguity - maxf(gap, 0.0))
		conf = maxf(raw - pen, minf(raw, _mixture_floor))
		if g.runner_up != "":
			g.runner_up_confidence = maxf(ru_raw - pen, minf(ru_raw, _mixture_floor))
	conf = maxf(conf, 0.0)
	if g.runner_up != "":
		g.runner_up_confidence = clampf(g.runner_up_confidence, 0.0, conf)
	if debug and not last_debug.has("gaps"):
		last_debug["gaps"] = "%.4f;%.4f;%.4f" % [float(sr.get("score", 0.0)), gap_r, float(sr.get("cut_gap", 1.0))]
	g.confidence = conf
	if debug and not last_debug.has("feat") and sr.has("feat"):
		last_debug["feat"] = GlyphStructure.describe(sr["feat"]) + " pen=" + str(sr.get("penalty", {}))
		last_debug["raw"] = float(sr.get("score", 0.0))
	var dots := 0
	for st: Dictionary in inner_stops:
		var d: float = st["dur"]
		if d >= _dot_min and d < _comma:
			dots += 1
	g.dots = clampi(dots - skip_last_stop, 0, _max_dots)
	return g


# =====================================================================================================================
# the last part

## The last stop was a charge: the glyph is [k0, k1]; the tail is everything after the stop.
func _final_with_charge(f: StrokeFeatures, k0: int, k1: int, stop: Dictionary, stroke: Stroke, syms: Array, opts: Dictionary, strict: float) -> Dictionary:
	var gp := f.path(k0, k1)
	var tp := f.path(int(stop["k1"]) + 1, f.last_k)
	var gpts: PackedVector2Array = gp["pts"]
	var tpts: PackedVector2Array = tp["pts"]
	var gbox := _bbox(gpts)
	var cl := _after_hold(tp, gp, stroke)
	# Nova has its own loop test outside _classify_tail. Keep the confirmed long stop,
	# and require the same clearance as an ordinary Nova around this final glyph.
	if cl.is_empty() and float(tp["len"]) >= SETTLE_FRAC * stroke.screen_height() \
			and _held_nova(tpts, gpts) and _clears(tpts, gbox):
		cl = {"ending": "nova", "p": 1.0}
	# A hand that slips after a long rest: the rest and the slip are the hold of whatever came before them. When that
	# ends in a flick, it is that flick, held (a Beam's hand, not a charge); otherwise the glyph was released on itself.
	if cl.is_empty() and float(tp["len"]) < SETTLE_FRAC * stroke.screen_height():
		var held := _final_part(f, k0, k1, stroke, syms, opts, strict)
		if held["ending"] in ["bolt", "wall", "rune", "raise"]:
			held["hold"] = float(stop["dur"]) + float(f.last_k - int(stop["k1"])) * f.dt + f.final_hold
			last_debug["cut"] = "held_flick"
			return held
	# what follows the stop is not a flick (a settle of the hand, too short or too crooked to be an ending): the glyph
	# was released on itself, a Burst, and the stop is its charge
	var ending: String = cl.get("ending", "burst")
	var lp := _strip_loops(gpts, gbox.size.length())
	var sr := _search(gpts, syms, opts, strict)
	var use_pts := gpts
	var loops := 0
	if int(lp["loops"]) > 0:
		var sr2 := _search(lp["pts"], syms, opts, strict)
		if float(sr2["score"]) > float(sr["score"]) + LOOP_KEEP_MARGIN:
			sr = sr2
			use_pts = lp["pts"]
			loops = lp["loops"]
	var g := _glyph(use_pts, sr, syms, opts, strict, f.stops_in(k0, k1), 0)
	g.loops = loops + int(cl.get("loops", 0))
	last_debug["cut"] = "charge_stop"
	return {"glyph": g, "glyph_pts": use_pts, "tail_pts": tpts if not cl.is_empty() else PackedVector2Array(), "ending": ending,
		"ending_conf": float(cl.get("p", 0.5)) if not cl.is_empty() else 1.0,
		"dir": cl.get("dir", Vector2.ZERO), "charge": float(stop["dur"])}


func _final_part(f: StrokeFeatures, k0: int, k1: int, stroke: Stroke, syms: Array, opts: Dictionary, strict: float) -> Dictionary:
	var P := f.path(k0, k1)
	var pts: PackedVector2Array = P["pts"]
	var cum: PackedFloat32Array = P["cum"]
	var ks: PackedInt32Array = P["ks"]
	var vs: PackedFloat32Array = P["vs"]
	var total: float = P["len"]
	var n := pts.size()
	var inner_stops := f.stops_in(k0, k1)
	# --- burst: the whole part is the glyph (read below, after the strongest cut when there is one: _burst)
	# (modifier loops at the end are taken off only when that matches clearly better: a glyph's own loops stay)
	var burst_loops := _strip_loops(pts, _bbox(pts).size.length())
	# a part that ends where it began is a closed glyph drawn whole: cutting off its closing line needs more evidence
	var closed_whole := pts[n - 1].distance_to(pts[0]) < CLOSED_END_FRAC * _bbox(pts).size.length()
	# how nearly it came back to its start: a line that ends there is more likely the glyph's own last one (_flick_need)
	var back_home := clampf(1.5 - pts[n - 1].distance_to(pts[0]) / maxf(float(_strong["home"]) * _bbox(pts).size.length(), 1.0), 0.0, 1.0)
	if n < 6 or total <= 0.0:
		return _finish_final(_burst(pts, burst_loops, syms, opts, strict, 0.0), f, k0, k1, inner_stops, syms, opts, strict)
	# --- candidate cuts
	var cands: Array = []
	var corners := _corners(pts, cum, total)
	for st: Dictionary in inner_stops:
		var ci := _index_after(ks, int(st["k1"]))
		if ci > 0 and ci < n - 2 and cum[ci] >= 0.35 * total:
			cands.append({"cut": ci, "kind": "stop", "stop": float(st["dur"])})
	for c: Dictionary in corners:
		var ci2: int = c["i"]
		if cum[ci2] >= 0.35 * total and cum[ci2] <= total * 0.95:
			cands.append({"cut": ci2, "kind": "corner"})
	# hook (imbue): a sharp last corner (the U-turn); the hook starts where the straight run into it starts, or at the
	# corner before it
	if not corners.is_empty():
		var lc: Dictionary = corners[corners.size() - 1]
		if absf(float(lc["turn"])) >= _imbue_turn * 0.8:
			var ia: int = lc["i"]
			var hs := _straight_run_before(pts, ia)
			if hs > 0 and cum[hs] >= 0.3 * total:
				cands.append({"cut": hs, "kind": "hook"})
			# the way out may run on from the glyph's last line with no corner between them: cut at a hook's own length too
			for out_k: float in _hook_outs:
				var hk := _index_at(cum, cum[ia] - out_k * _bbox(pts.slice(0, ia + 1)).size.length())
				if hk > 0 and cum[hk] >= 0.3 * total:
					cands.append({"cut": hk, "kind": "hook_on"})
			if corners.size() >= 2:
				var pc: Dictionary = corners[corners.size() - 2]
				if cum[int(pc["i"])] >= 0.3 * total:
					cands.append({"cut": int(pc["i"]), "kind": "hook"})
	var sj := _speed_jump(vs, cum, total)
	if sj > 0:
		cands.append({"cut": sj, "kind": "speed"})
	# the straight run that ends the stroke, loosely (a hand-drawn flick) and tightly (where a curve meets the flick)
	# (without the small spring back at a flick's end: _recoil_at)
	var run_pts := pts
	var spring := _recoil_at(pts)
	if spring > 0:
		run_pts = pts.slice(0, spring + 1)
	for tol: float in [0.6, 0.25]:
		var ss := _straight_suffix(run_pts, cum, cum[run_pts.size() - 1], tol)
		if ss > 0 and cum[ss] >= 0.35 * total:
			cands.append({"cut": ss, "kind": "straight"})
		# a long straight run may be the glyph's last line carried on by the flick: try cuts along it too
		if tol == 0.6 and ss > 0 and total - cum[ss] > 0.3 * total:
			for u: float in [0.33, 0.66]:
				var ci4 := _index_at(cum, cum[ss] + u * (total - cum[ss]))
				if cum[ci4] >= 0.35 * total and ci4 < n - 2:
					cands.append({"cut": ci4, "kind": "along"})
	# the line coming back to where it began: a closed glyph (an hourglass, a Z with its closing diagonal) ends there
	var back := _return_to_start(pts, cum, total)
	if back > 0:
		cands.append({"cut": back, "kind": "closing"})
	var fixed_i := _index_at(cum, total * (1.0 - _tail_frac))
	cands.append({"cut": fixed_i, "kind": "fixed"})
	# the designed endings' own cuts (a tail longer than the usual flick: a lasso, a ring under the glyph)
	for nc: Dictionary in _form_cuts(pts):
		if cum[int(nc["cut"])] >= 0.15 * total and int(nc["cut"]) < n - 3:
			cands.append(nc)
	for nv: int in _nova_cut(pts, cum, total):
		cands.append({"cut": nv, "kind": "nova"})
	# A fast reversal can turn back along the last line. The angle
	# window may centre on a sample just before the actual tip. Only
	# when there is no recognised ending, try that nearby extremum.
	# It still has to be a full straight flick with the ordinary cues.
	if not corners.is_empty():
		var last_turn: Dictionary = corners[-1]
		var kink := int(last_turn.i)
		if absf(float(last_turn.turn)) >= _imbue_turn and cum[kink] >= total * 0.35:
			var axis := (pts[-1] - pts[kink]).normalized()
			var tip := kink
			for i in range(kink + 1, n - 2):
				if cum[i] - cum[kink] > total * 0.06 or (pts[i] - pts[tip]).dot(axis) >= 0.0:
					break
				tip = i
			if tip > kink:
				cands.append({"kind": "retrace", "cut": tip})
	# --- classify every tail
	var glyph_speed := _median_speed(vs, cum, total * 0.6)
	var returns: Array = []
	var hyps: Array = []
	var seen: Dictionary = {}
	for c: Dictionary in cands:
		if c.kind == "retrace" and not hyps.is_empty():
			continue
		var ci3: int = c["cut"]
		# The speed jump can coincide with the start of a complete ring.
		# Rejecting a flick at that sample does not test the enclosing
		# loop. Keep any accepted tail and all ordinary Nova checks.
		var untried_ring: bool = c.kind == "nova" and ci3 == sj and hyps.is_empty() and returns.is_empty()
		# A fast exit from crossed bars can put the speed break just
		# before the corner. A rejected flick there has not tested the
		# independently detected, enclosing ring at the same corner.
		if c.kind == "nova" and seen.get(ci3) == "corner" and sj > 0 and sj < ci3 and ci3 - sj <= 2 \
				and hyps.is_empty() and returns.is_empty() and inner_stops.is_empty() and _has_power("nova") \
				and absf(_turn_at(corners, ci3)) >= 90.0 and _crossed_bars(corners, pts, ci3) and _rings(pts, ci3):
			untried_ring = true
		if seen.has(ci3) and not untried_ring:
			continue
		var near_dup := false
		for s2: int in seen.keys():
			if absf(cum[s2] - cum[ci3]) < 0.02 * total and c["kind"] == "fixed":
				near_dup = true
		if near_dup:
			continue
		seen[ci3] = c.kind
		var gpts := pts.slice(0, ci3 + 1)
		var tpts := pts.slice(ci3)
		var gbox := _bbox(gpts)
		var cl: Dictionary
		if c["kind"] == "nova":
			cl = {"ending": "nova", "straight": 1.0, "len": 1.0, "dir": Vector2.ZERO}
			if not _encloses(tpts, gpts) or not _clears(tpts, gbox):
				continue
		else:
			_why_tag = "%s@%d" % [c["kind"], ci3]
			cl = _classify_tail(tpts, gpts, gbox, stroke.caster_screen, {"stop": c["kind"] == "stop",
				"loop": int(_strip_loops(gpts, gbox.size.length())["loops"]) > 0,
				"vs": vs.slice(ci3), "glyph_speed": glyph_speed})
		if c.kind == "retrace" and cl.get("ending", "") not in FLICKS:
			continue
		if cl.is_empty() or (c["kind"] == "hook_on" and cl["ending"] != "imbue"):   # (that cut is only ever a hook's)
			continue
		# the cue that a flick starts here: a stop (charge), a speed jump, a corner, a closing loop
		# (a speed-up weighs more than a corner: glyphs have corners of their own)
		var cue := 0.0
		if c["kind"] == "stop" or c["kind"] == "nova":
			cue = 1.0
		elif c["kind"] == "closing":
			cue = _closing_cue
		# a lasso's speed-up is its lead's (the loop at its tip is drawn slower)
		var tail_end := n - 1 if not cl.has("lead_end") else ci3 + int(cl["lead_end"])
		var tail_speed := _mean(vs, ci3 + 1, tail_end)
		var speed_cue := 0.0
		if glyph_speed > 0.0:
			speed_cue = clampf((tail_speed / glyph_speed - 1.0) / maxf(_jump - 1.0, 0.05), 0.0, 1.0)
		# a tick's or a lasso's own kink against the glyph's last direction is its corner
		var corner_cue := clampf((maxf(absf(_turn_at(corners, ci3)), float(cl.get("kink", 0.0))) - _corner * 0.5) / 60.0, 0.0, 1.0)
		cue = maxf(cue, minf(1.0, _speed_w * speed_cue + (1.0 - _speed_w) * corner_cue))
		if cl["ending"] == "imbue":
			cue = maxf(cue, 1.0 - _speed_w)
		if cl.has("cue_floor"):
			cue = maxf(cue, float(cl["cue_floor"]))
		if cl.get("cue_loop", false):
			cue = maxf(cue, _closing_cue)
		var stop_cue: bool = c["kind"] == "stop"
		if cl["ending"] == "mark":
			# a stop at the tick's corner: the tick takes the stronger of its two cues (the stop is no charge, no dot)
			var apex_i := ci3 + int(cl["apex"])
			for st2: Dictionary in inner_stops:
				var si := _index_after(ks, int(st2["k1"]))
				if absi(si - apex_i) <= 3:
					cue = 1.0
		var p := clampf(0.5 * cue + 0.25 * float(cl.get("straight", 1.0)) + 0.25 * float(cl.get("len", 1.0)), 0.0, 1.0)
		var group: Array = returns if cl.get("rounded", false) else hyps
		group.append({"kind": c["kind"], "cut": ci3, "ending": cl["ending"], "p": p, "cue": cue, "charge": float(c.get("stop", 0.0)),
			"dir": cl.get("dir", Vector2.ZERO), "gpts": gpts, "closes": c["kind"] != "nova" and cl["ending"] != "orbit" and _tail_closes(tpts, gpts, gbox, cl["ending"] != "wall"),
			"xloops": int(cl.get("loops", 0)), "apex": ci3 + int(cl.get("apex", 0)), "stop_cue": stop_cue,
			"tail_need": _flick_need(cl["ending"], tpts, gbox, speed_cue)})
		if c.kind == "nova" and inner_stops.is_empty():
			group[-1]["speed_cut"] = sj
	_ring_pass(hyps, pts, cum, total, syms, opts, strict, corners, sj if k0 > f.first_k and inner_stops.is_empty() else -1)
	if k0 > f.first_k and inner_stops.is_empty() and f.final_hold < _beam_hold:
		_written_ring_exit(hyps, pts, cum, total, corners, sj, syms, opts, strict)
		if hyps.is_empty() and sj >= 10 and sj < n - 10 and _has_power("nova"):
			_open_rim_exit(hyps, pts, cum, total, corners, sj, syms, opts, strict)
	_tick_pass(hyps, pts, cum, total, syms, opts, strict)
	# Preserve the original cut whenever a clean hook already fits.
	if not returns.is_empty() and not hyps.any(func(h: Dictionary) -> bool: return h.ending == "imbue"):
		hyps.append_array(returns)
	if k0 > f.first_k and back > 0 and not _seam_stab(hyps, corners, back, P, glyph_speed * f.h, syms, opts, strict):
		_closed_return(hyps, corners, back, syms, opts, strict)
	if k0 > f.first_k and back >= 3 and inner_stops.is_empty():
		_arch_hook(hyps, pts, P.ts, glyph_speed * f.h, back, syms, opts, strict)
	# A fifth slash at the glyph's pace can look like the first leg
	# of a hook. Keep the actual classified flick for a second look
	# only if the speed jump starts at that last reversal.
	var tooth_flick := {}
	if k0 > f.first_k and inner_stops.is_empty() and corners.size() == 5 and sj == int(corners[4].i) \
			and sj > 0 and _even_teeth(pts, corners, sj):
		var foot := int(corners[3].i)
		var pace: float = _jump * glyph_speed * f.h
		if cum[sj] - cum[foot] < pace * (P.ts[sj] - P.ts[foot]) and total - cum[sj] >= pace * (P.ts[-1] - P.ts[sj]):
			for trial: Dictionary in hyps:
				if trial.ending == "rune" and trial.kind == "corner" and trial.cut == sj and not trial.stop_cue and float(trial.cue) >= _lead_cue:
					tooth_flick = trial
					break
	if not _return_over_line(hyps, corners, syms, opts, strict):
		_hook_pass(hyps, pts, cum, total, syms, opts, strict)
	if k0 > f.first_k and inner_stops.is_empty() and f.final_hold < _beam_hold and _has_power("imbue"):
		_open_return(hyps, pts, P.ts, corners, sj, glyph_speed * f.h)
	if back > 0 and back + 4 < n and _has_power("imbue") and not hyps.is_empty() \
			and hyps.all(func(h: Dictionary) -> bool: return h.ending == "rune" and not h.stop_cue):
		_closed_hook(hyps, pts, back, stroke.caster_screen, syms, opts, strict)
	if k0 > f.first_k and _has_power("imbue") and not hyps.is_empty() \
			and hyps.all(func(h: Dictionary) -> bool: return h.ending == "rune" and not h.stop_cue):
		if inner_stops.is_empty():
			_fast_fold(hyps, pts, P.ts, glyph_speed * f.h, stroke.caster_screen, syms, opts, strict)
		if inner_stops.is_empty() and not hyps.any(func(h: Dictionary) -> bool: return h.ending == "imbue"):
			_square_fold(hyps, corners, pts, stroke.caster_screen, syms, opts, strict)
		# A pause inside the sign is harmless. A pause inside either
		# leg would invalidate the speed test, so keep the stab there.
		if not hyps.any(func(h: Dictionary) -> bool: return h.ending == "imbue") \
				and (inner_stops.is_empty() or (corners.size() >= 2 and int(inner_stops[-1].k1) < k0 + int(corners[-2].i))):
			_quick_return(hyps, corners, pts, P.ts, glyph_speed * f.h, stroke.caster_screen, syms, opts, strict)
	# The last upward sample of a hook can read as a Bolt immediately
	# before the descending Rune. Compare their shared turn against a
	# complete sign followed by two separate accelerated legs.
	if k0 > f.first_k and inner_stops.is_empty() and f.final_hold < _beam_hold and _has_power("imbue") \
			and hyps.size() == 2 and corners.size() >= 2 and sj == int(corners[-1].i) - 1 \
			and absf(float(corners[-1].turn)) >= _imbue_turn \
			and hyps.any(func(h: Dictionary) -> bool: return h.kind == "corner" and h.ending == "rune" and h.cut == sj + 1) \
			and hyps.any(func(h: Dictionary) -> bool: return h.kind == "speed" and h.ending == "bolt" and h.cut == sj):
		var launch := int(corners[-2].i)
		if launch >= 5 and sj >= launch + 2 and sj + 5 < n and glyph_speed > 0.0:
			_try_return(hyps, launch, sj + 1, pts, P.ts, glyph_speed * f.h, stroke.caster_screen, syms, opts, strict, true)
	if hyps.is_empty():
		return _finish_final(_burst(pts, burst_loops, syms, opts, strict, 0.0), f, k0, k1, inner_stops, syms, opts, strict)
	# When the flat top of a hook falls on either side of a sampled
	# corner, the corner and its trailing edge can both read as Rune.
	# A crossed glyph ending before a genuine hairpin scores better.
	if k0 > f.first_k and inner_stops.is_empty() and _has_power("imbue") and corners.size() >= 2 \
			and hyps.size() == 2 and hyps.all(func(h: Dictionary) -> bool: return h.ending == "rune"):
		var hook_start := int(corners[-2].i)
		var hook_peak := int(corners[-1].i)
		if hook_start >= 6 and hook_peak >= hook_start + 4 and hook_peak + 4 < n and int(hyps[0].cut) == hook_peak and int(hyps[1].cut) == hook_peak + 1:
			var hook_glyph := pts.slice(0, hook_start + 1)
			var hook_size := _bbox(hook_glyph).size.length()
			var hook_out := pts[hook_peak - 1] - pts[hook_start]
			var hook_back := pts[-1] - pts[hook_peak + 1]
			var hook_bridge := pts[hook_peak + 1] - pts[hook_peak - 1]
			var hook_span: float = P.ts[-1] - P.ts[hook_peak + 1]
			if hook_out.length() >= _tail_min * hook_size and hook_back.length() >= _core_hook * hook_size \
					and hook_bridge.length() >= 0.5 * _imbue_out * hook_size and hook_bridge.length() <= _imbue_out * hook_size \
					and absf(rad_to_deg(hook_out.angle_to(hook_back))) >= 180.0 - _corner \
					and absf(absf(rad_to_deg(hook_bridge.angle_to(hook_back))) - 90.0) <= _core \
					and hook_span > 0.0 and hook_back.length() >= hook_span * _jump * glyph_speed * f.h \
					and _bow_of(pts.slice(hook_start, hook_peak)) <= _bow and _bow_of(pts.slice(hook_peak + 1)) <= _bow \
					and _bbox(pts.slice(hook_start)).size.length() <= _imbue_size * hook_size:
				var hook_before := _search(hook_glyph, syms, opts, strict)
				var hook_after := _search(hyps[0].gpts, syms, opts, strict)
				if hook_before.label == "X" and hook_before.label == hook_after.label and float(hook_before.score) >= maxf(0.90, float(hook_after.score) + 2.0 * _hook_clear):
					hyps.push_front({"kind":"corner", "cut":hook_start, "ending":"imbue", "cue":1.0, "charge":0.0,
						"p":0.75 + 0.25 * minf(1.0, hook_back.length() / (0.5 * hook_size)), "dir":hook_back.normalized(), "gpts":hook_glyph,
						"closes":false, "xloops":0, "apex":hook_peak, "stop_cue":false, "tail_need":INF})
	if k0 > f.first_k and sj >= 8 and inner_stops.is_empty() and f.final_hold < _beam_hold and _has_power("imbue"):
		_short_crossbar(hyps, pts, P.ts, glyph_speed * f.h, sj, stroke.caster_screen, syms, opts, strict)
		_rounded_return(hyps, pts, P.ts, corners, glyph_speed * f.h, sj, stroke.caster_screen, syms, opts, strict)
	# A flat return can have a short bridge between the two legs.
	if k0 > f.first_k and inner_stops.is_empty() and hyps.size() == 1 and _has_power("imbue") \
			and hyps[0].kind == "straight" and hyps[0].ending == "rune" and sj >= 8 \
			and int(hyps[0].cut) == sj + 2 and absf(_turn_at(corners, sj)) >= 180.0 - _corner:
		_bridged_return(hyps, pts, P.ts, glyph_speed * f.h, sj, stroke.caster_screen, syms, opts, strict)
	if k0 > f.first_k and inner_stops.is_empty() and sj >= 0:
		_refine_teeth(hyps, corners, pts, cum, sj, stroke.caster_screen, syms, opts, strict, tooth_flick)
	# An enclosing sweep can finish on a tangent that looks like a
	# Bolt. A nearly exact square closure followed by acceleration
	# and a separate full turn is still a ring, even on the same curl.
	# A small tangent at the far rim may be classified as a straight
	# flick. Only reconsider a drop that closes at a local minimum
	# then accelerates into a separate enclosing revolution.
	var rim_flick: bool = hyps.size() == 1 and hyps[0].kind == "straight" and hyps[0].ending == "bolt" \
			and total - cum[int(hyps[0].cut)] <= 2.0 * total * float(_nova_deep[2])
	if k0 > f.first_k and sj >= 8 and inner_stops.is_empty() and _has_power("nova") and corners.size() >= 3 \
			and (rim_flick or hyps.all(func(h: Dictionary) -> bool: return h.kind == "closing" and h.ending == "bolt")):
		for join in range(sj - 2, mini(sj + (4 if rim_flick else 3), n - 9)):
			if rim_flick and cum[join + 1] - cum[join] < _jump * (cum[join] - cum[join - 1]):
				continue
			var inside := pts.slice(0, join + 1)
			var outer := pts.slice(join)
			var inner_box := _bbox(inside)
			if pts[join].distance_to(pts[0]) > 0.05 * inner_box.size.length() or not _rings(pts, join) \
					or not _clears(outer, inner_box) or _final_loop(outer, NOVA_FINAL_LOOP_DEG) < 0:
				continue
			var shape := _search(inside, syms, opts, strict)
			# A closed drop can leave on the same tangent. Require a
			# local return at the tip and only a short flick on the rim.
			var gap := pts[join].distance_to(pts[0])
			var drop_rim: bool = shape.label == "drop" and hyps.size() == 1 \
					and total - cum[int(hyps[0].cut)] <= 2.0 * total * float(_nova_deep[2]) \
					and gap < pts[join - 1].distance_to(pts[0]) and gap < pts[join + 1].distance_to(pts[0])
			if ((not rim_flick and shape.label == "square") or drop_rim) and float(shape.score) >= 0.90:
				hyps.push_front({"kind":"nova","cut":join,"ending":"nova","p":1.0,"cue":1.0,"charge":0.0,"dir":Vector2.ZERO,
					"gpts":inside,"closes":false,"xloops":0,"apex":join,"stop_cue":false,"tail_need":INF})
				break
	# On a smooth exit from a closed drop the speed estimate may land
	# just outside its tip. Only refine an already detected outer ring
	# when the sole competing flick is a short tangent at its far rim.
	if k0 > f.first_k and sj >= 8 and inner_stops.is_empty() and hyps.size() == 2 and "drop" in syms:
		var ring_index := 0 if hyps[0].kind == "nova" else 1
		var ring: Dictionary = hyps[ring_index]
		var rival: Dictionary = hyps[1 - ring_index]
		if ring.kind == "nova" and rival.kind == "straight" and rival.ending == "bolt" \
				and total - cum[int(rival.cut)] <= 2.0 * total * float(_nova_deep[2]):
			var edge := int(ring.cut)
			for tip in range(maxi(6, sj - 2), mini(edge, n - 9)):
				var gap_px := pts[tip].distance_to(pts[0])
				if gap_px >= pts[tip-1].distance_to(pts[0]) or gap_px >= pts[tip+1].distance_to(pts[0]):
					continue
				var core := pts.slice(0, tip + 1)
				if cum[edge] - cum[tip] > total * float(_nova_deep[2]) or gap_px > 0.05 * _bbox(core).size.length() \
						or not _rings(pts, tip) or not _clears(pts.slice(tip), _bbox(core)):
					continue
				var read := _search(core, syms, opts, strict)
				if read.label == "drop" and float(read.score) >= 0.94:
					ring.cut = tip
					ring.apex = tip
					ring.gpts = core
					break
	# A Nova may turn in the opposite sense to the second lobe of
	# an infinity sign. An early ring cut then includes only one lobe.
	# Keep the full glyph only if the pen revisits the central crossing
	# and a separate enclosing revolution still follows both lobes.
	if k0 > f.first_k and hyps.size() == 1 and hyps[0].kind == "nova" and "infinity" in syms:
		var split_at := int(hyps[0].cut)
		var strongest_loop := 0.91
		for edge in range(maxi(12, split_at * 2 - 7), mini(n - 10, split_at * 2 + 10)):
			var gap := pts[edge].distance_to(pts[0])
			if gap > pts[edge - 1].distance_to(pts[0]) or gap > pts[edge + 1].distance_to(pts[0]):
				continue
			var core := pts.slice(0, edge + 1)
			var bounds := _bbox(core)
			var span := bounds.size.length()
			if gap > 0.08 * span or bounds.get_center().distance_to(pts[0]) > 0.12 * span:
				continue
			var rim := pts.slice(edge)
			if not _clears(rim, bounds) or not _encloses(rim, core) or _final_loop(rim, NOVA_FINAL_LOOP_DEG) < 0:
				continue
			var full_read := _search(core, syms, opts, strict)
			if full_read.label == "infinity" and float(full_read.score) > strongest_loop:
				strongest_loop = float(full_read.score)
				hyps[0].cut = edge
				hyps[0].apex = edge
				hyps[0].gpts = core
	# A fast hook can start on the closing corner of a glyph. The speed
	# detector sometimes places its start one sample into the return.
	if k0 > f.first_k and back >= 5 and inner_stops.is_empty() and corners.size() >= 2 \
			and int(corners[-2].i) == back and absf(float(corners[-2].turn)) >= _imbue_turn \
			and absf(float(corners[-1].turn)) >= _imbue_turn and f.final_hold < _beam_hold:
		_corner_return(hyps, pts, P.ts, glyph_speed * f.h, back, int(corners[-1].i), stroke.caster_screen, syms, opts, strict)
	# A quick reverse sweep along the foot of a written Z can look like
	# a loop starting at the elbow of a seven. A retraced straight edge
	# encloses no area. Keep the normal Wall cut and all real loops.
	if k0 > f.first_k and sj >= 0 and corners.size() == 3 and inner_stops.is_empty() \
			and f.final_hold < _beam_hold and absf(float(corners[-1].turn)) >= 180.0 - _corner \
			and absi(sj - int(corners[-1].i)) <= 1 and "Z" in syms:
		var foot := int(corners[-1].i)
		var zig := pts.slice(0, foot + 1)
		if _angular_z(zig, _bbox(zig)) and _bow_of(pts.slice(foot)) <= _bow \
				and hyps.any(func(h: Dictionary) -> bool: return h.ending == "wall" and int(h.cut) == foot and float(h.cue) >= _lead_cue):
			for i in range(hyps.size() - 1, -1, -1):
				if hyps[i].ending == "orbit" and int(hyps[i].cut) < foot:
					hyps.remove_at(i)
	if k0 > f.first_k and sj >= 8 and inner_stops.is_empty() and f.final_hold < _beam_hold and _has_power("nova") \
			and hyps.size() == 1 and hyps[0].kind == "straight" and hyps[0].ending == "bolt":
		var outlined := _enclosing_rim(P, corners, sj, int(hyps[0].cut), syms, opts, strict)
		if not outlined.is_empty():
			hyps[0] = outlined
	# --- shapes: hypotheses by cue; a hypothesis only matters if it can beat the best so far, which sets $Q's threshold
	# (early abandoning makes a hopeless hypothesis cheap). Cuts within 3% of the length of a stronger cue are the same cut.
	hyps.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["cue"]) > float(y["cue"]))
	# the strongest cut first when something marks it (a stop, a speed-up, a closing loop: cue >= ending.lead_cue): the
	# whole part then only matters if it reads within ending.min_gain (+ the cut's no-cue gain) of that cut, which is the
	# whole part's $Q threshold, so a part spoiled by its flick is not matched in full (speed; the choice is the same:
	# below that bar the cut wins whatever the whole part's exact score)
	var lead_sr := {}
	var lead_pts := PackedVector2Array()
	var lead_loops := 0
	var floor0 := 0.0
	if float((hyps[0] as Dictionary)["cue"]) >= _lead_cue:
		var hy0: Dictionary = hyps[0]
		lead_pts = hy0["gpts"]
		var lp0 := _strip_loops(lead_pts, _bbox(lead_pts).size.length())
		if int(lp0["loops"]) > 0:
			lead_pts = lp0["pts"]
			lead_loops = lp0["loops"]
		lead_sr = hy0.rim_read if hy0.has("rim_read") and lead_loops == 0 else _search(lead_pts, syms, opts, strict)
		# A corner exit can leave two sharp turns on a tightly closed sign.
		# The fast shortlist can miss a closer outline after the corner
		# penalties. Recheck the same points with every eligible template.
		if k0 > f.first_k and hy0.kind == "corner" and hy0.ending == "bolt" and lead_loops == 0 \
				and inner_stops.is_empty() and f.final_hold < _beam_hold and lead_sr.label == "crescent" \
				and float(lead_sr.score) >= _mixture_floor and float(lead_sr.score) < Tuning.f("quality.clean_min") \
				and lead_sr.feat[GlyphStructure.F_CLOSE] < 0.5 * CLOSED_END_FRAC and lead_sr.feat[GlyphStructure.F_CROSS] == 0.0 \
				and lead_sr.feat[GlyphStructure.F_OUTER] > 110.0 and lead_sr.feat[GlyphStructure.F_SECOND] > 80.0 \
				and "triangle" in syms and not q._own_labels.has("crescent") and not q._own_labels.has("triangle"):
			var detailed := q.recognize_cloud(lead_sr.base_cloud, {"labels": syms, "strictness": strict,
				"penalty": lead_sr.penalty, "exhaustive": true})
			if detailed.label == "triangle" and float(detailed.score) >= Tuning.f("quality.clean_min") \
					and float(detailed.score) > float(lead_sr.score):
				lead_sr.merge(detailed, true)
		if lead_sr["label"] != "":
			if hy0["ending"] == "wall" and hy0["closes"] and inner_stops.is_empty() and _wall_exits_outline(hyps, pts, back):
				hy0["closes"] = false
			# An open cross can finish with a hook whose tip passes near
			# the first dot. A distinct fast climb and a faster downstroke
			# show that the pen continued beyond the first dot.
			if hy0.kind == "corner" and hy0.ending == "imbue" and hy0.closes and k0 > f.first_k \
					and lead_loops == 0 and inner_stops.is_empty() and f.final_hold < _beam_hold and sj == back \
					and back == int(hy0.apex) and back >= int(hy0.cut) + 3 and back + 3 < n \
					and not GlyphBank.is_closed(lead_sr.label) and not q._own_labels.has(lead_sr.label) \
					and float(lead_sr.score) >= 0.90 and absf(_turn_at(corners, int(hy0.cut))) >= 180.0 - _corner \
					and _crossed_bars(corners, pts, int(hy0.cut)) and glyph_speed > 0.0:
				var hook_foot := int(hy0.cut)
				var up_leg := pts[back] - pts[hook_foot]
				var down_leg := pts[-1] - pts[back]
				var fast: float = _jump * glyph_speed * f.h
				if absf(rad_to_deg(up_leg.angle_to(down_leg))) >= _imbue_turn and _bow_of(pts.slice(back)) <= _bow \
						and P.ts[back] > P.ts[hook_foot] and P.ts[-1] > P.ts[back] \
						and up_leg.length() >= fast * (P.ts[back] - P.ts[hook_foot]) and down_leg.length() >= fast * (P.ts[-1] - P.ts[back]):
					var turn_read := _search(pts.slice(0, back + 1), syms, opts, strict)
					if turn_read.label == lead_sr.label and float(lead_sr.score) >= float(turn_read.score) + 2.0 * _hook_clear:
						hy0.closes = false
			floor0 = maxf(0.0, float(lead_sr["score"]) + _hyp_bonus(hy0) - _min_gain - _hyp_extra(hy0, closed_whole) - 1e-4)
	var best := _burst(pts, burst_loops, syms, opts, strict, floor0)
	var sr0: Dictionary = best["sr"]
	# below the bar its exact score is not known: the bar stands for it (an upper bound) and it cannot win
	var conf0 := float(best["score"]) if sr0["label"] != "" else floor0
	if sr0["label"] == "":
		best["score"] = -1.0
	var dbg: Array = []
	var tried: Array = []
	var alts := {}
	var edge := INF         # the last step across the bar between the whole glyph and a flick (< 0: short of it)
	var edge_as := ""
	if sr0["label"] != "":
		_note_alt(alts, sr0["label"], conf0)
		if String(sr0.get("runner_up", "")) != "":
			_note_alt(alts, sr0["runner_up"], float(sr0["runner_up_score"]))
	elif sr0.has("near_label"):
		_note_alt(alts, sr0["near_label"], float(sr0["near_score"]))
	# Animation's seven has a straight first leg. Cutting at the elbow
	# can mistake that line for a wave and the second leg for a flick.
	# A distinct ending, a pause or a real hold still competes normally.
	var seven := -1
	if sr0.label == "T" and conf0 >= 0.85 and inner_stops.is_empty() and f.final_hold < _beam_hold and int(best.loops) == 0:
		seven = _seven_elbow(pts, cum)
	for hi in hyps.size():
		var hy: Dictionary = hyps[hi]
		if seven >= 0 and hy.ending == "bolt" and hy.kind in ["straight", "corner"] \
				and absf(cum[int(hy.cut)] - cum[seven]) <= 0.10 * total:
			continue
		# A fast sweep can cross the pen's start and make an open sign
		# look closed. The smoothed speed cue can precede the turn.
		# Keep the actual launch point if the last slow step and first
		# fast step straddle the turn, and the entire exit is straight.
		var sweep_return := false
		if closed_whole and k0 > f.first_k and best.kind == "burst" and inner_stops.is_empty() and f.final_hold < _beam_hold \
				and hy.kind == "straight" and hy.ending == "wall" and not hy.closes and float(hy.cue) >= _lead_cue \
				and sj >= 0 and hyps[0].kind == "speed" and hyps[0].ending == "wall" and sj == int(hyps[0].cut) \
				and int(hy.cut) > sj and int(hy.cut) < n - 1 and cum[hy.cut] - cum[sj] < 0.03 * total \
				and edge_as == "wall" and edge < 0.0 and int(best.loops) == 0 and lead_loops == 0 \
				and sr0.label != "" and not GlyphBank.is_closed(sr0.label) and lead_sr.get("label","") == sr0.label \
				and float(lead_sr.score) >= maxf(conf0,Tuning.f("quality.clean_min")):
			var turn_i := int(hy.cut)
			var last_s: float = P.ts[turn_i] - P.ts[turn_i-1]
			var first_s: float = P.ts[turn_i+1] - P.ts[turn_i]
			var across_s: float = P.ts[-1] - P.ts[turn_i]
			var threshold: float = _jump * glyph_speed * f.h
			var approach: Vector2 = pts[turn_i] - pts[turn_i-1]
			var departure: Vector2 = pts[turn_i+1] - pts[turn_i]
			var span_x: float = pts[-1].x - pts[turn_i].x
			sweep_return = last_s > 0.0 and first_s > 0.0 and across_s > 0.0 \
					and approach.length() < threshold * last_s and absf(departure.x) >= threshold * first_s \
					and absf(span_x) >= threshold * across_s and span_x * (pts[-1].x - pts[0].x) > 0.0 \
					and absf(rad_to_deg(approach.angle_to(departure))) >= _corner and _bow_of(pts.slice(turn_i)) < 0.25 * _bow
			if sweep_return:
				var core_read := _search(hy.gpts, syms, opts, strict)
				sweep_return = core_read.label == sr0.label and float(core_read.score) > float(lead_sr.score)
		var dup := false
		for c2: int in tried:
			if sweep_return:
				continue
			if absf(cum[c2] - cum[int(hy["cut"])]) < 0.03 * total:
				# A large outer ring can dwarf the last turn of the inner
				# glyph. If the leading cut was weak, compare other valid
				# joins against the length of the glyph, without the ring.
				# A returning outline can turn in the same direction as
				# the ring. Keep that cut only with an independent closure.
				if hy["ending"] == "nova" and hyps[0]["ending"] == "nova" \
						and float(lead_sr.get("score", 0.0)) < _nova_deep_floor \
						and absf(cum[c2] - cum[int(hy["cut"])]) >= 0.03 * cum[c2] \
						and _rings(pts, int(hy["cut"])) and (not _curls_on(pts, int(hy["cut"])) \
							or _closed_ring_join(pts, cum, total, int(hy["cut"])) >= 0 \
							or (int(hy.get("speed_cut", -1)) == int(hy.cut) - 1 and _crossed_bars(corners, pts, int(hy.cut)))):
					continue
				# A fast outer loop can hide the last foot of an open arch.
				# If the launch point is already a ring candidate, compare it
				# normally when the pen speeds up into a separate full turn.
				if hy.ending == "nova" and hyps[0].ending == "nova" and k0 > f.first_k \
						and inner_stops.is_empty() and f.final_hold < _beam_hold and lead_loops == 0 \
						and lead_sr.get("label","") == "omega" and float(lead_sr.score) < 0.80 \
						and sj >= 8 and absi(int(hy.cut) - sj) <= 1 and int(hy.cut) > c2 and int(hy.cut) < n - 9:
					var join_at := int(hy.cut)
					var rim := pts.slice(join_at)
					var arch_pts: PackedVector2Array = hy.gpts
					if cum[join_at] - cum[c2] >= 0.03 * cum[c2] and cum[join_at+1] - cum[join_at] >= _jump * (cum[join_at] - cum[join_at-1]) \
							and _rings(pts, join_at) and not _curls_on(pts, join_at) and _final_loop(rim, NOVA_FINAL_LOOP_DEG) >= 0 \
							and _clears(rim, _bbox(arch_pts)) and _encloses(rim, arch_pts):
						var full_arch := _search(arch_pts, syms, opts, strict)
						if full_arch.label == "omega" and float(full_arch.score) >= maxf(0.90, float(lead_sr.score) + _nova_deep_gain):
							continue
				# A return across the second sign can accelerate a sample before
				# its outermost point. Keep the adjacent, straighter wall exit
				# for normal scoring when the first cut just missed the bar.
				if k0 > f.first_k and best.kind == "burst" and inner_stops.is_empty() and f.final_hold < _beam_hold \
						and hy.ending == "wall" and hy.kind == "straight" and int(hy.cut) == c2 + 1 \
						and hyps[0].ending == "wall" and hyps[0].kind == "straight" and int(hyps[0].cut) == c2 \
						and sj >= 0 and sj <= c2 and float(hy.cue) >= _lead_cue and not bool(hy.closes) \
						and int(best.loops) == 0 and lead_loops == 0 and edge_as == "wall" and edge >= -_hook_clear and edge < 0.0 \
						and sr0.label != "" and lead_sr.get("label", "") == sr0.label and float(lead_sr.score) >= Tuning.f("quality.clean_min"):
					var pivot := int(hy.cut)
					var sweep := pts[-1] - pts[pivot]
					var span_s: float = P.ts[-1] - P.ts[pivot]
					if span_s > 0.0 and absf(sweep.x) >= _jump * glyph_speed * f.h * span_s \
							and (pts[pivot].x - pts[c2].x) * sweep.x < 0.0 and (pts[pivot].x - pts[0].x) * sweep.x < 0.0 \
							and _bow_of(pts.slice(pivot)) * 2.0 < _bow_of(pts.slice(c2)):
						continue
				# The last foot of an arch can end one sample after the
				# corner. Keep the straight exit if that sample completes
				# a much stronger second sign. Still score both normally.
				if k0 > f.first_k and inner_stops.is_empty() and hy.kind == "straight" \
						and hy.ending == "bolt" and hyps[0].ending == "bolt" and hyps[0].kind == "corner" \
						and c2 == int(hyps[0].cut) and int(hy.cut) == c2 + 1 and lead_sr.get("label", "") == "C" \
						and float(lead_sr.score) < 0.75:
					var arch := _search(hy.gpts, syms, opts, strict)
					if arch.label == "omega" and arch.score >= lead_sr.score + 0.2:
						if arch.score >= 0.90:
							continue
						# A rounded arch may score lower even on a clean read.
						# A single extra point must complete the missing foot
						# at both sampling scales. The cuts still compete below.
						if arch.score >= Tuning.f("quality.clean_min") and lead_loops == 0 \
								and lead_sr.feat[GlyphStructure.F_FOOT] >= 90.0 and lead_sr.feat[GlyphStructure.F_FEET] < 45.0 \
								and arch.feat[GlyphStructure.F_FEET] >= 90.0 and arch.feat[GlyphStructure.F_SPLAY] >= 45.0 \
								and arch.feat[GlyphStructure.F_CROSS] == 0.0 and not q._own_labels.has("omega") and not q._own_labels.has("C"):
							continue
				dup = true
				break
		if dup:
			continue
		tried.append(int(hy["cut"]))
		var bonus := _hyp_bonus(hy)
		var extra := _hyp_extra(hy, closed_whole and not sweep_return)
		var bar := conf0 + _min_gain + extra - bonus
		# a flick that plainly leaves the glyph is not swallowed into another symbol: its own bar (_flick_need)
		var flick_bar := INF
		if float(hy.get("tail_need", INF)) < INF:
			flick_bar = conf0 + maxf(-float(_strong["slack"]), float(hy["tail_need"]) + float(_strong["whole"]) * (conf0 - 0.8)
				+ float(_strong["closes"]) * (1.0 if hy["closes"] else back_home) + (_nocue_gain if closed_whole else 0.0))
		var need := minf(bar, flick_bar)
		if best["kind"] != "burst":
			need = maxf(need, float(best["score"]) - bonus)
		# modifier loops between the glyph and the flick are matched without them (checked again for the winner below)
		var mpts: PackedVector2Array = hy["gpts"]
		var lp := {"loops": 0}
		var sr: Dictionary
		if hi == 0 and not lead_sr.is_empty():
			mpts = lead_pts
			lp["loops"] = lead_loops
			sr = lead_sr
		else:
			lp = _strip_loops(mpts, _bbox(mpts).size.length())
			if int(lp["loops"]) > 0:
				mpts = lp["pts"]
			sr = _search(mpts, syms, opts, strict, [], -1, need)
		# A seven descends one top-bar width. An along cut inside that
		# stroke can improve the template score by cropping the foot.
		# Keep an independent flick, including a faster collinear one.
		if seven > 0 and k0 > f.first_k and best.kind == "burst" and sj < 0 \
				and corners.size() == 1 and int(corners[0].i) == seven and int(lp.loops) == 0 \
				and hy.kind in ["along", "fixed"] and hy.ending == "bolt" and int(hy.cut) > seven \
				and sr.label == sr0.label and float(hy.cue) < _lead_cue:
			var top_bar := pts[seven] - pts[0]
			var end_depth := top_bar.cross(pts[-1] - pts[0]) / top_bar.length_squared()
			var cut_depth := top_bar.cross(pts[int(hy.cut)] - pts[0]) / top_bar.length_squared()
			var leg_s: float = P.ts[-1] - P.ts[hy.cut]
			if absf(end_depth - 1.0) <= _bow and cut_depth < 1.0 - _bow and leg_s > 0.0:
				var pace_limit: float = _jump * glyph_speed * f.h
				if hy.kind=="along" and total - cum[hy.cut] < pace_limit * leg_s:
					continue
				# The fixed trailing window and the aligned one may
				# straddle the same speed peak by a sample. Never turn
				# a sustained flick into the end of the descending leg.
				var peak := int(hy.cut)
				if hy.kind=="fixed":
					for other: Dictionary in hyps:
						if other.kind=="along" and other.ending=="bolt" and int(other.cut)==peak+1 and float(other.cue)<_lead_cue:
							peak+=1
							break
				var after := peak+1
				if (hy.kind=="along" or peak>int(hy.cut)) and after + 3 < n and cum[after] - cum[peak] >= pace_limit * (P.ts[after] - P.ts[peak]):
					var remaining: float = P.ts[-1] - P.ts[after]
					if remaining >= leg_s * 0.5 and total - cum[after] < pace_limit * remaining \
							and total - cum[seven] < pace_limit * (P.ts[-1] - P.ts[seven]):
						continue
		# On a complete zigzag a final tooth can look like a Bolt or a Raise.
		# Require a complete sign and an unaccelerated last stroke.
		if k0 > f.first_k and best.kind == "burst" and hy.ending in ["raise", "bolt"] and sj < 0 \
				and inner_stops.is_empty() and f.final_hold < _beam_hold and int(best.loops) == 0 and int(lp.loops) == 0 \
				and sr0.label == "claws" and sr.label == "M" and conf0 >= _mixture_floor \
				and corners.size() == 4 and _even_teeth(pts, corners, n - 1):
			var tooth := int(corners[-1].i)
			var duration: float = P.ts[-1] - P.ts[tooth]
			if absi(int(hy.cut) - tooth) <= 2 and duration > 0.0 and total - cum[tooth] < _jump * glyph_speed * f.h * duration:
				# Matched spacing, tempo and four alternating turns make
				# the fifth line part of the sign when the shortened M
				# wins only within the ordinary ambiguity margin.
				if conf0 >= 0.80 and conf0 + _hook_clear >= float(sr.score):
					continue
				# A slight overshoot can lower the whole score. Compare at
				# the mean length of the preceding strokes as well. Keep
				# every sample in the actual Burst and its quality score.
				var target := cum[tooth] + cum[tooth] / float(corners.size())
				var match_at := _index_at(cum, target)
				if target - cum[match_at - 1] < cum[match_at] - target:
					match_at -= 1
				if match_at < n - 1:
					var score := 0.0
					for j in range(maxi(tooth + 3, match_at - 1), mini(n, match_at + 2)):
						# Measure the actual candidate, including the trailing sample
						# when the mean falls between two widely spaced points.
						if total - cum[j] > _bow * (total - cum[tooth]):
							continue
						var even := _search(pts.slice(0, j + 1), syms, opts, strict)
						if even.label == sr0.label:
							score = maxf(score, float(even.score))
					# When both the full stroke and its even-length prefix beat
					# the truncated M, only the latter needs a clear margin.
					var margin := _hook_clear if conf0 > float(sr.score) else 2.0 * _hook_clear
					if score >= maxf(0.90, float(sr.score) + margin):
						continue
		# A last bar or tooth can be straight enough to look like a flick.
		# Keep the stronger complete sign at handwriting speed. Preserve
		# deliberate acceleration and the pause before a charged release.
		if k0 > f.first_k and best.kind == "burst" and hy.ending == "bolt" \
				and inner_stops.is_empty() and sj < 0 and int(best.loops) == 0 and int(lp.loops) == 0 \
				and sr0.label != "" and sr.label != "" and conf0 >= 0.90 and conf0 > float(sr.score) + (0.0 if sr.label == sr0.label else _hook_clear):
			# A fixed cut can split the same long, straight final bar as
			# an adjacent along cut. Keep a real hold or change of sign.
			var same_bar: bool = hy.kind == "fixed" and sr.label == sr0.label and f.final_hold < _beam_hold \
					and corners.size() == 1 and int(corners[0].i) < int(hy.cut) \
					and _bow_of(pts.slice(int(corners[0].i))) <= _bow \
					and hyps.any(func(h: Dictionary) -> bool: return h.kind == "along" and h.ending == "bolt" and absi(int(h.cut) - int(hy.cut)) == 1)
			var written_s: float = P.ts[-1] - P.ts[hy.cut]
			if (hy.kind in ["along", "corner"] or same_bar) and written_s > 0.0 and total - cum[hy.cut] < _jump * glyph_speed * f.h * written_s:
				continue
		# Tracing back along a bar can register a brief stop at its
		# upper end. At ordinary writing speed, keep the stronger
		# complete sign instead of carving a Rune out of its last line.
		if best.kind == "burst" and hy.ending == "rune" and not inner_stops.is_empty() and not corners.is_empty() \
				and sr.label != "" and sr.label == sr0.label and conf0 >= 0.85 and conf0 >= float(sr.score) + _hook_clear:
			var reversal := int(corners[-1].i)
			var elapsed: float = P.ts[-1] - P.ts[reversal]
			if absf(float(corners[-1].turn)) >= 180.0 - _corner and int(hy.cut) + 1 >= reversal \
					and elapsed > 0.0 and total - cum[reversal] < _jump * glyph_speed * f.h * elapsed:
				continue
		# A broad corner window can split the last arc of a coil. Keep the
		# whole reading only when both searches identify the same glyph.
		# A curved tip travels further than its chord. Count only the
		# straight displacement when testing for a departing speed jump.
		if hy["kind"] == "corner" and hy["ending"] == "bolt" \
				and (float(hy["cue"]) < _lead_cue or (P.ts[-1] > P.ts[hy.cut] \
				and pts[-1].distance_to(pts[hy.cut]) < _jump * glyph_speed * f.h * (P.ts[-1] - P.ts[hy.cut]))) \
				and best["kind"] == "burst" and inner_stops.is_empty() and int(best["loops"]) == 0 and int(lp["loops"]) == 0 \
				and sr["label"] != "" and sr["label"] == sr0["label"] and conf0 >= 0.8 \
				and cum[int(hy["cut"])] >= 0.90 * total and _coil_continues(pts, int(hy["cut"]), sr0["feat"]):
			continue
		# The upper and lower bars of a written Z can also be read as
		# a seven followed by a sweep. Require independent acceleration
		# for the sweep when both corners belong to the same zigzag.
		if k0 > f.first_k and best.kind == "burst" and inner_stops.is_empty() and f.final_hold < _beam_hold \
				and int(best.loops) == 0 and int(lp.loops) == 0 and not q._own_labels.has("Z"):
			var joint := int(hy.cut)
			var tail_s: float = P.ts[-1] - P.ts[joint]
			var jump: float = _jump * glyph_speed * f.h * tail_s
			if hy.ending == "wall" and hy.kind in ["corner", "straight"] and sr0.label == "Z" and sr.label == "T" \
					and not q._own_labels.has("T") and conf0 >= 0.80 and sj < 0 and tail_s > 0.0 \
					and total - cum[joint] < jump and _angular_z(pts, _bbox(pts)):
				continue
			# A fast return over a finished Z closes an hourglass in
			# outline only. Keep the user's launch if the prefix wins.
			if hy.ending == "bolt" and hy.kind == "corner" and hy.closes and sr0.label == "hourglass" and sr.label == "Z" \
					and not q._own_labels.has("hourglass") and float(sr.score) > conf0 + _hook_clear \
					and sj >= 0 and absi(sj - joint) <= 2 and tail_s > 0.0 and pts[-1].distance_to(pts[joint]) > jump \
					and _angular_z(mpts, _bbox(mpts)) and _bow_of(pts.slice(joint)) <= _bow:
				need = minf(need, conf0 + _hook_clear)
		# An angular Z has a lower bar at writing speed. A wall needs a
		# separate launch when removing that bar weakens the glyph.
		if k0 > f.first_k and best.kind == "burst" and (hy.kind == "straight" or (hy.kind == "corner" and corners.size() == 2 and int(hy.cut) == int(corners[-1].i))) and hy.ending == "wall" \
				and sj < 0 and inner_stops.is_empty() and f.final_hold < _beam_hold and int(best.loops) == 0 and int(lp.loops) == 0 \
				and sr0.label == "Z" and sr.label != "" and conf0 > float(sr.score) and _angular_z(pts, _bbox(pts)):
			var bar_time: float = P.ts[-1] - P.ts[hy.cut]
			if bar_time > 0.0 and total - cum[hy.cut] < _jump * glyph_speed * f.h * bar_time:
				continue
		# The straight return from a hook can also read as a Rune from its
		# rounded tip. Keep the complete hook when both corners show
		# the same sign and adding its outward leg barely changes the fit.
		if k0 > f.first_k and inner_stops.is_empty() and f.final_hold < _beam_hold \
				and best.kind == "corner" and best.ending == "imbue" and hy.kind == "corner" and hy.ending == "rune" \
				and int(best.loops) == 0 and int(lp.loops) == 0 and not hy.closes \
				and sr.label != "" and sr.label == best.sr.label and float(best.sr.score) >= _mixture_floor \
				and float(sr.score) - float(best.sr.score) < 0.5 * _hook_clear:
			for hook: Dictionary in hyps:
				if hook.ending == "imbue" and hook.cut == best.cut and int(hook.apex) + 1 == int(hy.cut) and not hook.closes \
						and float(hook.cue) >= _lead_cue and float(hook.cue) >= float(hy.cue):
					need = INF
					break
		# A fixed cut down the return can strip the U as a modifier loop.
		# Compare the untrimmed hook prefix before discarding its score.
		if k0 > f.first_k and inner_stops.is_empty() and f.final_hold < _beam_hold and hyps.size() == 2 \
				and best.kind == "fixed" and best.ending == "rune" and int(best.loops) == 1 \
				and hy.kind == "corner" and hy.ending == "imbue" and not hy.closes and int(lp.loops) == 0 \
				and float(hy.cue) >= _lead_cue and int(hy.apex) < int(best.cut) and best.gpts.size() <= int(hy.apex):
			var full_hook := _search(mpts, syms, opts, strict)
			if full_hook.label != "" and full_hook.label == best.sr.label and float(full_hook.score) >= Tuning.f("quality.clean_min") \
					and float(full_hook.score) + _hook_clear >= float(best.sr.score):
				sr = full_hook
				need = minf(need, float(best.sr.score) - _hook_clear)
		# A fixed-length estimate may start on the returning leg of an
		# Imbue. When both cuts read the same complete second sign,
		# prefer the actual hook to a Rune carved out of its return.
		if k0 > f.first_k and hy.kind == "fixed" and hy.ending == "rune" and best.kind == "hook_on" \
				and best.ending == "imbue" and sr.label != "" and sr.label == best.sr.label \
				and int(best.loops) == 0 and int(lp.loops) <= 1 and f.final_hold < _beam_hold \
				and float(best.sr.score) >= _mixture_floor and float(sr.score) - float(best.sr.score) < 0.5 * _hook_clear:
			for hook: Dictionary in hyps:
				if hook.kind == best.kind and hook.cut == best.cut and hook.ending == "imbue" and float(hook.cue) >= _lead_cue \
						and int(hook.apex) > int(best.cut) and int(hook.apex) < int(hy.cut):
					need = INF
					break
		var sc := float(sr["score"]) + bonus
		# every reading this cut came near (its symbol, runner-up, or the closest below the bar): a different symbol
		# from another cut close to the winner makes the reading ambiguous (_glyph)
		if sr["label"] != "":
			_note_alt(alts, sr["label"], sc)
			if String(sr.get("runner_up", "")) != "":
				_note_alt(alts, sr["runner_up"], float(sr["runner_up_score"]) + bonus)
		elif sr.has("near_label"):
			_note_alt(alts, sr["near_label"], float(sr["near_score"]) + bonus)
		if debug:
			dbg.append("%s@%.2f %s cue=%.2f%s %s=%.3f" % [hy["kind"], cum[int(hy["cut"])] / total, hy["ending"], hy["cue"], " closes" if hy["closes"] else "", sr["label"], sr["score"]])
		# A better cut for the same flick can displace the first one.
		# Measure its own margin against Burst, not the cut it replaced.
		if sr["label"] != "" and flick_bar < INF and sr0["label"] != "" and (best["kind"] == "burst" or (best["ending"] == hy["ending"] and float(sr["score"]) >= need)):
			# how far the closest flick is from the bar that parts it from the whole glyph
			var past := float(sr["score"]) - minf(bar, flick_bar)
			if best["kind"] != "burst" or edge == INF or past > edge:
				edge = past
				edge_as = hy["ending"]
		if sr["label"] != "" and float(sr["score"]) >= need:
			if debug:
				last_debug["win_rank"] = tried.size()
			best = {"kind": hy["kind"], "cut": hy["cut"], "score": sc, "sr": sr, "ending": hy["ending"], "p": hy["p"],
				"charge": hy["charge"], "dir": hy["dir"], "gpts": mpts, "loops": lp["loops"], "raw": hy["gpts"], "xloops": hy["xloops"]}
	if debug:
		last_debug["hyps"] = dbg
		last_debug["burst"] = "%s=%.3f %s" % [sr0["label"], conf0, GlyphStructure.describe(sr0.get("feat", PackedFloat32Array()))]
	# the closest reading of another symbol from any cut: its gap to the winner (the winner's own runner-up is _glyph's)
	var win: String = (best["sr"] as Dictionary).get("label", "")
	var alt_sc := -INF
	for lb: String in alts.keys():
		if lb != win and float(alts[lb]) > alt_sc:
			alt_sc = float(alts[lb])
	if win != "" and alt_sc > -INF:
		(best["sr"] as Dictionary)["cut_gap"] = float(best["score"]) - alt_sc
	# the ending's own runner-up, and by how much it lost
	if edge != INF:
		if best["kind"] == "burst":
			best["other"] = edge_as
			best["margin"] = -edge
		elif best["ending"] in FLICKS:
			best["other"] = "burst"
			best["margin"] = edge
	# the winner's loops: kept only when the glyph with them matches clearly worse ("the symbol's own loops don't count")
	if best["kind"] != "burst" and int(best["loops"]) > 0:
		var srr := _search(best["raw"], syms, opts, strict)
		if float(srr["score"]) >= float((best["sr"] as Dictionary)["score"]) - LOOP_KEEP_MARGIN:
			best["sr"] = srr
			best["gpts"] = best["raw"]
			best["loops"] = 0
	return _finish_final(best, f, k0, k1, inner_stops, syms, opts, strict)


## The new Animation glyph is a bar followed by a descending stroke.
## Both stretches must be straight through the elbow. The former T doubles
## back along its bar, so its second stretch fails this check.
func _seven_elbow(pts: PackedVector2Array, cum: PackedFloat32Array) -> int:
	var peak := 0
	for i in range(1, pts.size()):
		if pts[i].x > pts[peak].x:
			peak = i
	if peak < 2 or peak + 2 >= pts.size() or cum[peak] < 0.34 * cum[-1] or cum[peak] > 0.58 * cum[-1]:
		return -1
	var bar := pts[peak] - pts[0]
	var leg := pts[-1] - pts[peak]
	if absf(bar.angle()) > PI / 6.0 or leg.y <= 0.0 or bar.angle_to(leg) < PI * 0.5:
		return -1
	if bar.length() < _straight * cum[peak] or leg.length() < _straight * (cum[-1] - cum[peak]):
		return -1
	if _bow_of(pts.slice(0, peak + 1)) > _bow or _bow_of(pts.slice(peak)) > _bow:
		return -1
	return peak


## A square started partway down one side ends with a short dip to the
## starting dot. Cropping that side at the last corner can match a template
## better than the whole square. Keep a real flick at the join only when the
## missing stretch runs straight into the opening stroke on that same side.
func _square_joins_flick(hyps: Array, pts: PackedVector2Array, cum: PackedFloat32Array, cut: int, apex: int, diag: float) -> bool:
	var join := 0.5 * CLOSED_END_FRAC * diag
	if pts[apex].distance_to(pts[0]) > join:
		return false
	var opening := pts[_index_at(cum, _mark_pre_dir * diag)] - pts[0]
	var closing := pts[0] - pts[cut]
	if opening.normalized().dot(closing.normalized()) < CLOSING_STRAIGHT:
		return false
	for flick: Dictionary in hyps:
		if flick["ending"] == "bolt" and float(flick["cue"]) >= _lead_cue and absf(cum[int(flick["cut"])] - cum[apex]) <= join:
			return true
	return false


## Five straight strokes with four alternating reversals. The last
## stroke must have the same extent as its neighbours.
## The last tooth and a fast ending can meet between samples. A cut at
## the third tooth reads as two bars, a cut at the fourth as Fire.
## Check only the neighbourhood of a complete fifth stroke. Both the
## prefix and the actual ending must stand on their own.
func _refine_teeth(hyps: Array, corners: Array, pts: PackedVector2Array, cum: PackedFloat32Array, rise: int, caster: Vector2, syms: Array, opts: Dictionary, strict: float, tooth_flick: Dictionary = {}) -> void:
	if corners.size() < 4 or hyps.is_empty():
		return
	var edge := int(corners[3].i)
	if edge >= rise:
		return
	var span := cum[edge] / 4.0
	var middle := _index_at(cum, minf(cum[-1], cum[edge] + span))
	if absi(middle - rise) > 6:
		return
	var top := 0.89
	var refined := {}
	for j in range(maxi(edge + 3, middle - 3), mini(pts.size() - 3, middle + 4)):
		if not _even_teeth(pts, corners, j):
			continue
		var sign_pts := pts.slice(0, j + 1)
		var match_g := _search(sign_pts, syms, opts, strict)
		if match_g.label != "claws" or float(match_g.score) <= top:
			continue
		var trials := hyps.duplicate()
		if not tooth_flick.is_empty() and tooth_flick not in trials:
			trials.append(tooth_flick)
		for h: Dictionary in trials:
			if (h.ending not in ["nova", "wall", "imbue"] and h != tooth_flick) or h.stop_cue:
				continue
			var c := {}
			if h.ending == "nova":
				if absi(j - rise) > 6 or not _rings(pts, j) or _curls_on(pts, j):
					continue
			else:
				if absi(j - int(h.cut)) > 3:
					continue
				c = _classify_tail(pts.slice(j), sign_pts, _bbox(sign_pts), caster, {"stop":false})
				if c.get("ending", "") != h.ending:
					continue
				if h.ending == "imbue" and int(c.get("apex",-1)) + j != int(h.apex):
					continue
			top = float(match_g.score)
			refined = h.duplicate()
			refined.cut = j
			refined.gpts = sign_pts
			refined.apex = j + int(c.get("apex",0))
			refined.dir = c.get("dir",h.dir)
			break
	if not refined.is_empty():
		hyps.push_front(refined)


## Require five complete, equally spaced slashes before the comma.
## Two bars and an M have fewer turns. A trailing tick falls short.
func _full_lead_teeth(ink: PackedVector2Array, cum: PackedFloat32Array, total: float, box: Rect2) -> bool:
	var turns := _corners(ink, cum, total)
	if turns.size() != 4 or not _even_teeth(ink, turns, ink.size() - 1):
		return false
	var width := ink[-1].x - ink[0].x
	if width < 0.55 * box.size.y or width > 1.25 * box.size.y:
		return false
	var start := ink[0]
	for i in 5:
		var tip := ink[int(turns[i].i)] if i < 4 else ink[-1]
		var leg := tip - start
		if leg.x < 0.10 * width or leg.x > 0.30 * width:
			return false
		var rise := -leg.y if i % 2 == 0 else leg.y
		if rise < box.size.y * (0.90 if i == 4 else 0.80):
			return false
		start = tip
	return true


func _even_teeth(pts: PackedVector2Array, corners: Array, end: int) -> bool:
	if corners.size() < 4:
		return false
	var start := 0
	var previous := 0.0
	var shortest := INF
	var longest := 0.0
	for i in 5:
		var finish := end
		if i < 4:
			var turn := float(corners[i].turn)
			if absf(turn) < 180.0 - _corner or turn * previous > 0.0:
				return false
			previous = turn
			finish = int(corners[i].i)
		if finish - start < 3 or _bow_of(pts.slice(start, finish + 1)) > _bow:
			return false
		var span := pts[start].distance_to(pts[finish])
		shortest = minf(shortest, span)
		longest = maxf(longest, span)
		start = finish
	return longest <= shortest * (1.0 + 2.0 * _bow)


## The almond closes first, then a much smaller pupil circles the
## same centre. A true Orbit has a single low loop without that pupil.
static func _outline_and_pupil(pts: PackedVector2Array) -> bool:
	if pts.size() < 18:
		return false
	var eye_box := _bbox(pts)
	var span := eye_box.size.length()
	if span <= 0.0 or eye_box.size.y < 0.4 * eye_box.size.x or eye_box.size.y > 0.7 * eye_box.size.x:
		return false
	var centre := eye_box.get_center()
	if pts[0].distance_to(centre) < span * 0.36 or pts[-1].distance_to(centre) > span * 0.18:
		return false
	var join := -1
	var outside := 0.0
	var inside := 0.0
	for i in range(1, pts.size()):
		var radius := pts[i].distance_to(centre) / span
		var angle := (pts[i-1] - centre).angle_to(pts[i] - centre)
		if join < 0:
			outside += angle
			if radius < 0.18:
				join = i
		else:
			if radius < 0.06 or radius > 0.18:
				return false
			inside += angle
	return join >= 8 and join + 7 < pts.size() and outside * inside > 0.0 \
			and absf(absf(rad_to_deg(outside)) - 360.0) < 30.0 and absf(absf(rad_to_deg(inside)) - 360.0) < 30.0 \
			and pts[join].distance_to(pts[-1]) < span * 0.08


## A tight Z can look like a seven until the bottom bar finishes.
## A pupil, conversely, can keep turning straight out into a second
## ring. Only refine at an accelerating exit followed by a full,
## enclosing turn. The normal glyph and ending scorers still apply.
func _written_ring_exit(hyps: Array, pts: PackedVector2Array, cum: PackedFloat32Array, total: float, corners: Array, rise: int, syms: Array, opts: Dictionary, strict: float) -> void:
	if rise < 6 or rise >= pts.size() - 10 or not _has_power("nova"):
		return
	# Several cuts can all look like Nova. A corner at the end of
	# the diagonal can take the entire lower bar into the sweep,
	# exceeding the allowed overlap. Test the actual departing bend
	# when a second cut lies just one sample out on that ring.
	var rim: bool = hyps.size() > 1 and corners.size() >= 3 and int(hyps[0].cut) == int(corners[2].i) + 1 \
			and absi(rise - int(corners[2].i)) <= 3 and float(corners[0].turn) * float(corners[1].turn) < 0.0 \
			and hyps.all(func(h: Dictionary) -> bool: return h.kind == "nova" and h.ending == "nova") \
			and hyps.any(func(h: Dictionary) -> bool: return h.cut == int(corners[1].i) and not _rings(pts, h.cut))
	# A speed window can start on the final straight, before the
	# sampled corner. The earlier candidate can still end within
	# the diagonal, before the second turn. Recheck the whole stroke
	# only across a measured acceleration and one search interval.
	var departing := false
	if not rim and hyps.size() == 2 and corners.size() >= 3 \
			and hyps.all(func(h: Dictionary) -> bool: return h.kind == "nova" and h.ending == "nova"):
		var knee := int(corners[1].i)
		var end_bar := int(corners[2].i)
		var early := int(hyps[1].cut)
		var edge := int(hyps[0].cut)
		var span := total * float(_nova_deep[2])
		departing = edge + 1 == end_bar and end_bar <= pts.size() - 10 and early < knee and knee < rise and rise < edge \
				and cum[knee] - cum[early] <= span and cum[end_bar] - cum[edge - 1] <= span \
				and float(corners[0].turn) * float(corners[1].turn) < 0.0 \
				and cum[edge] - cum[edge-1] > _jump * (cum[edge-1] - cum[edge-2]) \
				and _angular_z(hyps[0].gpts, _bbox(hyps[0].gpts)) and _rings(pts,edge) and not _rings(pts,early)
		rim = rim or departing
	var bars: bool = rim or (hyps.size() == 1 and hyps[0].kind == "nova" and hyps[0].ending == "nova" \
			and corners.size() >= 3 and int(hyps[0].cut) < int(corners[1].i) and absi(rise - int(corners[2].i)) <= 1)
	if not bars and (not hyps.is_empty() or "eye" not in syms):
		return
	var start := int(corners[2].i) if departing else rise
	for join in range(start, pts.size() - 9):
		if cum[join] - cum[start] > total * float(_nova_deep[2]):
			break
		if not departing and cum[join+1] - cum[join] <= _jump * (cum[join] - cum[join-1]):
			continue
		var core := pts.slice(0, join + 1)
		var box := _bbox(core)
		if bars:
			if join != int(corners[2].i) or not _angular_z(core, box):
				continue
		elif not _outline_and_pupil(core):
			continue
		var tail := pts.slice(join)
		if not _rings(pts, join) or not _clears(tail, box) or _final_loop(tail, NOVA_FINAL_LOOP_DEG) < 0:
			continue
		var read := _search(core, syms, opts, strict)
		if read.label != ("Z" if bars else "eye") or q._own_labels.has(read.label):
			continue
		if rim:
			var prior_rim := _search(hyps[0].gpts, syms, opts, strict)
			if prior_rim.label != read.label or float(read.score) < maxf(0.88, float(prior_rim.score) + _nova_deep_gain):
				continue
			# Retain every competing ring that independently encloses
			# its glyph within the existing size and sweep limits.
			for k in range(hyps.size() - 1, 0, -1):
				if not _rings(pts, int(hyps[k].cut)):
					hyps.remove_at(k)
		if float(read.score) < 0.88:
			# The sampled corner may already bend into the ring. Keep the
			# full cut and its own score. Require a clear inner sign there
			# and agreement on both samples approaching the turn, with a
			# complete Z reading stronger than the clipped prefix.
			var floor_score := Tuning.f("quality.perfect_min_ranked") if opts.get("ranked", false) else Tuning.f("quality.perfect_min")
			if not bars or float(read.score) < maxf(floor_score, _nova_deep_floor) or float(read.score) - float(read.runner_up_score) < _ambiguity:
				continue
			var clipped := _search(hyps[0].gpts, syms, opts, strict)
			var strongest := 0.0
			for k in range(join - 2, join):
				var bar := pts.slice(0, k + 1)
				var prior := _search(bar, syms, opts, strict)
				if not _angular_z(bar, _bbox(bar)) or prior.label != read.label or float(prior.score) < _nova_deep_floor \
						or float(prior.score) - float(prior.runner_up_score) < _ambiguity:
					return
				strongest = maxf(strongest, float(prior.score))
			if strongest < 0.88 or strongest <= float(clipped.score):
				continue
		if bars:
			hyps[0].cut = join
			hyps[0].apex = join
			hyps[0].gpts = core
		else:
			hyps.append({"kind":"nova", "cut":join, "ending":"nova", "p":1.0, "cue":1.0, "charge":0.0,
				"dir":Vector2.ZERO, "gpts":core, "closes":false, "xloops":0, "apex":join, "stop_cue":false, "tail_need":INF})
		return


## A fixed Rune cut can begin beyond the tip of an already detected
## fast hook. Counting its two reversals as a loop would discard the
## exact same ink as the hook, despite the return still being open.
func _open_return(hyps: Array, pts: PackedVector2Array, times: PackedFloat32Array, corners: Array, jump: int, pace: float) -> void:
	if hyps.size() < 2 or corners.size() < 2 or pace <= 0.0:
		return
	var start := int(corners[-2].i)
	var tip := int(corners[-1].i)
	if start < 6 or tip < start + 3 or tip >= pts.size() - 3 or absi(tip - jump) > 1 \
			or minf(absf(float(corners[-1].turn)), absf(float(corners[-2].turn))) < _imbue_turn:
		return
	var hooks := hyps.filter(func(h: Dictionary) -> bool: return h.kind == "loop" and h.ending == "imbue" and not h.closes \
			and h.cut == start - 1 and absi(h.apex - tip) <= 1 and float(h.cue) >= _lead_cue)
	if hooks.size() != 1 or not hyps.all(func(h: Dictionary) -> bool: return h == hooks[0] or (h.ending == "rune" and not h.stop_cue and h.cut in [tip, tip + 1])):
		return
	var fixed := hyps.filter(func(h: Dictionary) -> bool: return h.kind == "fixed" and h.cut == tip + 1)
	if fixed.size() != 1:
		return
	var cut: PackedVector2Array = fixed[0].gpts
	var trim := _strip_loops(cut, _bbox(cut).size.length())
	var outward := pts[tip] - pts[start]
	var back := pts[-1] - pts[tip]
	if trim.loops == 1 and trim.pts == hooks[0].gpts and pts[tip+1].distance_to(pts[start]) > 0.5 * outward.length() \
			and absf(rad_to_deg(outward.angle_to(back))) > 180.0 - _corner \
			and outward.length() >= _jump * pace * (times[tip] - times[start]) and back.length() >= _jump * pace * (times[-1] - times[tip]):
		hyps.assign(hooks)


## A closed figure can run into a much wider circle at its notch.
## The final tangent is not an independent throw if it never departs
## from the moving rim. Require a speed break at the inner return and
## the same closed reading at both samples straddling that break.
func _enclosing_rim(path: Dictionary, corners: Array, rise: int, flick: int, syms: Array, opts: Dictionary, strict: float) -> Dictionary:
	var pts: PackedVector2Array = path.pts
	var cum: PackedFloat32Array = path.cum
	var ts: PackedFloat32Array = path.ts
	var total: float = path.len
	if flick < 4 or flick + 1 >= pts.size() or cum[flick] < 0.90 * total or corners.size() < 3 or int(corners[2].i) >= rise:
		return {}
	var direction := signf(float(corners[0].turn))
	if not corners.slice(0, 3).all(func(c: Dictionary) -> bool: return direction * float(c.turn) >= 90.0):
		return {}
	var step := pts[flick] - pts[flick - 1]
	if absf(rad_to_deg(step.angle_to(pts[flick + 1] - pts[flick]))) >= _corner \
			or ts[flick] <= ts[flick - 3] or ts[-1] <= ts[flick] \
			or (total - cum[flick]) * (ts[flick] - ts[flick - 3]) >= _jump * (cum[flick] - cum[flick - 3]) * (ts[-1] - ts[flick]):
		return {}
	var span := total * float(_nova_deep[2])
	for k in range(rise, pts.size() - 10):
		if cum[k] - cum[rise] > span:
			break
		var gap := pts[k].distance_to(pts[0])
		if gap >= pts[k-1].distance_to(pts[0]) or gap >= pts[k+1].distance_to(pts[0]) \
				or cum[k+2] - cum[k+1] < _jump * (cum[k+1] - cum[k]):
			continue
		var inner := pts.slice(0, k+1)
		var box := _bbox(inner)
		# Allow at most half the shorter sampling interval at closure.
		if gap > CLOSED_END_FRAC * box.size.length() + 0.5 * minf(cum[k] - cum[k-1], cum[k+1] - cum[k]) \
				or not _rings(pts, k) or not _clears(pts.slice(k), box) or _final_loop(pts.slice(k), NOVA_FINAL_LOOP_DEG) < 0:
			continue
		if not _nova_cut(pts, cum, total).any(func(j: int) -> bool: return j > k and cum[j] - cum[k] <= 2.0 * span):
			continue
		var reading := {}
		for cut: int in [k, k+1]:
			var core := pts.slice(0, cut+1)
			if not _rings(pts, cut) or not _clears(pts.slice(cut), _bbox(core)):
				return {}
			var glyph := _search(core, syms, opts, strict)
			var full := q.recognize_cloud(glyph.base_cloud, {"labels":syms, "strictness":strict, "penalty":glyph.penalty, "exhaustive":true})
			if full.label == "" or not GlyphBank.is_closed(full.label) or q._own_labels.has(full.label) \
					or float(full.score) < Tuning.f("quality.clean_min") or (not reading.is_empty() and reading.label != full.label):
				return {}
			glyph.merge(full, true)
			reading = glyph
		return {"kind":"nova","cut":k+1,"ending":"nova","p":1.0,"cue":1.0,"charge":0.0,"dir":Vector2.ZERO,
			"gpts":pts.slice(0, k+2),"closes":false,"xloops":0,"apex":k+1,"stop_cue":false,"tail_need":INF,"rim_read":reading}
	return {}


## A broad turn window can land on the ring, missing the tip where the
## pen reversed out of an open sign. Require two strong opposing bends
## inside it, a local reversal, and a separate enclosing round ending.
## This only adds a sample to the loop search. It still has to outscore
## the other readings with the usual gain and allowed templates.
func _ring_reversal(pts: PackedVector2Array, corners: Array) -> int:
	for i in range(2, corners.size()):
		var bend := float(corners[i].turn)
		var a := float(corners[i-2].turn)
		var b := float(corners[i-1].turn)
		if absf(bend)<180.0-_corner or a*b>=0.0 or b*bend>=0.0 or minf(absf(a),absf(b))<90.0:
			continue
		var pivot := int(corners[i].i)
		if pivot<8 or pivot>pts.size()-12:
			continue
		var k := -1
		var strongest := 0.0
		# The wire samples are interpolated over a velocity window.
		# The broad corner can be a full window later than its tip.
		for j in range(pivot - 3, pivot + 4):
			var turn := rad_to_deg((pts[j]-pts[j-2]).angle_to(pts[j+2]-pts[j]))
			if turn*bend>0.0 and absf(turn)>strongest:
				strongest = absf(turn)
				k = j
		if strongest<180.0-_corner or _curls_on(pts,k) or not _rings(pts,k):
			continue
		var tail := pts.slice(k)
		if _clears(tail,_bbox(pts.slice(0,k+1))) and _final_loop(tail,NOVA_FINAL_LOOP_DEG)>=0:
			return k
	return -1


## The forms that end in a loop (Nova, Tether, Orbit), where no cut found the loop's start or one found it in the wrong
## place (docs/tech/glyph_reading.md A9). The way out from the glyph to the loop is part of neither, so the loop cannot say
## where it begins: the glyph decides. Each cut along the stroke whose tail has the form's shape is read, and the best glyph
## stands if it reads ending.nova_deep_gain better than the whole line and than every other cut.
func _ring_pass(hyps: Array, pts: PackedVector2Array, cum: PackedFloat32Array, total: float, syms: Array, opts: Dictionary, strict: float, corners: Array = [], rise: int = -1) -> void:
	var n := pts.size()
	var best := {}
	var top := -INF
	var read := ""
	var last := -1
	var u := float(_nova_deep[0])
	var turn_cut := _ring_reversal(pts, corners) if _has_power("nova") else -1
	# A sampled reversal can include one more short step before
	# the hand accelerates into the ring. Also score that endpoint
	# when the separate speed and corner cuts agree.
	var exit_cut := -1
	if turn_cut >= 0 and turn_cut < n - 10 and cum[turn_cut + 2] - cum[turn_cut + 1] > _jump * (cum[turn_cut + 1] - cum[turn_cut]) \
			and hyps.any(func(h: Dictionary) -> bool: return h.kind == "nova" and int(h.get("speed_cut", -1)) == turn_cut):
		var edge := turn_cut + 1
		var tail := pts.slice(edge)
		if _rings(pts, edge) and not _curls_on(pts, edge) and _clears(tail, _bbox(pts.slice(0, edge + 1))) \
				and _final_loop(tail, NOVA_FINAL_LOOP_DEG) >= 0:
			exit_cut = edge
	# A ring can enclose both a three-stroke prefix and the complete
	# zigzag. Score the last corner too when the pen accelerates there.
	var teeth := -1
	if rise >= 6 and corners.size() >= 5 and _has_power("nova") and hyps.any(func(h: Dictionary) -> bool: return h.kind == "nova"):
		var join := int(corners[4].i)
		if absi(join - rise) <= 3 and join <= n - 10 and _even_teeth(pts, corners, join) \
				and _rings(pts, join) and not _curls_on(pts, join) and _clears(pts.slice(join), _bbox(pts.slice(0, join + 1))):
			teeth = join
	while teeth >= 0 or turn_cut >= 0 or u <= float(_nova_deep[1]) + 1e-6:
		var k := turn_cut
		if teeth >= 0:
			k = teeth
			teeth = -1
		elif k >= 0:
			turn_cut = exit_cut
			exit_cut = -1
		else:
			k = _index_at(cum, u * total)
			u += float(_nova_deep[2])
		if k < 6 or k > n - 10 or k == last:
			continue
		last = k
		var glyph := pts.slice(0, k + 1)
		var form := _loop_form(pts, k, glyph)
		# A closed figure can return to its starting dot just as the
		# hand turns out into a larger ring. The sweep from the dot
		# can include that turn. Check the next sample only while
		# the figure is still closed and the ring contains it.
		var leaving := false
		if form.is_empty() and _has_power("nova") and k < n - 10:
			var gap := pts[k].distance_to(pts[0])
			if gap < 0.5 * CLOSED_END_FRAC * _bbox(glyph).size.length() \
					and pts[k - 1].distance_to(pts[0]) >= gap and pts[k + 1].distance_to(pts[0]) > gap \
					and pts[k + 1].distance_to(pts[0]) < CLOSED_END_FRAC * _bbox(glyph).size.length() \
					and _rings(pts, k + 1) and not _curls_on(pts, k + 1):
				leaving = true
				k += 1
				glyph = pts.slice(0, k + 1)
				form = {"ending": "nova", "dir": Vector2.ZERO}
		if form.is_empty():
			continue
		var sr := _search(glyph, syms, opts, strict)
		if leaving and (sr.label == "" or not GlyphBank.is_closed(sr.label)):
			continue
		if sr["label"] != "" and float(sr["score"]) > top:
			top = float(sr["score"])
			read = sr["label"]
			best = {"kind": "nova", "cut": k, "ending": form["ending"], "p": 1.0, "cue": 1.0, "charge": 0.0, "dir": form["dir"],
				"gpts": glyph, "closes": false, "xloops": int(form.get("loops", 0)), "apex": k, "stop_cue": false, "tail_need": INF}
	# A sparse sample can put the next grid cut out on the ring itself.
	# An independent loop reading lets us try the preceding actual corner.
	var open_cut := _open_ring_join(hyps, corners, pts) if _has_power("nova") else -1
	# A short tangent at the rim can be the only remaining Bolt.
	# The measured speed break at crossed bars supplies a separate
	# join. Require a sharp exit and a complete, enclosing outer turn.
	var tangent := false
	if open_cut < 0 and rise >= 6 and rise < n - 10 and hyps.size() == 1 and _has_power("nova") \
			and hyps[0].kind == "straight" and hyps[0].ending == "bolt" and total - cum[int(hyps[0].cut)] <= 2.0 * total * float(_nova_deep[2]) \
			and absf(_turn_at(corners, rise)) >= 90.0 and _crossed_bars(corners, pts, rise) and _rings(pts, rise) \
			and _clears(pts.slice(rise), _bbox(pts.slice(0, rise + 1))) and _final_loop(pts.slice(rise), NOVA_FINAL_LOOP_DEG) >= 0:
		open_cut = rise
		tangent = true
	# The rim can supply a short tangent at the last corner. An
	# independently measured ring and a real crossing locate the
	# exit at the speed break, before that outer corner.
	if open_cut < 0 and rise >= 6 and rise < n - 10 and _has_power("nova"):
		var span := total * float(_nova_deep[2])
		if hyps.any(func(h: Dictionary) -> bool: return h.kind == "nova" and absi(int(h.cut) - rise) <= 2) \
				and hyps.all(func(h: Dictionary) -> bool: return h.kind == "nova" or (h.kind == "corner" and h.ending == "bolt" and total - cum[int(h.cut)] <= 2.0 * span)) \
				and _crossed_bars(corners, pts, rise) and _rings(pts, rise) and _clears(pts.slice(rise), _bbox(pts.slice(0, rise + 1))) \
				and _final_loop(pts.slice(rise), NOVA_FINAL_LOOP_DEG) >= 0:
			var bars := _search(pts.slice(0, rise + 1), syms, opts, strict)
			if bars.label == "X" and float(bars.score) >= 0.90:
				open_cut = rise
		# A crossed outline may finish just before the roundness
		# window. Confirm the exit at the measured acceleration if
		# only the final tangent of that ring also suggests a Bolt.
		# Keep the tangent for the normal gain and ambiguity tests.
		elif hyps.size() == 2 and top >= 0.90 and int(best.cut) == rise and not corners.is_empty() \
				and hyps.any(func(h: Dictionary) -> bool: return h.kind == "nova" and h.ending == "nova" and int(h.get("speed_cut", -1)) == rise \
					and h.cut > rise and cum[h.cut] - cum[rise] <= 2.0 * span) \
				and hyps.any(func(h: Dictionary) -> bool: return h.kind == "corner" and h.ending == "bolt" and h.cut == corners[-1].i \
					and total - cum[h.cut] <= 2.0 * span) \
				and cum[rise+1] - cum[rise] >= _jump * (cum[rise] - cum[rise-1]) and _crossed_bars(corners, pts, rise) \
				and _rings(pts, rise) and _clears(pts.slice(rise), _bbox(pts.slice(0, rise+1))) \
				and _final_loop(pts.slice(rise), NOVA_FINAL_LOOP_DEG) >= 0 and not q._own_labels.has(read):
			var previous := _search(pts.slice(0, rise), syms, opts, strict)
			if previous.label == read and float(previous.score) >= 0.90 and float(previous.score) - float(previous.runner_up_score) >= _ambiguity:
				open_cut = rise
		# Three same-way reversals can flow into the ring without
		# a fourth corner. Search only the accelerating exit, within
		# one grid interval of the detected break.
		elif hyps.is_empty() and corners.size() >= 3 and int(corners[2].i) < rise:
			var sign_turn := signf(float(corners[0].turn))
			if corners.slice(0, 3).all(func(c: Dictionary) -> bool: return float(c.turn) * sign_turn >= 150.0):
				var strongest := 0.90
				for join in range(rise, n - 9):
					if cum[join] - cum[rise] > span:
						break
					if cum[join + 1] - cum[join] < _jump * (cum[rise] - cum[rise - 1]):
						continue
					var inside := pts.slice(0, join + 1)
					var outer := pts.slice(join)
					if not _rings(pts, join) or not _clears(outer, _bbox(inside)) or _final_loop(outer, NOVA_FINAL_LOOP_DEG) < 0:
						continue
					var loops := _search(inside, syms, opts, strict)
					if loops.label == "three_loops" and float(loops.score) >= strongest:
						open_cut = join
						strongest = float(loops.score)
	if open_cut >= 0:
		var outline := pts.slice(0, open_cut + 1)
		var inner := _search(outline, syms, opts, strict)
		if inner.label != "" and not GlyphBank.is_closed(inner.label) and float(inner.score) >= (maxf(top, 0.85) if tangent else top):
			top = float(inner.score)
			read = inner.label
			best = {"kind": "nova", "cut": open_cut, "ending": "nova", "p": 1.0, "cue": 1.0, "charge": 0.0,
				"dir": Vector2.ZERO, "gpts": outline, "closes": false, "xloops": 0, "apex": open_cut, "stop_cue": false, "tail_need": INF}
		else:
			open_cut = -1
	if best.is_empty() or top < _nova_deep_floor:
		return
	if int(best["cut"]) != open_cut and best["ending"] != "orbit" and _curls_on(pts, int(best["cut"])) \
			and not (best.ending == "nova" and top >= 0.88 and not GlyphBank.is_closed(read) and (\
				_fast_arch_exit(hyps, pts, cum, total, int(best.cut)) or _crossed_ring_exit(hyps, corners, pts, cum, total, int(best.cut)) \
				or (read == "three_loops" and top >= 0.90 and _loop_train_exit(hyps, corners, pts, int(best.cut))))):
		# An outer tangent may end with a short decelerating straight.
		# Keep that flick in the normal competition only if a closed
		# inner sign and a separate rim are both independently clear.
		var tangent_tip: bool = rise >= 8 and hyps.size() == 1 and hyps[0].kind == "straight" and hyps[0].ending == "bolt" \
				and cum[int(hyps[0].cut)] >= 0.90 * total and corners.size() >= 2 \
				and int(corners[0].i) < rise and int(corners[1].i) == int(best.cut) and rise < int(best.cut)
		# The last corner of an enclosing circle can also suggest
		# a short Bolt. Keep it in competition if a tightly closed
		# inner outline has a distinct, accelerating exit.
		var rim_corner: bool = rise >= 8 and hyps.size() == 1 and hyps[0].kind == "corner" and hyps[0].ending == "bolt" \
				and cum[int(hyps[0].cut)] >= 0.90 * total and GlyphBank.is_closed(read) and not q._own_labels.has(read)
		if best["ending"] != "nova" or (not tangent_tip and not rim_corner and hyps.any(func(h: Dictionary) -> bool: return h.kind != "nova")):
			return
		if GlyphBank.is_closed(read):
			var join := _closed_ring_join(pts, cum, total, int(best["cut"]))
			if join < 0:
				return
			var prefix := pts.slice(0, join + 1)
			var exact := _search(prefix, syms, opts, strict)
			if exact["label"] != read or float(exact["score"]) < _nova_deep_floor:
				return
			if rim_corner:
				var tip := int(hyps[0].cut)
				var rim_span := total * float(_nova_deep[2])
				# The speed break precedes closure and the independent
				# circular cut follows it, each within one search step.
				if join <= rise or cum[join] - cum[rise] > rim_span or join + 3 >= tip \
						or pts[join].distance_to(pts[0]) >= 0.5 * CLOSED_END_FRAC * _bbox(prefix).size.length() \
						or cum[join+3] - cum[join] < _jump * (cum[join] - cum[join-3]) \
						or (total - cum[tip]) * 3.0 >= _jump * (cum[tip] - cum[tip-3]) * (n - 1 - tip) \
						or _final_loop(pts.slice(join), NOVA_FINAL_LOOP_DEG) < 0 \
						or not _nova_cut(pts, cum, total).any(func(k: int) -> bool: return k > join and cum[k] - cum[join] <= rim_span):
					return
				for sample: int in [join-1, join, join+1]:
					var adjacent_core := pts.slice(0, sample+1)
					if not _rings(pts, sample) or not _clears(pts.slice(sample), _bbox(adjacent_core)):
						return
					var sign_read: Dictionary = exact if sample == join else _search(adjacent_core, syms, opts, strict)
					if sign_read.label != read or float(sign_read.score) < 0.90 or float(sign_read.score)-float(sign_read.runner_up_score) < _ambiguity:
						return
			if tangent_tip:
				var corner := int(best.cut)
				var flick := int(hyps[0].cut)
				if join <= rise or join >= corner or q._own_labels.has(read) or flick <= corner \
						or cum[corner+1] - cum[corner] <= _jump * (cum[corner] - cum[corner-1]) \
						or cum[flick+1] - cum[flick] >= cum[flick] - cum[flick-1] \
						or pts[join].distance_to(pts[0]) >= maxf(cum[join+1] - cum[join], cum[join] - cum[join-1]) \
						or _final_loop(pts.slice(join), NOVA_FINAL_LOOP_DEG) < 0 or not _rings(pts,join+1):
					return
				var adjacent := _search(pts.slice(0,join+2),syms,opts,strict)
				if adjacent.label != read or minf(float(exact.score),float(adjacent.score)) < 0.94 \
						or minf(float(exact.score)-float(exact.runner_up_score),float(adjacent.score)-float(adjacent.runner_up_score)) < _ambiguity:
					return
			best["cut"] = join
			best["apex"] = join
			best["gpts"] = prefix
			top = float(exact["score"])
		elif not hyps.is_empty() or top < 0.88:
			return
		elif not _arch_in_ring(pts, cum, total, int(best.cut)):
			# A fast exit can put the grid point on the outer circle.
			# Look back within one grid step. Both independent loop
			# checks and the identity of the inner sign must still agree.
			var refined := false
			for k in range(int(best.cut) - 1, 5, -1):
				if cum[int(best.cut)] - cum[k] > total * float(_nova_deep[2]):
					break
				if not _arch_in_ring(pts, cum, total, k):
					continue
				var prefix := pts.slice(0, k + 1)
				var form := _loop_form(pts, k, prefix)
				if form.get("ending", "") != "nova":
					continue
				var arc := _search(prefix, syms, opts, strict)
				if arc.label != read or float(arc.score) < maxf(0.88, top - _nova_deep_gain):
					continue
				best.cut = k
				best.apex = k
				best.gpts = prefix
				best.dir = form.dir
				best.xloops = int(form.get("loops", 0))
				top = float(arc.score)
				refined = true
				break
			if not refined:
				return
	var whole := _search(pts, syms, opts, strict)
	# (small loops at the end of a whole glyph are its modifier, not a lasso's)
	var bare := _strip_loops(pts, _bbox(pts).size.length())
	if int(bare["loops"]) > 0:
		var sr := _search(bare["pts"], syms, opts, strict)
		if float(sr["score"]) > float(whole["score"]):
			whole = sr
	# a glyph's own last line with a small loop at its tip has a lasso's shape, and the glyph may read without that line
	var gain := _nova_deep_gain
	if best["ending"] == "tether" and whole["label"] == read:
		gain = maxf(gain, _teth_deep_gain)
	var bar := float(whole["score"])
	for o: Dictionary in hyps:
		bar = maxf(bar, float(_search(o["gpts"], syms, opts, strict)["score"]))
	if top < maxf(bar + _nova_deep_gain, float(whole["score"]) + gain):
		return
	hyps.assign(hyps.filter(func(o: Dictionary) -> bool: return not o["ending"] in ["nova", "tether", "orbit"]))
	hyps.append(best)


## The last lobe can run straight into a wider circle. That looks
## like a continuing spiral, except for the six alternating reversals.
## Keep any competing non-ring ending and require a separate outer loop.
func _loop_train_exit(hyps: Array, corners: Array, pts: PackedVector2Array, k: int) -> bool:
	if hyps.is_empty() or not hyps.all(func(h: Dictionary) -> bool: return h.kind == "nova" and int(h.cut) < k):
		return false
	var prev := 0.0
	var turns := 0
	for c: Dictionary in corners:
		if int(c.i) >= k:
			break
		var bend := float(c.turn)
		if absf(bend) < 90.0:
			continue
		if bend * prev > 0.0 or absf(bend) < 120.0:
			return false
		prev = bend
		turns += 1
	var rim := pts.slice(k)
	return turns == 6 and _rings(pts, k) and _clears(rim, _bbox(pts.slice(0, k + 1))) \
		and _final_loop(rim, NOVA_FINAL_LOOP_DEG) >= 0


## A crossed, three-stroke sign can turn in the same direction as its
## surrounding ring. Require two sharp elbows and three straight runs
## whose first and last actually intersect. A spiral has no such bars.
## Only refine an existing enclosing Nova, never discard a competing
## flick or bypass the normal score and margin comparisons.
func _crossed_ring_exit(hyps: Array, corners: Array, pts: PackedVector2Array, cum: PackedFloat32Array, total: float, k: int) -> bool:
	var span := total * float(_nova_deep[2])
	var outer := false
	for h: Dictionary in hyps:
		if h.kind == "nova" and h.has("speed_cut") and absf(cum[int(h.cut)] - cum[k]) <= 2.0 * span:
			outer = true
		elif h.kind != "straight" or h.ending != "bolt" or total - cum[int(h.cut)] > 2.0 * span:
			return false
	if not outer or not _clears(pts.slice(k), _bbox(pts.slice(0, k + 1))):
		return false
	return _crossed_bars(corners, pts, k)


func _crossed_bars(corners: Array, pts: PackedVector2Array, k: int) -> bool:
	var bends: Array[int] = []
	for c: Dictionary in corners:
		if int(c.i) >= k:
			break
		if absf(float(c.turn)) >= 90.0:
			bends.append(int(c.i))
	if bends.size() != 2:
		return false
	var a := bends[0]
	var b := bends[1]
	if a < 3 or b < a + 3 or k < b + 3:
		return false
	return _bow_of(pts.slice(0, a + 1)) <= _bow and _bow_of(pts.slice(a, b + 1)) <= _bow \
		and _bow_of(pts.slice(b, k + 1)) <= _bow and Geometry2D.segment_intersects_segment(pts[0], pts[a], pts[b], pts[k]) != null


## A short section at the rim can resemble a final flick. Only look
## beyond it when the speed jump leads into a ring at the open arch,
## and the independent outer loop starts at most two grid steps later.
func _fast_arch_exit(hyps: Array, pts: PackedVector2Array, cum: PackedFloat32Array, total: float, k: int) -> bool:
	var span := total * float(_nova_deep[2])
	var rise := -1
	for h: Dictionary in hyps:
		var cut := int(h.cut)
		if h.kind == "nova" and cut >= k and cum[cut] - cum[k] <= 2.0 * span:
			rise = int(h.get("speed_cut", -1))
		elif h.kind != "straight" or total - cum[cut] > 2.0 * span:
			return false
	return rise >= 6 and rise <= k and cum[k] - cum[rise] <= span and _rings(pts, rise) and _hollow_arch(pts, k)


## A broad arc can flow straight into an enclosing circle. Require
## an independent ring estimate near the join, with both ends far from
## the centre, a hollow interior and less than one turn in the sign.
func _arch_in_ring(pts: PackedVector2Array, cum: PackedFloat32Array, total: float, k: int) -> bool:
	if not _hollow_arch(pts, k):
		return false
	for join: int in _nova_cut(pts, cum, total):
		if absf(cum[join] - cum[k]) <= total * float(_nova_deep[2]):
			return true
	return false


func _hollow_arch(pts: PackedVector2Array, k: int) -> bool:
	var box := _bbox(pts.slice(0, k + 1))
	var c := box.get_center()
	var half := box.size.length() * 0.5
	if minf(pts[0].distance_to(c), pts[k].distance_to(c)) < _nova_deep_near * half or pts[0].distance_to(pts[k]) < _nova_deep_near * half:
		return false
	var turn := 0.0
	for i in range(1, k + 1):
		if pts[i].distance_to(c) < 0.5 * half:
			return false
		turn += (pts[i - 1] - c).angle_to(pts[i] - c)
	return absf(turn) >= PI and absf(turn) < TAU and _clears(pts.slice(k), box)


## An open arch can meet its surrounding ring while turning the same
## way. Both ends are on the perimeter and the inner arc does not make
## a complete revolution. A spiral starts or ends inside, or winds on.
## Only refine a loop already found by the independent roundness pass.
func _open_ring_join(hyps: Array, corners: Array, pts: PackedVector2Array) -> int:
	for ring: Dictionary in hyps:
		if ring.kind != "nova":
			continue
		var k := -1
		for c: Dictionary in corners:
			if int(c.i) >= int(ring.cut):
				break
			k = int(c.i)
		if k < 6 or k > pts.size() - 10 or not _curls_on(pts, k):
			continue
		var box := _bbox(pts.slice(0, k + 1))
		var centre := box.get_center()
		var radius := box.size.length() * 0.5
		if minf(pts[0].distance_to(centre), pts[k].distance_to(centre)) < NOVA_CLEARANCE * radius:
			# A fast departure can place the windowed corner one sample
			# out on the ring. Revisit only an actual bend at the preceding
			# sample, with a speed jump that took the pen clear of the arch.
			if k <= 6:
				continue
			var leg := pts[k - 1] - pts[k - 2]
			var exit_step := pts[k] - pts[k - 1]
			if leg.length_squared() <= 1e-6 or exit_step.length() < _jump * leg.length() or absf(rad_to_deg(leg.angle_to(exit_step))) < _corner:
				continue
			k -= 1
			box = _bbox(pts.slice(0, k + 1))
			centre = box.get_center()
			radius = box.size.length() * 0.5
			if pts[k + 1].distance_to(centre) <= radius or not _curls_on(pts, k):
				continue
			if minf(pts[0].distance_to(centre), pts[k].distance_to(centre)) < NOVA_CLEARANCE * radius:
				continue
		if pts[0].distance_to(pts[k]) < radius:
			continue
		var turn := 0.0
		for i in range(1, k + 1):
			turn += (pts[i - 1] - centre).angle_to(pts[i] - centre)
		if absf(turn) < TAU and _rings(pts, k) and _clears(pts.slice(k), box):
			return k
	return -1


## Refine a coarse ring split by at most one search step. A continuous
## spiral winds past its start without returning to it. An inward spiral
## can come close, but cannot put a larger, round ring outside the glyph.
func _closed_ring_join(pts: PackedVector2Array, cum: PackedFloat32Array, total: float, cut: int) -> int:
	var span := total * float(_nova_deep[2])
	var gap := INF
	var k := -1
	for j in range(6, pts.size() - 9):
		if absf(cum[j] - cum[cut]) > span:
			continue
		var d := pts[j].distance_to(pts[0])
		if d < gap:
			gap = d
			k = j
	if k < 0 or pts[k - 1].distance_to(pts[0]) < gap or pts[k + 1].distance_to(pts[0]) < gap:
		return -1
	var box := _bbox(pts.slice(0, k + 1))
	if gap >= CLOSED_END_FRAC * box.size.length() or not _rings(pts, k) or not _clears(pts.slice(k), box):
		return -1
	# A corner or speed cue can already have consumed the first pass's
	# exact sample index. Still require its independent roundness test.
	return k if not _nova_cut(pts, cum, total).is_empty() else -1


## The form with a loop that the stroke from `cut` on has the shape of, whatever marks its start, or {}.
func _loop_form(pts: PackedVector2Array, cut: int, glyph: PackedVector2Array) -> Dictionary:
	if _has_power("nova") and _rings(pts, cut):
		return {"ending": "nova", "dir": Vector2.ZERO}
	var tail := pts.slice(cut)
	var box := _bbox(glyph)
	if _has_power("orbit"):
		var orb := _orbit_of(tail, glyph, box)
		if not orb.is_empty():
			return orb
	return _tether_of(tail, glyph, box.size.length(), {}, true) if _has_power("tether") else {}


## A sparse outer ring may close in position before its tangent turns
## fully. The speed break can sit just outside the last clear exit.
## Require a reversal in the sign and three consistent readings inside
## the rim. Leave the complete stroke in the normal competition.
func _open_rim_exit(hyps: Array, pts: PackedVector2Array, cum: PackedFloat32Array, total: float, corners: Array, rise: int, syms: Array, opts: Dictionary, strict: float) -> void:
	if corners.size() < 4 or int(corners[2].i) >= rise or float(corners[1].turn) * float(corners[2].turn) >= 0.0:
		return
	if not _rings(pts, rise) or _curls_on(pts, rise):
		return
	var span := 2.0 * total * float(_nova_deep[2])
	var join := rise
	while join > 8 and cum[rise] - cum[join] <= span and not _clears(pts.slice(join), _bbox(pts.slice(0, join + 1))):
		join -= 1
	if join >= rise or join <= 8 or cum[rise] - cum[join - 2] > span:
		return
	var rim := pts.slice(rise)
	if rim[0].distance_to(rim[-1]) > CLOSED_END_FRAC * _bbox(rim).size.length():
		return
	var best := -INF
	var cut := -1
	var label := ""
	for k in range(join - 2, join + 1):
		var core := pts.slice(0, k + 1)
		if not _rings(pts, k) or not _clears(pts.slice(k), _bbox(core)) or _curls_on(pts, k):
			return
		var read := _search(core, syms, opts, strict)
		if read.label == "" or GlyphBank.is_closed(read.label) or q._own_labels.has(read.label) \
				or (label != "" and read.label != label) or float(read.score) - float(read.runner_up_score) < _ambiguity:
			return
		label = read.label
		if float(read.score) > best:
			best = float(read.score)
			cut = k
	if best < 0.60:
		return
	var full := _search(pts, syms, opts, strict)
	if full.label == "" or q._own_labels.has(full.label) or float(full.score) > best - 0.2:
		return
	hyps.append({"kind": "nova", "cut": cut, "ending": "nova", "p": 1.0, "cue": 1.0, "charge": 0.0,
		"dir": Vector2.ZERO, "gpts": pts.slice(0, cut + 1), "closes": false, "xloops": 0, "apex": cut, "stop_cue": false, "tail_need": INF})


## Whether the stroke from `cut` on is one ring round all that was drawn before it.
func _rings(pts: PackedVector2Array, cut: int) -> bool:
	var glyph := pts.slice(0, cut + 1)
	var tail := pts.slice(cut)
	var box := _bbox(glyph)
	var half := 0.5 * box.size.length()
	if 2.0 * half > _nova_deep_size * _bbox(tail).size.length():
		return false
	var c := box.get_center()
	var acc := 0.0
	var skip := tail.size() / 6      # (the pen on its way out to the ring)
	for j in range(1, tail.size()):
		acc += (tail[j - 1] - c).angle_to(tail[j] - c)
		var r := tail[j].distance_to(c)
		if j > skip and (r < _nova_deep_near * half or r > _nova_deep_far * half):
			return false
	var sweep := absf(rad_to_deg(acc))
	return sweep >= _nova_sweep and sweep <= NOVA_MAX_SWEEP and _encloses(tail, glyph)


## The ticks among the hypotheses (docs/DESIGN.md "סמלי הסיום: סימן"):
## - the guard ("השמירה"): a dip the symbol reads better WITH, by ending.mark_own_leg_margin, up to the tick's corner
##   (its own last stroke: a question mark's stem, an M's last leg) is the symbol's, not a tick's, unless a stop or a
##   closing modifier loop marks where it starts. Such a tick is dropped.
## - a tick that stands replaces the flick read at its corner ("a cut at the tick's corner ... is read as the tick from
##   the dip's start"): the Bolt / Raise / Beam cuts within its corner are dropped.
func _tick_pass(hyps: Array, pts: PackedVector2Array, cum: PackedFloat32Array, total: float, syms: Array, opts: Dictionary, strict: float) -> void:
	var dead: Dictionary = {}
	var corners: Array = []
	for hi in hyps.size():
		var hy: Dictionary = hyps[hi]
		if hy["ending"] != "mark":
			continue
		if not hy["stop_cue"]:
			var gp: PackedVector2Array = hy["gpts"]
			var lp := _strip_loops(gp, _bbox(gp).size.length())
			if int(lp["loops"]) > 0:
				gp = lp["pts"]
			var sr := _search(gp, syms, opts, strict)
			if sr["label"] != "":
				var labels := [sr["label"]]
				var apex := int(hy["apex"])
				# Cutting off the last lobe of a heart can make it look like an omega.
				# At a return to the start, also score closed glyphs allowed by this
				# caster. A deliberate tick after a pause or loop keeps its own cue.
				if hy["closes"] and int(lp["loops"]) == 0 and pts[apex].distance_to(pts[0]) <= CLOSED_END_FRAC * _bbox(gp).size.length():
					if sr["label"] == "square" and _square_joins_flick(hyps, pts, cum, int(hy["cut"]), apex, _bbox(gp).size.length()):
						dead[hi] = true
						continue
					for label: String in Tuning.arr("structure.closed"):
						if label in syms and label not in labels:
							labels.append(label)
				var leg := _search(pts.slice(0, apex + 1), syms, opts, strict, labels, -1, float(sr["score"]) + _mark_own_leg)
				if leg["label"] != "" and float(leg["score"]) >= float(sr["score"]) + _mark_own_leg:
					dead[hi] = true
					if debug:
						last_debug["guard"] = "%s@%.2f: the dip is the symbol's own leg (%s %.3f -> %s %.3f)" % [hy["kind"], cum[int(hy["cut"])] / total, sr["label"], sr["score"], leg["label"], leg["score"]]
					continue
		corners.append(int(hy["apex"]))
	for hi in hyps.size():
		var hy: Dictionary = hyps[hi]
		if not (hy["ending"] in ["bolt", "raise", "beam"]):
			continue
		for ap: int in corners:
			if absf(cum[int(hy["cut"])] - cum[ap]) <= 0.04 * total:
				dead[hi] = true
	for hi in range(hyps.size() - 1, -1, -1):
		if dead.has(hi):
			hyps.remove_at(hi)
	if corners.is_empty() and _has_power("mark"):
		var deep := _deep_tick(pts, cum, total, syms, opts, strict)
		if not deep.is_empty():
			# the flicks and hooks read at the tick's corner are its own rise
			hyps.assign(hyps.filter(func(o: Dictionary) -> bool: return absf(cum[int(o["cut"])] - cum[int(deep["apex"])]) > 0.04 * total))
			hyps.append(deep)


## A tick whose dip runs on from the glyph's last line, with nothing of its own to mark where it starts, or {}. As with
## _deep_hook, the line decides: the glyph is read down to the tick's corner and at ending.mark_deep_fracs before it, and
## the tick stands when the glyph reads ending.mark_deep_gain better without the dip (the mean of its two best cuts).
func _deep_tick(pts: PackedVector2Array, cum: PackedFloat32Array, total: float, syms: Array, opts: Dictionary, strict: float) -> Dictionary:
	var n := pts.size()
	var apex := n - 1
	for k in range(n - 1, 0, -1):
		if cum[k] < 0.5 * total:
			break
		if pts[k].y > pts[apex].y:
			apex = k
	if apex >= n - 3 or apex < 8:
		return {}
	var gdiag := _bbox(pts.slice(0, apex + 1)).size.length()
	var rise := pts[n - 1] - pts[apex]
	var up := rad_to_deg(atan2(-rise.y, absf(rise.x)))
	if rise.length() < _tail_min * gdiag or rise.length() > _mark_deep_rise * gdiag or up < _mark_rise_min or up > _mark_rise_max:
		return {}
	var dip := pts[apex] - pts[_index_at(cum, cum[apex] - _mark_dip_min * 1.5 * gdiag)]
	var turn := rad_to_deg(absf(dip.angle_to(rise)))
	if turn < _mark_turn_min or turn > _mark_turn_max or rad_to_deg(absf(dip.angle_to(Vector2.DOWN))) > _mark_dip_cone:
		return {}
	var whole := float(_search(pts.slice(0, apex + 1), syms, opts, strict)["score"])
	var first := -INF
	var second := -INF
	var cut := 0
	for u: float in _mark_deep:
		var at := _index_at(cum, cum[apex] - u * gdiag)
		if at < 4:
			return {}
		var sc := float(_search(pts.slice(0, at + 1), syms, opts, strict)["score"])
		if sc > first:
			second = first
			first = sc
			cut = at
		else:
			second = maxf(second, sc)
	if first < _mixture_floor or 0.5 * (first + second) < whole + _mark_deep_gain:
		return {}
	return {"kind": "tick_on", "cut": cut, "ending": "mark", "p": 1.0, "cue": 1.0, "charge": 0.0, "dir": rise.normalized(),
		"gpts": pts.slice(0, cut + 1), "closes": false, "xloops": 0, "apex": apex, "stop_cue": false, "tail_need": INF}


## The pen can double back up the glyph's last line, then turn back
## again towards the caster. A cut partway down that return can look
## like a great Rune because it hid the extra line in the same ink.
## Keep the full, already validated hook when both readings agree on
## the open glyph and the two actual corners account for both turns.
func _return_over_line(hyps: Array, corners: Array, syms: Array, opts: Dictionary, strict: float) -> bool:
	if not _has_power("imbue") or corners.size() < 2:
		return false
	var start: Dictionary = corners[-2]
	var tip: Dictionary = corners[-1]
	if absf(float(start.turn)) < _imbue_turn or absf(float(tip.turn)) < _imbue_turn:
		return false
	var hook := {}
	var stabs: Array = []
	for h: Dictionary in hyps:
		if h.stop_cue:
			return false
		# The tangent right at the tip can also suggest a diagonal.
		# Leave it in the ordinary score comparison, including Beam.
		if h.ending == "bolt" and h.cut == tip.i:
			continue
		# A tangent one step after a retraced corner can precede a
		# second, downward reading. Keep it in normal Bolt comparison.
		if h.kind == "straight" and h.ending == "bolt" and int(h.cut) == int(tip.i) + 1 \
				and absf(float(start.turn)) >= 180.0 - _corner and hyps.any(func(r: Dictionary) -> bool:
					return r.kind == "straight" and r.ending == "rune" and int(r.cut) == int(tip.i) + 2):
			continue
		if h.ending not in ["imbue", "rune"]:
			return false
		# A rounded wrist can put the farthest point a single sample
		# after the turn. This still has to be an actual classified hook.
		var blended: bool = h.kind == "corner" and h.apex == int(tip.i) + 1 and absf(float(start.turn)) >= 180.0 - _corner
		if h.ending == "imbue" and not h.closes and h.cut == start.i and (h.apex == tip.i or blended):
			hook = h
		elif h.ending == "rune" and h.cut >= tip.i:
			stabs.append(h)
	if hook.is_empty() or stabs.is_empty():
		return false
	var before := _search(hook.gpts, syms, opts, strict)
	if before.label == "" or GlyphBank.is_closed(before.label) or float(before.score) < _mixture_floor:
		return false
	var removed := false
	for stab: Dictionary in stabs:
		# Use exactly the outline the final comparison will score. A
		# retraced bit of ink can be stripped as a modifier loop there.
		var ink: PackedVector2Array = stab.gpts
		var bare := _strip_loops(ink, _bbox(ink).size.length())
		if hook.apex != tip.i and (int(stab.cut) <= int(hook.apex) or int(bare.loops) != 1 or float(before.score) < 0.85):
			continue
		var after := _search(bare.pts, syms, opts, strict)
		if after.label == before.label:
			hyps.erase(stab)
			removed = true
	if removed:
		# A second cut inside the upward leg can change the glyph.
		# Keep the real corner when the later guess has weaker evidence.
		for h: Dictionary in hyps.duplicate():
			if h.kind == "hook_on" and h.apex == tip.i and h.cut > start.i and h.cut < tip.i:
				var alternative := _search(h.gpts, syms, opts, strict)
				if float(alternative.score) + _hook_clear < float(before.score):
					hyps.erase(h)
	return removed


## A return can begin at a corner before the last straight segment.
## If that corner preserves a noticeably stronger open sign than both
## the shorter hook and the downward readings, keep all candidates for
## scoring. Counting sampled points at the tip would depend on mouse rate.
func _stronger_corner(hyps: Array, deep: Dictionary, syms: Array, opts: Dictionary, strict: float) -> bool:
	if not _has_power("imbue"):
		return false
	var corner := {}
	var stabs := []
	for h: Dictionary in hyps:
		if h.stop_cue or h.closes:
			return false
		if h.ending == "rune" and h.kind == "straight":
			stabs.append(h)
		elif h.ending == "imbue" and h.apex == deep.apex:
			if h.kind == "corner" and h.cut < deep.cut:
				corner = h
			elif h.kind != "hook_on":
				return false
		else:
			return false
	if corner.is_empty() or stabs.is_empty():
		return false
	var full := _search(corner.gpts, syms, opts, strict)
	if full.label == "" or GlyphBank.is_closed(full.label) or float(full.score) < _mixture_floor:
		return false
	stabs.append(deep)
	for other: Dictionary in stabs:
		var raw := _search(other.gpts, syms, opts, strict)
		if raw.label != full.label or float(raw.score) + _hook_clear > float(full.score):
			return false
	return true


## A hook (imbue) and the stab down from its tip are the same line read two ways: the way out is the hook's own, or it is
## the glyph's last line. Where the glyph reads clearly better without that way out (ending.hook_clear_margin), the stab
## goes; else both stay and the scores decide.
func _hook_pass(hyps: Array, pts: PackedVector2Array, cum: PackedFloat32Array, total: float, syms: Array, opts: Dictionary, strict: float) -> void:
	var gone: Array = []
	var deep := _deep_hook(hyps, pts, cum, syms, opts, strict)
	if not deep.is_empty() and _stronger_corner(hyps, deep, syms, opts, strict):
		return
	if not deep.is_empty():
		var tip := int(deep["apex"])
		for hy: Dictionary in hyps:
			if hy != deep and (hy["ending"] == "imbue" or hy["ending"] in FLICKS and absf(cum[int(hy["cut"])] - cum[tip]) <= 0.04 * total):
				gone.append(hy)
		for hy: Dictionary in gone:
			hyps.erase(hy)
		deep["closes"] = false
		deep["cue"] = 1.0
		return
	for hy: Dictionary in hyps:
		if hy["ending"] != "imbue" or hy["closes"]:
			continue
		var apex := int(hy["apex"])
		var stabs := hyps.filter(func(o: Dictionary) -> bool: return o["ending"] in FLICKS and int(o["cut"]) > int(hy["cut"]) \
				and absf(cum[int(o["cut"])] - cum[apex]) <= 0.04 * total)
		if stabs.is_empty() and hy["kind"] != "hook_on":
			continue
		# (a pen that speeds up only at the tip drew the way out at the glyph's own pace: that line is the glyph's)
		if hy["kind"] == "hook_on" and stabs.any(func(o: Dictionary) -> bool: return float(o["cue"]) >= _lead_cue):
			gone.append(hy)
			continue
		var before := _search(hy["gpts"], syms, opts, strict)
		var whole := _search(pts.slice(0, apex + 1), syms, opts, strict)
		if before["label"] != "" and float(before["score"]) >= float(whole["score"]) + _hook_clear:
			gone.append_array(stabs)
		elif hy["kind"] == "hook_on":
			gone.append(hy)   # (no corner parts it from the glyph's last line, and the glyph does not miss that line)
	for hy: Dictionary in gone:
		hyps.erase(hy)


## Reconsider a late cut only when the original hook and the competing
## downward stroke share a turn. Both fast legs must fit an ordinary hook.
func _corner_return(hyps: Array, pts: PackedVector2Array, times: PackedFloat32Array, pace: float, seam: int, tip: int, caster: Vector2, syms: Array, opts: Dictionary, strict: float) -> void:
	if pace <= 0.0 or tip < seam + 3 or tip + 3 >= pts.size() or hyps.size() < 2:
		return
	var late := false
	var flick := false
	for h: Dictionary in hyps:
		if h.stop_cue:
			return
		if h.ending == "imbue" and h.kind == "hook_on" and h.cut == seam + 1 and h.apex == tip:
			late = true
		elif h.ending == "rune" and h.cut > tip and h.cut <= tip + 2:
			flick = true
		else:
			return
	if not late or not flick:
		return
	var candidate := []
	_try_return(candidate, seam, tip, pts, times, pace, caster, syms, opts, strict)
	if candidate.is_empty():
		return
	var sign_read := _search(candidate[0].gpts, syms, opts, strict)
	if sign_read.label == "" or not GlyphBank.is_closed(sign_read.label) or float(sign_read.score) < 0.85:
		return
	for h: Dictionary in hyps:
		if h.ending == "rune":
			var longer := _search(h.gpts, syms, opts, strict)
			if longer.label != sign_read.label or float(longer.score) + 2.0 * _hook_clear >= float(sign_read.score):
				return
	hyps.push_front(candidate[0])


## A fast hook from an open arch may pass its starting point before
## turning towards the player. A stab just past the turn then reads
## as a different, closed symbol. Check both legs independently.
func _arch_hook(hyps: Array, pts: PackedVector2Array, times: PackedFloat32Array, pace: float, back: int, syms: Array, opts: Dictionary, strict: float) -> void:
	if hyps.size() != 2 or pace <= 0.0 or back + 3 >= pts.size():
		return
	var hook: Dictionary = hyps[0] if hyps[0].ending == "imbue" else hyps[1]
	var stab: Dictionary = hyps[0] if hyps[0].ending == "rune" else hyps[1]
	if hook.ending != "imbue" or not hook.closes or hook.apex != back or hook.cut > back - 3 \
			or stab.ending != "rune" or stab.cut != back + 1 or hook.stop_cue or stab.stop_cue:
		return
	var run := times[back] - times[back - 2]
	var home := times[-1] - times[back + 1]
	if run <= 0.0 or home <= 0.0 or pts[back].distance_to(pts[back - 2]) < pace * _jump * run \
			or pts[-1].distance_to(pts[back + 1]) < pace * _jump * home:
		return
	var arc := _search(hook.gpts, syms, opts, strict)
	var closed := _search(stab.gpts, syms, opts, strict)
	if arc.label == "" or GlyphBank.is_closed(arc.label) or closed.label == "" or not GlyphBank.is_closed(closed.label) \
			or float(arc.score) < maxf(0.88, float(closed.score) + 2.0 * _hook_clear):
		return
	hook.closes = false
	hyps.erase(stab)


## A pointed loop can finish with a downward stab at its seam.
## The final side belongs to the glyph if there is no separate hook
## corner, the stab carries the only strong cue and both outlines agree.
## A slow finish just past the seam can borrow a strong cue from the
## fast descent. Require a speed cut beside the corner in that case.
func _seam_stab(hyps: Array, corners: Array, back: int, path: Dictionary, pace: float, syms: Array, opts: Dictionary, strict: float) -> bool:
	if corners.size() < 2 or hyps.size() < 2:
		return false
	var tip := int(corners[-1].i)
	if back > tip or absf(float(corners[-1].turn)) < _imbue_turn \
			or absf(float(corners[-2].turn)) >= _imbue_turn:
		return false
	var past_seam := back < tip - 1
	var speed_cut := false
	var stab := {}
	var early := {}
	for h: Dictionary in hyps:
		if h.stop_cue:
			return false
		if h.ending == "rune" and h.kind == "corner" and h.cut == tip and float(h.cue) >= _lead_cue:
			stab = h
		elif past_seam and h.ending == "rune" and h.kind == "speed" and h.cut == tip - 1 and float(h.cue) >= _lead_cue:
			speed_cut = true
		elif h.ending == "imbue" and h.apex == tip and h.cut < back and (past_seam or float(h.cue) < _lead_cue):
			if early.is_empty() or h.cut > early.cut:
				early = h
		else:
			return false
	if stab.is_empty() or early.is_empty():
		return false
	if past_seam:
		if not speed_cut or pace <= 0.0:
			return false
		var pts: PackedVector2Array = path.pts
		var span: float = path.cum[tip] - path.cum[back]
		var rise: float = path.ts[tip] - path.ts[back]
		var fall: float = path.ts[-1] - path.ts[tip]
		if span >= _imbue_out * _bbox(stab.gpts).size.length() or span >= pace * rise \
				or fall <= 0.0 or pts[tip].distance_to(pts[-1]) < _jump * pace * fall:
			return false
	var closed := _search(stab.gpts, syms, opts, strict)
	if closed.label == "" or not GlyphBank.is_closed(closed.label) or float(closed.score) < _mixture_floor:
		return false
	var before := _search(early.gpts, syms, opts, strict)
	if before.label != closed.label or float(before.score) > float(closed.score) + 2.0 * _hook_clear:
		return false
	hyps.clear()
	hyps.append(stab)
	return true


## A hook leaving a completed loop may cross its own seam. The first
## sample *after* the tip then looks like a second, independent stab.
## Keep the return only when both corners are sharp, both readings
## of the stab spoil that same outline and neither came from a stop.
func _closed_return(hyps: Array, corners: Array, back: int, syms: Array, opts: Dictionary, strict: float) -> void:
	if corners.size() < 2 or int(corners[-2].i) != back or absf(float(corners[-2].turn)) < _imbue_turn \
			or absf(float(corners[-1].turn)) < _imbue_turn:
		return
	var tip := int(corners[-1].i)
	var hook := {}
	var at_tip := false
	var past_tip := false
	for h: Dictionary in hyps:
		if h.stop_cue:
			return
		if h.ending == "imbue" and h.apex == tip:
			if h.cut == back and h.kind == "corner":
				hook = h
		elif h.ending == "rune" and h.cut == tip:
			at_tip = true
		# A cut one sample late may come from the straight run or
		# the fixed-length estimator. Both must spoil the loop.
		elif h.ending == "rune" and h.cut == tip + 1 and h.kind in ["straight", "fixed"]:
			past_tip = true
		else:
			return
	if hook.is_empty() or not at_tip or not past_tip:
		return
	var closed := _search(hook.gpts, syms, opts, strict)
	if closed.label == "" or not GlyphBank.is_closed(closed.label) or float(closed.score) < _mixture_floor:
		return
	for h: Dictionary in hyps:
		if h.ending == "rune":
			var after := _search(h.gpts, syms, opts, strict)
			if float(closed.score) < float(after.score) + _hook_clear:
				return
	hook.closes = false
	hyps.clear()
	hyps.append(hook)


## The nearest return to the start may still be on the closing stroke.
## The next moving sample can be the actual start of a hook. It must
## still close that same glyph and beat the reading at the Rune's tip.
## Keep every stab so the normal cue and score comparison still applies.
func _closed_hook(hyps: Array, pts: PackedVector2Array, back: int, caster: Vector2, syms: Array, opts: Dictionary, strict: float) -> void:
	var cut := back + 1
	var outline := pts.slice(0, back + 1)
	if pts[cut].distance_to(pts[0]) >= CLOSED_END_FRAC * _bbox(outline).size.length():
		return
	var glyph := pts.slice(0, cut + 1)
	var cl := _classify_tail(pts.slice(cut), glyph, _bbox(glyph), caster, {"stop": false, "after_closure": true})
	# A tilted return can exceed the box limit by a few pixels. Use
	# the quick return's straight home leg only when the same closed
	# sign clearly wins on both sides of the seam.
	var tilted: bool = cl.get("ending", "") != "imbue"
	var split_tip := false
	if tilted:
		cl = _classify_tail(pts.slice(cut), glyph, _bbox(glyph), caster, {"stop": false, "quick_return": true})
		# A rounded tip can finish turning one step before the
		# descending run. Test the same two legs at that joint.
		if cl.get("ending", "") != "imbue":
			cl = _classify_tail(pts.slice(cut), glyph, _bbox(glyph), caster, {"stop": false, "split_tip": true})
			split_tip = true
		if cl.get("ending", "") != "imbue" or int(cl.apex) + int(split_tip) < 3 or cl.get("rounded", false):
			return
	var apex := cut + int(cl.apex)
	var descent := apex + int(split_tip)
	if not hyps.any(func(h: Dictionary) -> bool: return int(h.cut) == descent):
		return
	var before := _search(glyph, syms, opts, strict)
	if before.label == "" or not GlyphBank.is_closed(before.label) or float(before.score) < _mixture_floor:
		return
	var closed := _search(outline, syms, opts, strict)
	if closed.label != before.label:
		return
	var tip := _search(pts.slice(0, apex + 1), syms, opts, strict)
	if tilted and (before.label != tip.label or float(before.score) < 0.85):
		return
	var gain := 2.0 * _hook_clear if tilted else _hook_clear
	if minf(float(closed.score), float(before.score)) < float(tip.score) + gain:
		return
	if split_tip:
		var later := _search(pts.slice(0, descent + 1), syms, opts, strict)
		if before.label != later.label or minf(float(closed.score), float(before.score)) < float(later.score) + gain:
			return
	hyps.append({"kind": "closing", "cut": cut, "ending": "imbue", "cue": _closing_cue, "charge": 0.0,
		"p": 0.5 * _closing_cue + 0.25 * (1.0 + float(cl.len)), "dir": cl.dir, "gpts": glyph, "closes": false,
		"xloops": 0, "apex": apex, "stop_cue": false, "tail_need": INF})


## With a flattened U the wire can put two short transverse steps
## between the legs. Counting either as part of a leg spoils its bow.
## Require both full, straight legs and the crosspiece at the actual
## corner, plus a better reading of the same open sign before the U.
func _square_fold(hyps: Array, corners: Array, pts: PackedVector2Array, caster: Vector2, syms: Array, opts: Dictionary, strict: float) -> void:
	if corners.size() < 2:
		return
	var cut := int(corners[-2].i)
	var tip := int(corners[-1].i)
	if tip < cut + 4 or tip + 4 >= pts.size() or absf(float(corners[-1].turn)) < _imbue_turn:
		return
	if not hyps.any(func(h: Dictionary) -> bool: return h.kind == "corner" and h.cut == tip):
		return
	var glyph := pts.slice(0, cut + 1)
	var bounds := _bbox(glyph)
	var size := bounds.size.length()
	var out := pts[tip - 1] - pts[cut]
	var bar := pts[tip + 1] - pts[tip - 1]
	var back := pts[-1] - pts[tip + 1]
	if out.length() < _tail_min * size or back.length() < _core_hook * size \
			or bar.length() < 0.5 * _imbue_out * size or bar.length() > _imbue_out * size:
		return
	if rad_to_deg(absf(out.angle_to(back))) < 180.0 - _core \
			or absf(rad_to_deg(absf(out.angle_to(bar))) - 90.0) > _core \
			or absf(rad_to_deg(absf(bar.angle_to(back))) - 90.0) > _core \
			or rad_to_deg(absf(back.angle_to(caster - pts[tip + 1]))) > _imbue_aim:
		return
	if _bow_of(pts.slice(cut, tip)) > _bow or _bow_of(pts.slice(tip + 1)) > _bow \
			or pts[tip].distance_to(pts[tip - 1].lerp(pts[tip + 1], 0.5)) > _bow * bar.length():
		return
	var tail := pts.slice(cut)
	if _bbox(tail).size.length() > _imbue_size * size:
		return
	if _tail_closes(tail, glyph, bounds):
		# A flat tip may graze the edge of the closure circle. Reject
		# a crossing, a return to the first point or a whole leg in it.
		if _crosses(pts.slice(cut, tip + 2), glyph):
			return
		for j in range(cut, pts.size()):
			var gap := pts[j].distance_to(pts[0])
			if gap <= bar.length() or (absi(j - tip) > 1 and gap < CLOSED_END_FRAC * size):
				return
	var before := _search(glyph, syms, opts, strict)
	if before.label == "" or GlyphBank.is_closed(before.label) or float(before.score) < _mixture_floor:
		return
	var ink := pts.slice(0, tip + 1)
	var bare := _strip_loops(ink, _bbox(ink).size.length())
	var after := _search(bare.pts, syms, opts, strict)
	if before.label != after.label or float(before.score) < float(after.score) + _hook_clear:
		return
	hyps.append({"kind": "corner", "cut": cut, "ending": "imbue", "cue": 1.0, "charge": 0.0,
		"p": 0.75 + 0.25 * minf(1.0, back.length() / (0.5 * size)), "dir": back.normalized(), "gpts": glyph,
		"closes": false, "xloops": 0, "apex": tip, "stop_cue": false, "tail_need": INF})
	_return_over_line(hyps, corners, syms, opts, strict)


## A rounded U can span two sampled steps. A straight Rune alone, or
## the last step up read as a Bolt, misses the turn across its crown.
## Test the two long legs separately, with aim from the top of the
## outbound leg. Keep the competing cuts and score the actual sign.
func _rounded_return(hyps: Array, pts: PackedVector2Array, times: PackedFloat32Array, corners: Array, pace: float, jump: int, caster: Vector2, syms: Array, opts: Dictionary, strict: float) -> void:
	if corners.size() < 2 or pace <= 0.0 or absf(float(corners[-1].turn)) < _imbue_turn:
		return
	var foot := int(corners[-2].i)
	var tip := int(corners[-1].i)
	if foot < 6 or tip < foot + 4 or tip + 4 >= pts.size() or jump < tip - 1 or jump > tip:
		return
	if not hyps.any(func(h: Dictionary) -> bool: return h.kind == "straight" and h.ending == "rune" and h.cut == tip + 1):
		return
	if hyps.size() > 1 and not (hyps.size() == 2 and hyps.any(func(h: Dictionary) -> bool: return h.kind == "corner" and h.ending == "bolt" and h.cut == tip)):
		return
	var out := pts[tip - 1] - pts[foot]
	var across := pts[tip + 1] - pts[tip - 1]
	var back := pts[-1] - pts[tip + 1]
	if times[tip - 1] <= times[foot] or times[-1] <= times[tip + 1] \
			or out.length() < pace * (times[tip - 1] - times[foot]) or back.length() < _jump * pace * (times[-1] - times[tip + 1]) \
			or absf(rad_to_deg(out.angle_to(back))) < 180.0 - _corner or absf(absf(rad_to_deg(across.angle_to(back))) - 90.0) > _corner \
			or absf(rad_to_deg(back.angle_to(caster - pts[tip - 1]))) > _imbue_aim:
		return
	var glyph := pts.slice(0, foot + 1)
	var bounds := _bbox(glyph)
	var size := bounds.size.length()
	if out.length() < _tail_min * size or back.length() < _core_hook * size \
			or across.length() < 0.5 * _imbue_out * size or across.length() > minf(1.5 * _imbue_out * size, 0.5 * out.length()) \
			or _bow_of(pts.slice(foot, tip)) > _bow or _bow_of(pts.slice(tip + 1)) > _bow \
			or _bbox(pts.slice(foot)).size.length() > _imbue_size * size or _tail_closes(pts.slice(foot), glyph, bounds):
		return
	var sign := _search(glyph, syms, opts, strict)
	if sign.label == "" or GlyphBank.is_closed(sign.label) or float(sign.score) < 0.90:
		return
	for flick: Dictionary in hyps:
		var other := _search(flick.gpts, syms, opts, strict)
		if other.label != sign.label or float(other.score) + 2.0 * _hook_clear > float(sign.score):
			return
	hyps.push_front({"kind": "corner", "cut": foot, "ending": "imbue", "cue": 1.0, "charge": 0.0,
		"p": 0.75 + 0.25 * minf(1.0, back.length() / (0.5 * size)), "dir": back.normalized(), "gpts": glyph,
		"closes": false, "xloops": 0, "apex": tip, "stop_cue": false, "tail_need": INF})


## A fast hook can reverse across one short sideways stroke. Its
## descent alone looks like a Rune. Require the two fast legs, a
## separate crossbar and an intact sign before preferring the hook.
func _short_crossbar(hyps: Array, pts: PackedVector2Array, times: PackedFloat32Array, pace: float, bend: int, caster: Vector2, syms: Array, opts: Dictionary, strict: float) -> void:
	var tip := bend + 1
	if pace <= 0.0 or bend < 8 or tip + 3 >= pts.size() or times[-1] <= times[tip]:
		return
	if not hyps.any(func(h: Dictionary) -> bool: return h.ending == "rune" and absi(int(h.cut) - tip) <= 1):
		return
	var bar := pts[tip] - pts[bend]
	var back := pts[-1] - pts[tip]
	if back.length() < pace * _jump * (times[-1] - times[tip]) or _bow_of(pts.slice(tip)) > _bow \
			or absf(absf(rad_to_deg(bar.angle_to(back))) - 90.0) > _corner:
		return
	# Follow the rising leg up to the first change of pace or heading.
	for cut: int in range(bend - 2, 4, -1):
		var dt := times[bend] - times[cut]
		var out := pts[bend] - pts[cut]
		if dt <= 0.0 or out.length() < pace * _jump * dt:
			break
		# A rounded wrist may spread the sideways motion over two
		# samples. Check the straight climb and full crossbar before
		# using the earlier of two close tip projections.
		var round_tip := _bow_of(pts.slice(cut, tip)) > _bow
		# A rounded first candidate still needs the preceding sample
		# to judge the direction before the wrist starts to turn.
		if round_tip and bend - cut < 3:
			continue
		if round_tip and (_bow_of(pts.slice(cut, bend)) > _bow
				or _bow_of(pts.slice(cut, tip)) > 2.0 * _bow):
			break
		if absf(rad_to_deg(out.angle_to(back))) < 180.0 - _corner:
			continue
		var glyph := pts.slice(0, cut + 1)
		var bounds := _bbox(glyph)
		var scale := bounds.size.length()
		var width := bar.length()
		if round_tip:
			var climb := pts[bend - 1] - pts[cut]
			var side := pts[tip] - pts[bend - 1]
			if climb.length() < _tail_min * scale or absf(rad_to_deg(climb.angle_to(back))) < 180.0 - _corner \
					or climb.length() < pace * _jump * (times[bend - 1] - times[cut]) or bar.dot(side) <= 0.0:
				continue
			# The bar starts during the turning sample. Measure from
			# its midpoint, excluding the rising half of that step.
			width = absf((side + bar).cross(back.normalized())) * 0.5
		if out.length() < _tail_min * scale or width < 0.5 * _imbue_out * scale or width > _imbue_out * scale:
			continue
		var fold := _classify_tail(pts.slice(cut), glyph, bounds, caster, {"stop":false, "split_tip":round_tip})
		if fold.get("ending", "") != "imbue" or absi(cut + int(fold.apex) - bend) > 1:
			continue
		var sign_read := _search(glyph, syms, opts, strict)
		if sign_read.label == "" or float(sign_read.score) < 0.90:
			continue
		hyps.push_front({"kind":"corner","cut":cut,"ending":"imbue","cue":1.0,"charge":0.0,
			"p":0.75 + 0.25 * float(fold.len),"dir":fold.dir,"gpts":glyph,"closes":false,
			"xloops":0,"apex":bend,"stop_cue":false,"tail_need":INF})
		return


## The wrist rounds a short bridge above the returning stroke. Both
## legs must accelerate and the prefix must be a better reading of
## the same sign. Leave the straight Rune in the score comparison.
func _bridged_return(hyps: Array, pts: PackedVector2Array, times: PackedFloat32Array, pace: float, bend: int, caster: Vector2, syms: Array, opts: Dictionary, strict: float) -> void:
	var cut := bend - 3
	var tip := bend + 2
	if pace <= 0.0 or tip + 3 >= pts.size() or times[bend - 1] <= times[cut] or times[-1] <= times[tip]:
		return
	var out := pts[bend - 1] - pts[cut]
	var bar := pts[tip] - pts[bend]
	var back := pts[-1] - pts[tip]
	if out.length() < _jump * pace * (times[bend - 1] - times[cut]) or back.length() < _jump * pace * (times[-1] - times[tip]) \
			or absf(rad_to_deg(out.angle_to(back))) < 180.0 - _corner or absf(rad_to_deg(back.angle_to(caster - pts[tip]))) > _core \
			or absf(absf(rad_to_deg(bar.angle_to(back))) - 90.0) > _core:
		return
	var glyph := pts.slice(0, cut + 1)
	var bounds := _bbox(glyph)
	var size := bounds.size.length()
	var tail := pts.slice(cut)
	if out.length() < _imbue_out * size or back.length() < _core_hook * size or bar.length() > _imbue_out * size \
			or bar.length() < 0.5 * _imbue_out * size or _bbox(tail).size.length() > _imbue_size * size \
			or _bow_of(pts.slice(cut, bend + 1)) > _bow or _bow_of(pts.slice(bend, tip + 1)) > _bow \
			or _bow_of(pts.slice(tip)) > _bow or _tail_closes(tail, glyph, bounds):
		return
	var before := _search(glyph, syms, opts, strict)
	var after := _search(hyps[0].gpts, syms, opts, strict)
	if before.label == "" or before.label != after.label or float(before.score) < maxf(0.88, float(after.score) + 2.0 * _hook_clear):
		return
	hyps.append({"kind": "corner", "cut": cut, "ending": "imbue", "cue": 1.0, "charge": 0.0,
		"p": 0.75 + 0.25 * minf(1.0, back.length() / (0.5 * size)), "dir": back.normalized(), "gpts": glyph,
		"closes": false, "xloops": 0, "apex": tip, "stop_cue": false, "tail_need": INF})


## A fast hook can tilt far enough for the diagonal of its box to
## outgrow the sign. The two distinct corners must bound a quick
## outward stroke and a quick return. An ordinary Rune accelerates
## only on the descent. Keep that alternative for the final score.
func _quick_return(hyps: Array, corners: Array, pts: PackedVector2Array, times: PackedFloat32Array, pace: float, caster: Vector2, syms: Array, opts: Dictionary, strict: float) -> void:
	if corners.size() < 2 or pace <= 0.0:
		return
	var start := int(corners[-2].i)
	var tip := int(corners[-1].i)
	if start < 5 or start + 2 > tip or tip + 3 >= pts.size() \
			or absf(float(corners[-1].turn)) < _imbue_turn - _corner * 0.5:
		return
	if not hyps.any(func(stab: Dictionary) -> bool: return absi(int(stab.cut) - tip) <= 1):
		return
	# A rounded entrance can shorten the windowed turn. Check the
	# actual outbound chord against the same angle at this cut only.
	if absf(float(corners[-2].turn)) < _imbue_turn - _corner:
		var glyph := pts.slice(0, start + 1)
		if _turn_into(glyph, pts[tip] - pts[start], _bbox(glyph).size.length()) >= _imbue_turn - _corner \
				and hyps.any(func(stab: Dictionary) -> bool: return stab.kind == "corner" and int(stab.cut) == tip):
			_try_return(hyps, start, tip, pts, times, pace, caster, syms, opts, strict)
		# A closed sign can run smoothly into a hook. Two Rune cuts
		# straddling the tip must both spoil that completed outline.
		# Keep both cuts in the ranking and test the ordinary fast hook.
		elif tip >= start + 3 and absf(float(corners[-1].turn)) >= _imbue_turn \
				and pts[start].distance_to(pts[0]) <= 0.5 * CLOSED_END_FRAC * _bbox(glyph).size.length() \
				and hyps.size() == 2 and hyps.any(func(h: Dictionary) -> bool: return h.kind == "corner" and h.cut == tip) \
				and hyps.any(func(h: Dictionary) -> bool: return h.kind == "straight" and h.cut == tip + 1):
			var closed := _search(glyph, syms, opts, strict)
			if closed.label == "" or not GlyphBank.is_closed(closed.label) or float(closed.score) < 0.90:
				return
			for stab: Dictionary in hyps:
				var longer := _search(stab.gpts, syms, opts, strict)
				if longer.label == closed.label or float(longer.score) + 2.0 * _hook_clear >= float(closed.score):
					return
			_try_return(hyps, start, tip, pts, times, pace, caster, syms, opts, strict)
		return
	# A rounded reversal can put a slow sample on either side of
	# the detected start. Let the measured flick decide the cut.
	for cut: int in [start, start + 1, start - 1]:
		if cut < 5 or cut + 2 > tip:
			continue
		if cut < start:
			var dt := times[start] - times[cut]
			if dt <= 0.0 or pts[start].distance_to(pts[cut]) > pace * dt or absf(float(corners[-2].turn)) < _imbue_turn:
				continue
		_try_return(hyps, cut, tip, pts, times, pace, caster, syms, opts, strict)
		if hyps[-1].ending == "imbue":
			return
	# A rounded tip can put the projected apex one sample after
	# the corner. Demand both cuts, a retraced entrance and the
	# fast return, then measure the two-sample bend as in _fast_fold.
	if tip < start + 4 or tip + 4 >= pts.size() or absf(float(corners[-2].turn)) < 180.0 - _corner \
			or absf(float(corners[-1].turn)) < _imbue_turn:
		return
	if not hyps.any(func(h: Dictionary) -> bool: return h.kind == "corner" and h.cut == tip) \
			or not hyps.any(func(h: Dictionary) -> bool: return h.kind == "straight" and h.cut == tip + 1):
		return
	var apex := tip + 1
	var return_time := times[-1] - times[apex]
	if return_time <= 0.0 or pts[-1].distance_to(pts[apex]) < _jump * pace * return_time:
		return
	var prefix := pts.slice(0, start + 1)
	var bounds := _bbox(prefix)
	var tail := pts.slice(start)
	var fold := _classify_tail(tail, prefix, bounds, caster, {"stop": false, "fast_fold": true})
	if fold.get("ending", "") != "imbue" or not fold.get("rounded", false) or start + int(fold.apex) != apex or _tail_closes(tail, prefix, bounds):
		return
	var before := _search(prefix, syms, opts, strict)
	if before.label == "" or GlyphBank.is_closed(before.label) or float(before.score) < 0.85:
		return
	for h: Dictionary in hyps:
		var after := _search(_strip_loops(h.gpts, _bbox(h.gpts).size.length()).pts, syms, opts, strict)
		if before.label != after.label or float(before.score) < float(after.score) + 2.0 * _hook_clear:
			return
	hyps.append({"kind": "corner", "cut": start, "ending": "imbue", "cue": 1.0, "charge": 0.0,
		"p": 0.75 + 0.25 * float(fold.len), "dir": fold.dir, "gpts": prefix, "closes": false,
		"xloops": 0, "apex": apex, "stop_cue": false, "tail_need": INF})


func _try_return(hyps: Array, cut: int, tip: int, pts: PackedVector2Array, times: PackedFloat32Array, pace: float, caster: Vector2, syms: Array, opts: Dictionary, strict: float, paired_flick := false) -> void:
	var out := pts[tip] - pts[cut]
	var back := pts[-1] - pts[tip]
	var speed := _jump * pace
	if times[tip] <= times[cut] or times[-1] <= times[tip] or out.length() < speed * (times[tip] - times[cut]) \
			or back.length() < speed * (times[-1] - times[tip]):
		return
	var glyph := pts.slice(0, cut + 1)
	var bounds := _bbox(glyph)
	var size := bounds.size.length()
	var tail := pts.slice(cut)
	if out.length() < _tail_min * size or back.length() < _core_hook * size:
		return
	var cl := _classify_tail(tail, glyph, bounds, caster, {"stop": false, "quick_return": true, "paired_flick": paired_flick})
	if cl.get("ending", "") != "imbue" or absi(cut + int(cl.apex) - tip) > 1:
		return
	var before := _search(glyph, syms, opts, strict)
	# The corner and the projection can straddle one turning sample.
	# Keep the corner reading. If a Rune starts at the later tip,
	# also compare that cut, but only for the same complete sign.
	var apex := cut + int(cl.apex)
	var after := _search(pts.slice(0, tip + 1), syms, opts, strict)
	if apex == tip + 1 and before.label != "" and before.label == after.label \
			and float(before.score) < float(after.score) + _hook_clear \
			and hyps.any(func(stab: Dictionary) -> bool: return int(stab.cut) == apex):
		var later := _search(pts.slice(0, apex + 1), syms, opts, strict)
		if later.label == before.label:
			after = later
	# A long outward leg can turn the sign into another glyph. Only
	# overturn that reading with a clean prefix and twice the margin.
	var changed: bool = before.label != after.label
	if paired_flick and (changed or apex != tip or before.label == "" or GlyphBank.is_closed(before.label) \
			or float(before.score) < maxf(0.90, float(after.score) + 2.0 * _hook_clear) \
			or _tail_closes(tail, glyph, bounds) or _bow_of(pts.slice(tip)) > _bow):
		return
	if tip - cut == 2 and (changed or float(before.score) < 0.85 or out.length() < _core_hook * size):
		return
	if before.label == "" or float(before.score) < maxf(_mixture_floor, float(after.score) + _hook_clear):
		return
	if changed and (float(before.score) < 0.85 or float(before.score) < float(after.score) + 2.0 * _hook_clear):
		return
	if _tail_closes(tail, glyph, bounds):
		# Only one sample may graze the outer half of the closure circle.
		# A full-length hook can graze it at the tip itself if the two
		# straight legs meet exactly at the observed corner and descent.
		var on_tip := tip - cut >= 3 and float(before.score) >= 0.90 \
				and _bow_of(pts.slice(cut, tip + 1)) <= _bow and _bow_of(pts.slice(tip)) <= _bow \
				and hyps.any(func(h: Dictionary) -> bool: return h.kind == "corner" and int(h.cut) == tip) \
				and hyps.any(func(h: Dictionary) -> bool: return h.kind == "straight" and int(h.cut) == tip + 1)
		if (tip - cut != 2 and not on_tip) or apex != tip or changed or GlyphBank.is_closed(before.label) \
				or float(before.score) < maxf(0.88, float(after.score) + 2.0 * _hook_clear) \
				or _crosses(pts.slice(cut, tip + 2), glyph):
			return
		var limit := CLOSED_END_FRAC * size
		var graze := tip if on_tip else tip + 1
		for j in range(cut, pts.size()):
			var gap := pts[j].distance_to(pts[0])
			if gap <= 0.5 * limit or (j != graze and gap < limit):
				return
	hyps.append({"kind": "speed", "cut": cut, "ending": "imbue", "cue": 1.0, "charge": 0.0,
		"p": 0.75 + 0.25 * float(cl.len), "dir": cl.dir, "gpts": glyph, "closes": false,
		"xloops": 0, "apex": apex, "stop_cue": false, "tail_need": INF})


## On the second sign the regular hook cuts can land either side of
## the wrist's speed change. The speed window straddles the U-turn,
## so measure the steps before it. A Rune accelerates AFTER its tip.
## Keep the Rune and let the same glyph compete at both cuts.
func _fast_fold(hyps: Array, pts: PackedVector2Array, times: PackedFloat32Array, pace: float, caster: Vector2, syms: Array, opts: Dictionary, strict: float) -> void:
	if pace <= 0.0:
		return
	for stab: Dictionary in hyps:
		var tip := int(stab.cut)
		var limit := _imbue_size * _bbox(stab.gpts).size.length()
		var steps := 0
		var cut := -1
		var span := 0.0
		for i in range(tip, 4, -1):
			var step := pts[i].distance_to(pts[i - 1])
			span += step
			if span > limit:
				break
			var dt := times[i] - times[i - 1]
			if dt > 0.0 and step >= _jump * pace * dt:
				steps += 1
				if steps >= 3:
					cut = i - 1
			elif cut >= 0:
				break
			elif steps == 2 and dt > 0.0 and step > pace * dt:
				# The first interval can contain the end of the sign
				# and the start of the flick. Require the same speed
				# gain over a straight three-sample run to the bend.
				var leg := pts[i + 2] - pts[i - 1]
				var elapsed := times[i + 2] - times[i - 1]
				if elapsed > 0.0 and leg.length() >= _jump * pace * elapsed \
						and (pts[i] - pts[i - 1]).normalized().dot(leg.normalized()) > 0.96:
					cut = i - 1
					break
				steps = 0
			else:
				steps = 0
		if cut < 0:
			continue
		var glyph := pts.slice(0, cut + 1)
		var bounds := _bbox(glyph)
		var tail := pts.slice(cut)
		var cl := _classify_tail(tail, glyph, bounds, caster, {"stop": false, "fast_fold": true})
		# A straight run can start inside a curved stroke after its last
		# corner. When the two downward cuts straddle the turn, test the
		# measured onset with the same two-leg checks as a corner return.
		if cl.is_empty() and stab.kind == "corner" and tip == cut + 3 and tip + 4 < pts.size() \
				and hyps.size() == 2 and hyps.any(func(h: Dictionary) -> bool: return h.kind == "straight" and h.cut == tip + 1) \
				and _bow_of(pts.slice(cut, tip + 1)) <= _bow and _bow_of(pts.slice(tip)) <= _bow:
			var prefix := _search(glyph, syms, opts, strict)
			if prefix.label != "" and float(prefix.score) >= 0.90:
				var at_tip := _search(stab.gpts, syms, opts, strict)
				var descent := _search(pts.slice(0, tip + 2), syms, opts, strict)
				if prefix.label == at_tip.label and prefix.label == descent.label \
						and float(prefix.score) >= maxf(float(at_tip.score), float(descent.score)) + _hook_clear:
					_try_return(hyps, cut, tip, pts, times, pace, caster, syms, opts, strict)
					if hyps[-1].ending == "imbue":
						return
		# Two fast steps out, one transition sample and a longer
		# straight return. The descending run starts after the tip.
		if cl.is_empty() and stab.kind == "straight" and tip == cut + 3 and tip + 3 < pts.size():
			var pivot := tip - 1
			var speed := _jump * pace
			if (times[pivot] > times[cut] and times[-1] > times[tip]
					and pts[cut].distance_to(pts[pivot]) >= speed * (times[pivot] - times[cut])
					and pts[tip].distance_to(pts[-1]) >= speed * (times[-1] - times[tip])):
				cl = _classify_tail(tail, glyph, bounds, caster, {"stop": false, "turn_origin": true})
		# A blended edge can hide the hook's start. Include one earlier
		# sample only when both legs still accelerate, and the prefix
		# matches the same glyph more clearly than the apparent Rune.
		if cl.is_empty() and cut > 5 and times[tip] > times[cut - 1] \
				and pts[tip].distance_to(pts[cut - 1]) >= _jump * pace * (times[tip] - times[cut - 1]):
			cut -= 1
			glyph = pts.slice(0, cut + 1)
			bounds = _bbox(glyph)
			tail = pts.slice(cut)
			cl = _classify_tail(tail, glyph, bounds, caster, {"stop": false})
			if cl.get("ending", "") != "imbue":
				continue
			var bend := cut + int(cl.apex)
			if bend >= pts.size() - 1 or times[-1] <= times[bend] \
					or pts[-1].distance_to(pts[bend]) < _jump * pace * (times[-1] - times[bend]):
				continue
		if cl.get("ending", "") != "imbue" or _tail_closes(tail, glyph, bounds):
			continue
		var apex := cut + int(cl.apex)
		var size := bounds.size.length()
		if absi(apex - tip) > 1 or (apex < cut + 3 and not cl.get("pivot", false)) or pts[apex].distance_to(pts[cut]) < _tail_min * size \
				or pts[apex].distance_to(pts[-1]) < _core_hook * size:
			continue
		var before := _search(glyph, syms, opts, strict)
		if before.label == "" or float(before.score) < _mixture_floor:
			continue
		var after := _search(stab.gpts, syms, opts, strict)
		if cl.get("pivot", false) and (before.label != after.label or GlyphBank.is_closed(before.label)
				or float(before.score) < maxf(0.85, float(after.score) + 2.0 * _hook_clear)):
			continue
		if float(before.score) <= float(after.score):
			continue
		# A hook can add a whole extra bar to the sign. As in _try_return,
		# require a clean prefix and twice the usual gain to change glyphs.
		if before.label != after.label and (float(before.score) < 0.85 \
				or float(before.score) < float(after.score) + 2.0 * _hook_clear):
			continue
		hyps.append({"kind": "speed", "cut": cut, "ending": "imbue", "cue": 1.0, "charge": 0.0,
			"p": 0.75 + 0.25 * float(cl.len), "dir": cl.dir, "gpts": glyph, "closes": false,
			"xloops": 0, "apex": apex, "stop_cue": false, "tail_need": INF})
		return


## The hook whose way out runs on from the glyph's last line, or {}. Cut a hook's own length before its tip, a glyph that
## was whole there reads better the more of that line goes; one that needed the line falls apart. So the glyph is read at
## the tip and at ending.hook_deep_fracs before it, and the hook stands when the mean gain is ending.hook_deep_gain.
func _deep_hook(hyps: Array, pts: PackedVector2Array, cum: PackedFloat32Array, syms: Array, opts: Dictionary, strict: float) -> Dictionary:
	var hooks := hyps.filter(func(o: Dictionary) -> bool: return o["ending"] == "imbue" and o["kind"] == "hook_on")
	if hooks.is_empty():
		return {}
	var apex := int((hooks[0] as Dictionary)["apex"])
	var gdiag := _bbox(pts.slice(0, apex + 1)).size.length()
	var whole := float(_search(pts.slice(0, apex + 1), syms, opts, strict)["score"])
	var gain := 0.0
	var top := 0.0
	for k: float in _hook_deep:
		var at := _index_at(cum, cum[apex] - k * gdiag)
		if at < 4:
			return {}
		var sc := float(_search(pts.slice(0, at + 1), syms, opts, strict)["score"])
		gain += (sc - whole) / float(_hook_deep.size())
		top = maxf(top, sc)
	if gain < _hook_deep_gain or top < _mixture_floor:
		return {}
	var best := {}
	var best_sc := -INF
	for hy: Dictionary in hooks:
		var sc := float(_search(hy["gpts"], syms, opts, strict)["score"])
		if sc > best_sc:
			best_sc = sc
			best = hy
	return best


## Whether `ending` has power where this stroke was drawn (opts.forms).
func _has_power(ending: String) -> bool:
	return _forms.is_empty() or ending in _forms


## The angle between a tail's first-half and second-half chords (signed, degrees): a flick is straight (drawn flicks
## bend <= 14 deg), the last turn of a spiral swinging out bends 15-25.
static func _half_bend(t: PackedVector2Array) -> float:
	var n := t.size()
	if n < 3:
		return 0.0
	var cum := 0.0
	var tot := GlyphShapes.length(t)
	var m := 0
	for k in range(1, n):
		cum += t[k].distance_to(t[k - 1])
		if cum >= tot * 0.5:
			m = k
			break
	var a := t[m] - t[0]
	var b := t[n - 1] - t[m]
	if a.length_squared() < 1e-9 or b.length_squared() < 1e-9:
		return 0.0
	return rad_to_deg(a.angle_to(b))


## The whole part as the glyph (no ending): its reading, and without the small loops at its end when that matches
## clearly better. min_score > 0: only a reading at or above it counts (sr.label is "" below it).
func _burst(pts: PackedVector2Array, burst_loops: Dictionary, syms: Array, opts: Dictionary, strict: float, min_score: float) -> Dictionary:
	var sr0 := _search(pts, syms, opts, strict, [], -1, min_score)
	var best := {"kind": "burst", "cut": pts.size() - 1, "score": float(sr0["score"]), "sr": sr0, "ending": "burst", "p": 1.0,
		"charge": 0.0, "dir": Vector2.ZERO, "gpts": pts, "loops": 0}
	if int(burst_loops["loops"]) > 0:
		var srl := _search(burst_loops["pts"], syms, opts, strict, [], -1, maxf(min_score, float(sr0["score"]) + LOOP_KEEP_MARGIN))
		if srl["label"] != "" and float(srl["score"]) > float(sr0["score"]) + LOOP_KEEP_MARGIN:
			best["sr"] = srl
			best["score"] = float(srl["score"])
			best["gpts"] = burst_loops["pts"]
			best["loops"] = burst_loops["loops"]
	return best


## How much a cut's cue adds to its glyph's score (ending.bias x cue), less ending.closing_tail_penalty when its tail
## closes the glyph.
func _hyp_bonus(hy: Dictionary) -> float:
	var bonus := _bias * float(hy["cue"])
	if hy["closes"]:
		bonus -= _closing_pen
	return bonus


## The gain a cut needs beyond ending.min_gain: ending.nocue_gain x how little marks it, and once more when the part is
## a closed glyph drawn whole (unless a stop or a closing loop marks the cut).
func _hyp_extra(hy: Dictionary, closed_whole: bool) -> float:
	var extra := (1.0 - float(hy["cue"])) * _nocue_gain
	if closed_whole and hy["kind"] != "nova" and hy["kind"] != "stop":
		extra += _nocue_gain
	return extra


static func _note_alt(alts: Dictionary, label: String, sc: float) -> void:
	if sc > float(alts.get(label, -INF)):
		alts[label] = sc


func _finish_final(best: Dictionary, f: StrokeFeatures, k0: int, k1: int, inner_stops: Array, syms: Array, opts: Dictionary, strict: float) -> Dictionary:
	var sr: Dictionary = best["sr"]
	var gpts: PackedVector2Array = best["gpts"]
	var loops: int = int(best.get("loops", 0))
	# dots: stops inside the glyph portion; the stop right at the cut is the charge, not a dot
	var stops_g: Array = []
	var cut_k: int = k1
	if best["kind"] != "burst":
		var P := f.path(k0, k1)
		cut_k = int((P["ks"] as PackedInt32Array)[int(best["cut"])])
	for st: Dictionary in inner_stops:
		if int(st["k1"]) < cut_k - 1:
			stops_g.append(st)
	var g := _glyph(gpts, sr, syms, opts, strict, stops_g, 0)
	g.loops = loops + int(best.get("xloops", 0))
	last_debug["cut"] = best["kind"]
	var tail_pts := PackedVector2Array()
	if best["kind"] != "burst":
		var P2 := f.path(k0, k1)
		tail_pts = (P2["pts"] as PackedVector2Array).slice(int(best["cut"]))
	return {"glyph": g, "glyph_pts": gpts, "tail_pts": tail_pts, "ending": best["ending"], "ending_conf": clampf(float(best["p"]), 0.0, 1.0),
		"dir": best["dir"], "charge": best["charge"], "other": best.get("other", ""), "margin": best.get("margin", 1.0)}


## A Wall can cross the starting point a second time. If an earlier, weaker
## Orbit cut borrows the bottom of an already closed outline, the pen draws
## inside that outline, then sweeps clear of it. The sweep did not close it.
## Leave both readings in the ordinary comparison, including the Burst bar.
func _wall_exits_outline(hyps: Array, pts: PackedVector2Array, back: int) -> bool:
	var wall: Dictionary = hyps[0]
	var cut := int(wall["cut"])
	if back < 3 or cut <= back + 2 or wall["stop_cue"]:
		return false
	var rival := false
	for h: Dictionary in hyps:
		if h["ending"] != "orbit":
			continue
		if h["stop_cue"] or int(h["cut"]) >= back or float(h["cue"]) >= float(wall["cue"]):
			return false
		rival = true
	if not rival:
		return false
	return _sweeps_outside(pts, back, cut)


func _sweeps_outside(pts: PackedVector2Array, back: int, cut: int) -> bool:
	var outline := pts.slice(0, back + 1)
	var box := _bbox(outline)
	var margin := CLOSED_END_FRAC * box.size.length()
	if pts[-1].x >= box.position.x - margin and pts[-1].x <= box.end.x + margin:
		return false
	return _enclosed_frac(outline, pts.slice(back + 1, cut + 1), 0.0) == 1.0


## Does the tail close the glyph? The glyph ends away from its start and the tail, past its first fifth, comes back
## to that start, either straight across the glyph or turning there into a flick: then the "tail" holds the glyph's own
## closing line (an hourglass's last diagonal after the Z it begins with), and the cut scores
## ending.closing_tail_penalty less. may_end_there = false for a Wall, which is drawn back under the glyph and may end
## at its start (under a wave or a horseshoe) without closing it.
func _tail_closes(tail: PackedVector2Array, glyph: PackedVector2Array, gbox: Rect2, may_end_there: bool = true) -> bool:
	if tail.size() < 3 or glyph.is_empty():
		return false
	var lim := CLOSED_END_FRAC * gbox.size.length()
	var g0 := glyph[0]
	if tail[0].distance_to(g0) <= lim:
		return false
	var n := tail.size()
	var cum := PackedFloat32Array()
	cum.resize(n)
	for k in range(1, n):
		cum[k] = cum[k - 1] + tail[k].distance_to(tail[k - 1])
	var arc := cum[n - 1]
	# the tail point nearest the glyph's start (past the first fifth)
	var kb := -1
	var db := lim
	for k in range(1, n):
		if cum[k] >= 0.2 * arc and tail[k].distance_to(g0) < db:
			db = tail[k].distance_to(g0)
			kb = k
	if kb < 0:
		return false
	# a straight line back across the glyph from its end to its start, when that start is on the glyph's outside (a
	# corner, not a spiral's centre a flick may cross), closes it whether or not it turns there, and if it is no Wall,
	# even when it ends there (an hourglass drawn whole: its last diagonal crosses the Z it began with)
	var ends_there := arc - cum[kb] < 0.2 * arc
	var straight_back := tail[kb].distance_to(tail[0]) >= CLOSING_STRAIGHT * cum[kb]
	if straight_back and (may_end_there or not ends_there) and _on_outside(glyph, g0) and _crosses(tail.slice(0, kb + 1), glyph):
		return true
	# otherwise it closes the glyph only when it goes on and turns there into the flick: a line that only passes the
	# start on its way, or ends there (a Wall drawn back under a wave or a horseshoe), does not close it
	if ends_there:
		return false
	var w := TAIL_BEND_SPAN * arc
	var ia := kb
	while ia > 0 and cum[kb] - cum[ia] < w:
		ia -= 1
	var ib := kb
	while ib < n - 1 and cum[ib] - cum[kb] < w:
		ib += 1
	var d1 := tail[kb] - tail[ia]
	var d2 := tail[ib] - tail[kb]
	if d1.length_squared() < 1e-9 or d2.length_squared() < 1e-9:
		return false
	return absf(rad_to_deg(d1.angle_to(d2))) >= _tail_bend


## Is q on the outside of the line: at least OUTSIDE_FRAC of the farthest point's distance from
## the line's centre?
func _on_outside(pts: PackedVector2Array, q: Vector2) -> bool:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= float(pts.size())
	var rmax := 0.0
	for p in pts:
		rmax = maxf(rmax, p.distance_to(c))
	return q.distance_to(c) >= OUTSIDE_FRAC * rmax


## Does line a cross line b (away from a's first segment, which starts on b)?
func _crosses(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for i in range(1, a.size() - 1):
		for j in b.size() - 1:
			if Geometry2D.segment_intersects_segment(a[i], a[i + 1], b[j], b[j + 1]) != null:
				return true
	return false


## The first point, past half the line, where it comes back to its start (within CLOSED_END_FRAC of the size drawn
## so far): -1 if it never does.
func _return_to_start(pts: PackedVector2Array, cum: PackedFloat32Array, total: float) -> int:
	var n := pts.size()
	var lo := pts[0]
	var hi := pts[0]
	var found := -1
	var fd := INF
	for k in range(1, n - 2):
		lo = Vector2(minf(lo.x, pts[k].x), minf(lo.y, pts[k].y))
		hi = Vector2(maxf(hi.x, pts[k].x), maxf(hi.y, pts[k].y))
		if cum[k] < 0.5 * total or cum[k] > 0.95 * total:
			continue
		var d := pts[k].distance_to(pts[0])
		if d < CLOSED_END_FRAC * (hi - lo).length() and d < fd:
			found = k
			fd = d
		elif found >= 0:
			break
	return found


func _wall_after_loop(pts: PackedVector2Array) -> bool:
	var cut := _straight_run_before(pts, pts.size() - 1)
	if cut < 6:
		return false
	var run := pts[-1] - pts[cut]
	var loop := _bbox(pts.slice(0, cut + 1)).size
	if loop.x < 1.0 or loop.y < 1.0 or absf(run.x) < _wall_frac * loop.x:
		return false
	if absf(run.y) > absf(run.x) * tan(deg_to_rad(_wall_angle)):
		return false
	# A flat ring can end with a straight chord too. A Wall runs on
	# past the turn and leaves the putative ring wide open.
	var start := _loop_start(pts, _orb_sweep)
	if start < 0:
		return false
	if absf(pts[-1].x - pts[start].x) > _wall_frac * loop.x:
		return true
	# The last turn can start at the seam of a larger outline.
	# Require the entire intervening mark inside it and the full
	# horizontal flick to continue out past the outline.
	return start >= 6 and start + 6 < cut and pts[start].distance_to(pts[0]) < CLOSED_END_FRAC * loop.length() \
			and _sweeps_outside(pts, start, cut)


## A genuine charge separates the launch from the sign. The first
## moving sample can drift off the aim line as the hand accelerates.
## Trim that departure only when a fast, monotone flick continues at
## the same heading and still clears the ordinary length requirement.
func _after_hold(after: Dictionary, before: Dictionary, stroke: Stroke) -> Dictionary:
	var a: PackedVector2Array = after.pts
	var b: PackedVector2Array = before.pts
	var box := _bbox(b)
	var base := _classify_tail(a, b, box, stroke.caster_screen)
	if not base.is_empty() or a.size() < 6 or b.size() < 3:
		return base
	var dt: float = after.ts[-1] - after.ts[0]
	var time_drawn: float = before.ts[-1] - before.ts[0]
	var chord := a[-1] - a[0]
	# The velocity window can include several stationary samples before
	# the first step of a charged throw. Time the actual motion and keep
	# every moving point. A shallow bow goes out to one side and back
	# exactly once. A second sign, hook or tick must retain its own cut.
	var departure := 0
	while departure + 1 < a.size() and a[departure + 1].is_equal_approx(a[0]):
		departure += 1
	var moving_s: float = after.ts[-1] - after.ts[departure]
	if departure > 0 and a.size() - departure >= 6 and moving_s > 0.0 and time_drawn > 0.0 \
			and float(after.len) * time_drawn >= _jump * float(before.len) * moving_s \
			and chord.length() >= cos(deg_to_rad(_tail_curve)) * float(after.len) and _single_arc(a, departure, chord):
		var curved := _classify_tail(a, b, box, stroke.caster_screen, {"stop": true, "held_arc": true})
		if curved.get("ending", "") in FLICKS:
			return curved
	# A held push can have one short, off-axis step at lift-off. Keep
	# the full line and its speed test. A separate glyph must have room
	# for a real first leg, a corner or a later change of direction.
	if departure > 0 and a.size() - departure >= 7 and moving_s > 0.0 and time_drawn > 0.0 \
			and chord.length() * time_drawn >= _jump * float(before.len) * moving_s \
			and chord.length() >= cos(deg_to_rad(_tail_curve)) * float(after.len) and _bow_of(a) <= _bow * 2.0 / 3.0 \
			and absf(_half_bend(a)) < _tail_curve and _bend_of(a, after.len) < _corner:
		var first := a[departure + 1] - a[0]
		var run := a.slice(departure + 1)
		if first.length() < _tail_min * chord.length() and first.dot(chord) > 0.0 \
				and absf(rad_to_deg(first.angle_to(chord))) < _tail_bend \
				and absf(rad_to_deg(chord.angle_to(run[-1] - run[0]))) < 0.5 * _tail_curve \
				and _bend_of(run, GlyphShapes.length(run)) < 0.5 * _tail_bend:
			var line := _classify_tail(run, b, box, stroke.caster_screen)
			if line.get("ending", "") in FLICKS:
				return line
	if dt <= 0.0 or time_drawn <= 0.0 or chord.length() * time_drawn < _jump * float(before.len) * dt \
			or chord.length() < 0.95 * float(after.len) or _bow_of(a) > _bow or _bend_of(a, after.len) >= _tail_bend:
		return base
	for i in range(1, a.size() - 3):
		var depart := a[i] - a[0]
		var limit := 0.15 * chord.length()
		var core: PackedVector2Array
		if depart.length() > limit:
			# After a closed sign the first moving sample can cross the
			# trim limit. Measure to that point on the original segment,
			# leaving the rest of the segment in the flick.
			if b[-1].distance_to(b[0]) >= CLOSED_END_FRAC * box.size.length() \
					or not a[i - 1].is_equal_approx(a[0]) or depart.length() >= _tail_min * chord.length() \
					or depart.dot(chord) <= 0.0:
				break
			core = a.slice(i - 1)
			core[0] = a[0] + depart.normalized() * limit
		else:
			if depart.dot(chord) <= 0.0:
				continue
			core = a.slice(i)
		if absf(rad_to_deg(chord.angle_to(core[-1] - core[0]))) > _tail_curve * 0.5:
			continue
		var flick := _classify_tail(core, b, box, stroke.caster_screen)
		if flick.get("ending", "") in FLICKS:
			return flick
	return base


func _single_arc(a: PackedVector2Array, start: int, chord: Vector2) -> bool:
	var side := 0.0
	var back := false
	for i in range(start + 1, a.size()):
		var step := a[i] - a[i - 1]
		if step.dot(chord) <= 0.0 or absf(rad_to_deg(step.angle_to(chord))) >= 2.0 * _tail_curve:
			return false
		var offset := chord.cross(a[i] - a[start])
		if offset * side < 0.0 or (back and absf(offset) > absf(side)):
			return false
		if absf(offset) < absf(side):
			back = true
		side = offset
	return back


## Is everything after a long stop just an ending (so the stop was a charge, not a comma)?
func _is_tail_only(after: Dictionary, before: Dictionary, stroke: Stroke) -> bool:
	var tpts: PackedVector2Array = after["pts"]
	var gpts: PackedVector2Array = before["pts"]
	if tpts.size() < 2 or gpts.size() < 2:
		return tpts.size() < 2
	var gbox := _bbox(gpts)
	if float(after["len"]) < SETTLE_FRAC * stroke.screen_height():
		return true
	var ending := _after_hold(after, before, stroke)
	if not ending.is_empty():
		# A closed second glyph can itself look like a low ring. If the hand
		# then sweeps a full wall across it, keep the comma and let the normal
		# glyph and ending scorers decide. A curved return is still an Orbit.
		if ending.ending == "orbit" and _wall_after_loop(tpts):
			return false
		# A fast return across the foot of a finished angular glyph can
		# look like a loop around the preceding stroke. Let the regular
		# split search score both glyphs and the independent wall flick.
		if ending.ending == "orbit":
			var launch := _speed_jump(after.vs, after.cum, float(after.len))
			if launch > 0 and launch + 2 < tpts.size() and (tpts[-1].x - tpts[launch].x) * (tpts[launch].x - tpts[0].x) < 0.0:
				var written := tpts.slice(0, launch + 1)
				var box := _bbox(written)
				if _angular_z(written, box) and _classify_tail(tpts.slice(launch), written, box, stroke.caster_screen).get("ending", "") == "wall":
					return false
		return true
	# Match the clearance required by _final_with_charge. An inner outline
	# that would fail there must keep its comma and be read as a glyph.
	return _held_nova(tpts, gpts) and _clears(tpts, gbox)


## A closing loop around the glyph, joined across a long hold.
func _held_nova(tpts: PackedVector2Array, gpts: PackedVector2Array) -> bool:
	if tpts.size() < 3 or gpts.size() < 2:
		return false
	var both := gpts.duplicate()
	both.append_array(tpts)
	var cum := PackedFloat32Array()
	var acc := 0.0
	for k in both.size():
		if k > 0:
			acc += both[k].distance_to(both[k - 1])
		cum.append(acc)
	var nv := _nova_cut(both, cum, acc)
	if nv.is_empty() or not _encloses(tpts, gpts):
		return false
	if int(nv[-1]) <= gpts.size() + 2:
		return true
	# The last candidate can be the midpoint of two cuts on an overlapping ring.
	# The hand can also travel out to the rim after the pause. Accept a candidate
	# in the same leading fifth allowed by _clears only when the tail itself
	# completes a turn. Never borrow rotation from the preceding glyph.
	if int(nv.min()) > gpts.size() + tpts.size() / 5:
		return false
	return _final_loop(tpts, NOVA_FINAL_LOOP_DEG) >= 0 and _clears(tpts, _bbox(gpts))


# =====================================================================================================================
# tails

## Classify a tail by its geometry (data/endings.json rules). {} = not an ending.
## cue: what marks the cut ({stop, loop: a closing modifier loop, glyph_speed, vs: the tail's pen speeds}); empty = the
## tail follows a long stop (the stop is its cue).
## Returns {ending, straight 0..1, len 0..1, dir} (+ mark: apex; tether: lead_end, loops; orbit: cue_floor)
func _classify_tail(tail: PackedVector2Array, glyph: PackedVector2Array, gbox: Rect2, caster: Vector2, cue: Dictionary = {}) -> Dictionary:
	if tail.size() < 2:
		return {}
	var gdiag := maxf(gbox.size.length(), 1.0)
	var chord := tail[tail.size() - 1] - tail[0]
	var arc := GlyphShapes.length(tail)
	if arc <= 0.0:
		return {}
	var after_stop := cue.is_empty() or bool(cue.get("stop", false))
	# a tail that ends in a closed loop: a ring under the glyph (orbit) or a lasso (tether); else it goes on below (a
	# small curl at a flick's end is no loop)
	if tail.size() >= 8 and _final_loop(tail, minf(_teth_sweep, _orb_sweep)) >= 0:
		var orb := _orbit_of(tail, glyph, gbox)
		if not orb.is_empty():
			return orb
		var teth := _tether_of(tail, glyph, gdiag, cue, after_stop)
		if not teth.is_empty():
			return teth
	var straight := chord.length() / arc
	# hook: out along the first direction, then back (imbue)
	var min_out := _imbue_out * gdiag
	var d0 := (tail[mini(tail.size() - 1, maxi(2, tail.size() / 5))] - tail[0])
	# After a long hold the speed window can include repeated still positions
	# at the front of a fast hook. Only recover a missing initial direction.
	# Use the first point far enough out to form its short leg, keeping the
	# original stroke, turn, two straight legs and projected caster aim below.
	if cue.is_empty() and d0.length() <= 1e-6:
		for k in range(1, tail.size() - 2):
			var reach := tail[k] - tail[0]
			if reach.length() >= min_out:
				d0 = reach
				break
	if d0.length() > 1e-6:
		var apex := 0
		var best := -INF
		var dn := d0.normalized()
		for k in tail.size():
			var pr := (tail[k] - tail[0]).dot(dn)
			if pr > best:
				best = pr
				apex = k
		if cue.get("split_tip", false):
			# Both samples must be at the bend and
			# the measured return from the first must already be straight.
			if apex < 3 or apex + 3 >= tail.size() or best <= 0.0 \
					or best - (tail[apex - 1] - tail[0]).dot(dn) > _bow * best \
					or tail[apex - 1].distance_to(tail[0]) < _tail_min * gdiag \
					or _bow_of(tail.slice(apex - 1)) > _bow:
				return {}
			apex -= 1
		if apex > 0 and apex < tail.size() - 2:
			var a_vec := tail[apex] - tail[0]
			var b_vec := tail[tail.size() - 1] - tail[apex]
			var turn := rad_to_deg(absf(a_vec.angle_to(b_vec)))
			# both legs of the hook are flicks (straight): a coil of the glyph that comes round is not a hook
			var legs_straight := _bow_of(tail.slice(0, apex + 1)) <= _bow * 2.0 and _bow_of(tail.slice(apex)) <= _bow * 2.0
			# The wrist can round the tip of the U. Allow one turning sample
			# only after a full outward flick and a clean return. A short
			# curl on a glyph followed by a straight Rune is too short.
			var rounded := false
			if not legs_straight and not cue.is_empty() and apex >= 3 and turn >= _imbue_turn \
					and _has_power("imbue") and a_vec.length() >= _tail_min * gdiag and _bow_of(tail.slice(apex)) <= _bow:
				var out_run := tail[apex - 1] - tail[0]
				rounded = out_run.dot(a_vec) >= 0.6 * a_vec.length_squared() and _bow_of(tail.slice(0, apex)) <= _bow \
						and rad_to_deg(absf(out_run.angle_to(b_vec))) >= _imbue_turn
				# A fast, round wrist can take two samples to turn back.
				# Both must keep moving towards the tip. Keep the straight
				# outward chord and the same return checks as a one-step bend.
				if not rounded and cue.get("fast_fold", false) and apex >= 4:
					var launch := tail[apex - 2] - tail[0]
					var along := launch.dot(a_vec)
					rounded = along >= 0.6 * a_vec.length_squared() and along < out_run.dot(a_vec) \
							and _bow_of(tail.slice(0, apex - 1)) <= _bow \
							and rad_to_deg(absf(launch.angle_to(b_vec))) >= _imbue_turn
			# and a hook is a mark after the glyph, never as big as the glyph: a second glyph after a comma (a horseshoe, a
			# C) or a Z's diagonal and last bar are not hooks
			var limit := _imbue_size * gdiag
			var small := _bbox(tail).size.length() <= limit
			# The diagonal of the box can exceed both actual legs of a
			# slanted hook. Only after closing the same sign at two cuts,
			# allow a corner's width of overhang with two straight legs.
			# _closed_hook still requires agreement and a weaker Rune.
			if not small and cue.get("after_closure", false) and apex >= 2 and apex + 3 < tail.size() \
					and maxf(a_vec.length(), b_vec.length()) <= limit and _bbox(tail).size.length() <= (1.0 + _bow) * limit:
				small = _bow_of(tail.slice(0, apex + 1)) <= _bow and _bow_of(tail.slice(apex)) <= _bow
			if not small and cue.get("quick_return", false) and legs_straight and _bbox(tail).size.length() <= (1.0 + _bow) * limit:
				small = a_vec.length() <= limit and b_vec.length() <= (1.0 + _bow * 0.5) * limit and _bow_of(tail.slice(apex)) <= _bow
			if small and (legs_straight or rounded) and turn >= _imbue_turn and b_vec.length() >= _tail_min * gdiag * 0.8 and a_vec.length() >= min_out:
				var to_caster := caster - tail[apex]
				var aim := rad_to_deg(absf(b_vec.angle_to(to_caster)))
				# The wrist sometimes trails straight down at the end of a
				# return that started towards the caster. Require a real hook
				# and a sustained heading on its first third. A straight Rune
				# or one stray sample cannot supply either piece of evidence.
				if aim > _imbue_aim and aim <= _imbue_aim + rad_to_deg(atan(_bow * 0.5)) and _has_power("imbue"):
					for j in range(apex + 1, tail.size() - 1):
						var lead := tail[j] - tail[apex]
						if lead.dot(b_vec) < b_vec.length_squared() / 3.0:
							continue
						if j >= apex + 2 and lead.dot(b_vec) <= b_vec.length_squared() * 0.6:
							var blended := b_vec.normalized() * 2.0 + lead.normalized()
							# Blending can include the last sample of the outgoing leg.
							# On a quick hook, keep the original heading available
							# for the straight return test below.
							var blended_aim := rad_to_deg(absf(blended.angle_to(to_caster)))
							aim = minf(aim, blended_aim) if cue.get("quick_return", false) else blended_aim
							# Use the measured heading over the opening third of a fast,
							# straight return when the wrist drifts on release.
							if cue.get("paired_flick", false) and legs_straight:
								aim = minf(aim, rad_to_deg(absf(lead.angle_to(to_caster))))
						break
				# The sampled tip can straddle the turn. Accept the direction
				# after that corner only for a long, straight return already
				# close to the caster. Do not turn a straight Rune into a hook.
				if aim > _imbue_aim and aim <= _imbue_aim + rad_to_deg(atan(_bow)) and _has_power("imbue") and tail.size() >= apex + 5:
					var leg := tail.slice(apex + 1)
					var back := leg[-1] - leg[0]
					if back.dot(b_vec) >= 0.75 * b_vec.length_squared() and _bow_of(leg) <= _bow and rad_to_deg(absf(a_vec.angle_to(back))) >= _imbue_turn:
						aim = rad_to_deg(absf(back.angle_to(caster - leg[0])))
						# Removing the turn sample cleans the heading, but the
						# hand turned at the apex. Keep the original aim cone.
						if (cue.get("turn_origin", false) and apex == 2 and aim > _imbue_aim
								and aim <= _imbue_aim + rad_to_deg(atan(_bow * 0.5))
								and _bow_of(tail.slice(0, apex + 1)) <= _bow
								and rad_to_deg(absf(back.angle_to(to_caster))) <= _imbue_aim):
							return {"ending": "imbue", "pivot": true, "apex": apex, "straight": 1.0,
								"len": clampf(back.length() / (0.5 * gdiag), 0.0, 1.0), "dir": back.normalized()}
				# (where an imbue has no power, only a hook with a long way back is one)
				if aim <= _imbue_aim and (_has_power("imbue") or b_vec.length() >= _core_hook * gdiag):
					return {"ending": "imbue", "rounded": rounded, "apex": apex, "straight": 1.0, "len": clampf(b_vec.length() / (0.5 * gdiag), 0.0, 1.0), "dir": b_vec.normalized()}
	# the tick (mark): after the hook, before the straight flicks
	var mk := _mark_of(tail, glyph, gdiag, cue, after_stop)
	if not mk.is_empty():
		return mk
	# a fast flick springs back a little at its end: the straight tests read it without that
	var spring := _recoil_at(tail)
	if spring > 0:
		tail = tail.slice(0, spring + 1)
		chord = tail[tail.size() - 1] - tail[0]
		arc = GlyphShapes.length(tail)
		straight = chord.length() / maxf(arc, 1e-6)
	if straight < _straight or _bow_of(tail) > _bow:
		return {}
	# a flick is one straight stroke: a corner inside it means the tail still holds the glyph's own last line (an
	# hourglass cut after its Z, the closing diagonal and the flick taken together for one "straight" tail)
	if _bend_of(tail, arc) >= _tail_bend:
		return {}
	# nor a curve: the outer end of a spiral swinging out is the spiral's own line, however straight its chord looks
	var curve := absf(_half_bend(tail))
	if curve >= _tail_curve and not (cue.get("held_arc", false) and curve < _tail_bend):
		# Only a separate, held finish has an unambiguous start. Allow
		# a little drift across its halves if the whole line stays flat.
		if not cue.is_empty() or straight < 0.9 or curve >= _tail_bend \
				or _bow_of(tail) > _bow * 2.0 / 3.0 or _bend_of(tail, arc) >= _tail_bend * 0.5:
			return {}
	var length := chord.length()
	var ang := rad_to_deg(atan2(-chord.y, chord.x))
	var ending := "bolt"
	if absf(ang) <= _wall_angle or absf(ang) >= 180.0 - _wall_angle:
		if length >= _wall_frac * gbox.size.x and length >= _tail_min * gdiag:
			ending = "wall"
		elif length < _tail_min * gdiag:
			return {}
	elif absf(ang + 90.0) <= (_cone if _has_power("rune") else _core):
		ending = "rune"
	elif absf(ang - 90.0) <= (_cone if _has_power("raise") else _core):
		ending = "raise"
	if length < _tail_min * gdiag:
		return {}
	return {"ending": ending, "straight": clampf((straight - _straight) / maxf(1.0 - _straight, 0.01) * 1.5, 0.0, 1.0),
		"len": clampf(length / (0.5 * gdiag), 0.0, 1.0), "dir": chord.normalized()}


# --- the designed endings (mark, tether, orbit) ------------------------------------------------------------------

## A short tail still bends in the same direction as the last two turns.
## A straight extension or a real kink at the join keeps its ordinary vote.
func _coil_continues(pts: PackedVector2Array, cut: int, feat: PackedFloat32Array) -> bool:
	var turn := float(feat[GlyphStructure.F_TURN])
	if absf(turn) < 2.0 * NOVA_FINAL_LOOP_DEG or float(feat[GlyphStructure.F_ABS]) - absf(turn) > RUN_TURN_DEG:
		return false
	var half := floori((pts.size() - 1 - cut) * 0.5)
	if half < 2 or cut < half:
		return false
	var a := pts[cut] - pts[cut - half]
	var b := pts[cut + half] - pts[cut]
	var c := pts[-1] - pts[cut + half]
	var join := signf(turn) * rad_to_deg(a.angle_to(b))
	var bend := signf(turn) * rad_to_deg(b.angle_to(c))
	return join > 0.0 and join < _corner and bend > LOOP_CURVE_DEG * 0.5 and bend < _corner


## The gain in score a straight flick needs over the whole part read as one glyph (_final_part: conf0), before the
## whole's own score is weighed in. A flick is told from a glyph's own last line by how far it leaves the glyph
## (ending.strong_exit), how much faster it is drawn (strong_speed) and how long it is against the glyph (strong_len):
## each lowers the bar. INF: not a straight flick.
func _flick_need(ending: String, tail: PackedVector2Array, gbox: Rect2, speed_cue: float) -> float:
	if ending not in FLICKS:
		return INF
	var gdiag := maxf(gbox.size.length(), 1.0)
	var out := 0.0
	for p in tail:
		out = maxf(out, maxf(maxf(gbox.position.x - p.x, p.x - gbox.end.x), maxf(gbox.position.y - p.y, p.y - gbox.end.y)))
	var length := tail[0].distance_to(tail[tail.size() - 1])
	return float(_strong["base"]) - float(_strong["exit"]) * minf(out / gdiag, 0.3) - float(_strong["speed"]) * speed_cue \
		- float(_strong["len"]) * minf(length / gdiag, 0.8)


## Where a flick's recoil starts: the point after which a short last stretch turns away from the line that led into it
## (-1: none). It is at most ending.recoil_max_frac of the straight line before it and ending.recoil_max_h of the screen height,
## and it turns by ending.recoil_min_turn_deg or more. An imbue's way back is longer than that.
func _recoil_at(pts: PackedVector2Array) -> int:
	var n := pts.size()
	var end := pts[n - 1]
	var most := _recoil_max_h * READ_H
	var back := 0.0
	var found := -1
	for k in range(n - 2, 1, -1):
		back += pts[k].distance_to(pts[k + 1])
		if back > most:
			break
		var out := end - pts[k]
		# the way in: the stretch before k, long enough for the spring to be small beside it
		var need := back / _recoil_max
		var j := k
		var way := 0.0
		while j > 0 and way < need:
			way += pts[j].distance_to(pts[j - 1])
			j -= 1
		if way < need * 0.98:
			break
		var into := pts[k] - pts[j]
		if into.length() < way * 0.9 or out.length() < 1e-6:
			continue
		if absf(rad_to_deg(into.angle_to(out))) >= _recoil_turn:
			found = k
	return found


## Does a drawn glyph end going down (screen y down)? Its last ending.down_end_frac of length runs more than
## ending.down_end_deg below the horizontal. Decided from the stroke as drawn, never from a list of symbols, so a reversed
## or mirrored glyph counts as it ends (StrokeSynth uses the same rule to teach the stop before a tick).
static func ends_going_down(glyph: PackedVector2Array) -> bool:
	var n := glyph.size()
	if n < 3:
		return false
	var total := GlyphShapes.length(glyph)
	var want := total * Tuning.f("ending.down_end_frac")
	var acc := 0.0
	var k := n - 1
	while k > 0 and acc < want:
		acc += glyph[k].distance_to(glyph[k - 1])
		k -= 1
	var v := glyph[n - 1] - glyph[k]
	if v.length_squared() < 1e-9:
		return false
	var below := rad_to_deg(atan2(v.y, absf(v.x)))
	return below > Tuning.f("ending.down_end_deg")


## The unwrapped direction (degrees) of a path's smoothed tangent (central differences p[k+1] - p[k-1]), one per point.
static func _tangent_angles(pts: PackedVector2Array) -> PackedFloat32Array:
	var n := pts.size()
	var out := PackedFloat32Array()
	out.resize(n)
	var prev := 0.0
	var have := false
	for k in n:
		var d := pts[mini(n - 1, k + 1)] - pts[maxi(0, k - 1)]
		if d.length_squared() > 1e-6:
			var a := rad_to_deg(d.angle())
			if have:
				a = prev + wrapf(a - prev, -180.0, 180.0)
			prev = a
			have = true
		out[k] = prev
	# points before the first real direction take it
	var first := 0
	while first < n - 1 and (pts[mini(n - 1, first + 1)] - pts[maxi(0, first - 1)]).length_squared() <= 1e-6:
		first += 1
	for k in first:
		out[k] = out[first]
	return out


## The last index from which the path turns at least `need` degrees (net, signed) to its end: walking back from the
## end. -1 if it never does.
static func _final_loop(pts: PackedVector2Array, need: float) -> int:
	var a := _tangent_angles(pts)
	var n := a.size()
	if n < 4:
		return -1
	var last := a[n - 1]
	for k in range(n - 2, -1, -1):
		if absf(last - a[k]) >= need:
			return k
	return -1


## Where the final loop begins: from the point where its turning reaches `need`, back while the pen still curves.
static func _loop_start(pts: PackedVector2Array, need: float) -> int:
	var k := _final_loop(pts, need)
	if k < 0:
		return -1
	var a := _tangent_angles(pts)
	var j := k
	while j > LOOP_CURVE_STEPS and absf(a[j] - a[j - LOOP_CURVE_STEPS]) > LOOP_CURVE_DEG:
		j -= 1
	return j


## The designed endings' own cuts on a final part: the lasso's lead start, the ring's start (and the cut before its
## lead), the tick's dip start. [{cut, kind}]
func _form_cuts(pts: PackedVector2Array) -> Array:
	var out: Array = []
	var n := pts.size()
	if n < 8:
		return out
	var kl := _loop_start(pts, _teth_sweep)
	if kl > 3:
		var j := _run_back(pts, kl)
		if j > 0:
			out.append({"cut": j, "kind": "lasso"})
			if j + 2 < kl:
				out.append({"cut": j + 2, "kind": "lasso"})
		out.append({"cut": kl, "kind": "loop"})
	if debug:
		last_debug["lasso_cut"] = "%d -> %d of %d" % [kl, _run_back(pts, kl) if kl > 3 else -1, n]
	var ko := _loop_start(pts, _orb_sweep)
	if ko > 3 and ko != kl:
		out.append({"cut": ko, "kind": "loop"})
		var j2 := _run_back(pts, ko)
		if j2 > 0:
			out.append({"cut": j2, "kind": "loop"})
	# the tick: the straight rise that ends the stroke, the straight dip before it; its corner: the start of the stroke's last straight run (the rise), or the lowest point of the stroke's last
	# TICK_SEARCH_FRAC of length (a rise whose start the run-back misses, as after a modifier loop's closing)
	var total := GlyphShapes.length(pts)
	var acc := 0.0
	var low := -1
	for k in range(n - 2, 0, -1):
		acc += pts[k + 1].distance_to(pts[k])
		if acc > TICK_SEARCH_FRAC * total:
			break
		if k < n - 3 and (low < 0 or pts[k].y > pts[low].y):
			low = k
	var seen := {}
	for r0: int in [_run_back(pts, n - 1), low]:
		if r0 <= 2 or seen.has(r0) or pts[r0].y - pts[n - 1].y <= 0.25 * pts[r0].distance_to(pts[n - 1]):
			continue
		seen[r0] = true
		var d0 := _run_back(pts, r0)
		if d0 > 0:
			for c: int in [d0, d0 + 1, d0 - 1]:
				if c > 0 and c < r0 - 1:
					out.append({"cut": c, "kind": "tick"})
	return out


## Back from index `ia` while the pen keeps going the way it came into ia (each 3-sample step within RUN_TURN_DEG of
## the run's last direction): the start of the straight run that ends there. Unlike _straight_run_before it stops at a
## reversal (a lead flicked straight back along the glyph's last line is a run of its own). -1 if none.
func _run_back(pts: PackedVector2Array, ia: int) -> int:
	if ia < 4:
		return -1
	# chords span at least 3 samples and RUN_CHORD_FRAC of the part's size, so the dense jitter of a slowing pen (into a
	# stop or a corner) does not read as a turn
	var minlen := RUN_CHORD_FRAC * _bbox(pts.slice(0, ia + 1)).size.length()
	var ib := _chord_back(pts, ia, minlen)
	if ib < 0:
		return -1
	var dr := pts[ia] - pts[ib]
	if dr.length_squared() < 1e-6:
		return -1
	var start := ia - 2
	var j := ia
	while j > 3:
		var jb := _chord_back(pts, j, minlen)
		if jb < 0:
			break
		var d := pts[j] - pts[jb]
		if d.length_squared() > 1e-6 and rad_to_deg(absf(d.angle_to(dr))) > RUN_TURN_DEG:
			break
		# the last chord still on the run's line: the run starts at its back end
		start = mini(start, jb)
		j -= 1
	return start


## The index of the first point at least 3 samples and minlen back from j along the line (-1 when none).
static func _chord_back(pts: PackedVector2Array, j: int, minlen: float) -> int:
	var k := j - 3
	while k >= 0:
		if pts[j].distance_to(pts[k]) >= minlen:
			return k
		k -= 1
	return -1


## A ring under the glyph (orbit): the final loop (turning >= ending.orbit_sweep_deg) is flat (height / width <=
## ending.orbit_max_aspect), wide (>= ending.orbit_min_width_frac x the glyph's diagonal; gamepad
## ending.orbit_min_width_gamepad_frac), its centre >= ending.orbit_below_frac x the diagonal below the glyph's centre, it
## starts within ending.orbit_lead_max_frac x the diagonal below the glyph's box and holds <= ending.orbit_max_enclose_frac
## of the glyph's points.
func _orbit_of(tail: PackedVector2Array, glyph: PackedVector2Array, gbox: Rect2) -> Dictionary:
	var k := _loop_start(tail, _orb_sweep)
	if k < 0 or tail.size() - k < 6:
		return _why_not("orbit", "no ring")
	var ring := tail.slice(k)
	var rb := _bbox(ring)
	var gdiag := maxf(gbox.size.length(), 1.0)
	var w := rb.size.x
	if w < (_orb_width_gp if _gamepad else _orb_width) * gdiag or rb.size.y > _orb_aspect * w:
		return _why_not("orbit", "width %.2f aspect %.2f" % [w / gdiag, rb.size.y / maxf(w, 1e-6)])
	# A retraced straight line can add up to a full turn from two reversals.
	# A real orbit sweeps out area even when drawn very flat. Test only the
	# candidate ring, relative to its own box, independent of scale or sense.
	if rb.size.y < w * 0.16:
		var twice_area := 0.0
		for i in range(1, ring.size()):
			twice_area += (ring[i - 1] - ring[0]).cross(ring[i] - ring[0])
		if absf(twice_area) <= rb.get_area() * 0.50:
			return _why_not("orbit", "retraced line")
	if rb.get_center().y < gbox.get_center().y + _orb_below * gdiag:
		return _why_not("orbit", "below %.2f" % ((rb.get_center().y - gbox.get_center().y) / gdiag))
	if ring[0].y > gbox.end.y + _orb_lead * gdiag:
		return _why_not("orbit", "lead %.2f" % ((ring[0].y - gbox.end.y) / gdiag))
	if _enclosed_frac(ring, glyph, 0.0) > _orb_enclose:
		return _why_not("orbit", "encloses %.2f" % _enclosed_frac(ring, glyph, 0.0))
	return {"ending": "orbit", "straight": 1.0, "len": 1.0, "dir": Vector2.ZERO, "cue_floor": _closing_cue}


## A lasso (tether): a straight lead (its first ending.tether_lead_core share runs >= ending.tail_straightness, bow <= 2 x
## ending.tail_max_bow, length >= ending.tail_min_frac x the glyph's diagonal) whose start has a cue (a stop, a closing
## modifier loop, a speed-up >= ending.speed_jump, or a corner >= ending.corner_deg), then one closed loop (turning >=
## ending.tether_loop_sweep_deg) at its tip: widest side between ending.tether_loop_min_frac x the diagonal (gamepad: x
## casting.gamepad_threshold_scale) and min(ending.tether_loop_max_frac x the lead, ending.tether_loop_max_abs_frac x the
## diagonal), short / long side >= ending.tether_loop_min_aspect, its centre >= ending.tether_tip_frac x the lead from
## the lead's start. A loop that turns a further 360 deg is one duration loop more (loops: 1).
func _tether_of(tail: PackedVector2Array, glyph: PackedVector2Array, gdiag: float, cue: Dictionary, after_stop: bool) -> Dictionary:
	var k := _loop_start(tail, _teth_sweep)
	if k <= 3:
		return _why_not("tether", "if k <= 3:")
	var lead := tail.slice(0, k + 1)
	var loop := tail.slice(k)
	var L := lead[lead.size() - 1].distance_to(lead[0])
	if L < _tail_min * gdiag:
		return _why_not("tether", "lead %.2f" % (L / gdiag))
	# the lead's core (its first ending.tether_lead_core of length): straight and not bowed
	var larc := GlyphShapes.length(lead)
	var acc := 0.0
	var ce := lead.size() - 1
	for i in range(1, lead.size()):
		acc += lead[i].distance_to(lead[i - 1])
		if acc >= _teth_core * larc:
			ce = i
			break
	var core := lead.slice(0, maxi(ce, 2) + 1)
	var carc := GlyphShapes.length(core)
	if carc <= 0.0 or core[core.size() - 1].distance_to(core[0]) / carc < _straight or _bow_of(core) > 2.0 * _bow:
		return _why_not("tether", "core straight %.2f bow %.2f" % [core[core.size() - 1].distance_to(core[0]) / maxf(carc, 1e-6), _bow_of(core)])
	var lb := _bbox(loop)
	var dl := maxf(lb.size.x, lb.size.y)
	var asp := minf(lb.size.x, lb.size.y) / maxf(dl, 1e-6)
	var lmin := _teth_loop_min * gdiag * (Tuning.f("casting.gamepad_threshold_scale") if _gamepad else 1.0)
	if dl < lmin or dl > minf(_teth_loop_max * L, _teth_loop_abs * gdiag) or asp < _teth_aspect:
		return _why_not("tether", "loop %.2f (min %.2f max %.2f) asp %.2f L %.2f" % [dl / gdiag, lmin / gdiag, minf(_teth_loop_max * L, _teth_loop_abs * gdiag) / gdiag, asp, L / gdiag])
	var lc := Vector2.ZERO
	for p in loop:
		lc += p
	lc /= float(loop.size())
	if lc.distance_to(lead[0]) < _teth_tip * L:
		return _why_not("tether", "if lc.distance_to(lead[0]) < _teth_tip * L:")
	# the cue at the lead's start
	var ok := after_stop or bool(cue.get("loop", false))
	var kink := _turn_into(glyph, lead[mini(lead.size() - 1, 3)] - lead[0], gdiag)
	if not ok:
		ok = kink >= _corner
	if not ok:
		ok = _speed_ratio(cue, 0, k) >= _jump
	if not ok:
		return _why_not("tether", "no cue kink %.0f speed %.2f" % [kink, _speed_ratio(cue, 0, k)])
	var a := _tangent_angles(loop)
	var extra := 1 if absf(a[a.size() - 1] - a[0]) >= _teth_sweep + 360.0 else 0
	return {"ending": "tether", "straight": 1.0, "len": clampf(L / (0.5 * gdiag), 0.0, 1.0), "dir": (lead[lead.size() - 1] - lead[0]).normalized(),
		"lead_end": k, "loops": extra, "cue_loop": bool(cue.get("loop", false)), "kink": kink}


## A tick (mark): its corner is the tail's lowest point; dip (cut to corner) and rise (corner to end) are straight (bow <=
## 2 x ending.tail_max_bow); the turn between them is ending.mark_turn_min_deg .. ending.mark_turn_max_deg
## (ending.mark_turn_max_steep_deg when the rise is steeper than ending.mark_steep_rise_deg; no cap below
## ending.mark_turn_cap_rise_deg, where no Raise can be); the dip runs within ending.mark_dip_cone_deg of straight down,
## is ending.mark_dip_ratio .. ending.mark_dip_max_ratio x the rise and ending.mark_dip_min_frac .. ending.mark_dip_max_frac
## x the glyph's diagonal; the rise climbs ending.mark_rise_min_deg .. ending.mark_rise_max_deg either side and is >=
## ending.tail_min_frac x the diagonal; the tick is <= ending.mark_max_size_frac x the diagonal. The dip's own cue: a stop,
## a closing modifier loop, a speed-up >= ending.speed_jump or a kink >= ending.mark_dip_kink_deg against the glyph's
## last ending.mark_pre_dir_frac x its diagonal; after a glyph that ends going down only the stop or the loop.
func _mark_of(tail: PackedVector2Array, glyph: PackedVector2Array, gdiag: float, cue: Dictionary, after_stop: bool) -> Dictionary:
	var n := tail.size()
	if n < 6:
		return _why_not("mark", "if n < 6:")
	var apex := 0
	for k in n:
		if tail[k].y > tail[apex].y:
			apex = k
	if apex <= 1 or apex >= n - 2:
		return _why_not("mark", "if apex <= 1 or apex >= n - 2:")
	var a := tail[apex] - tail[0]
	var b := tail[n - 1] - tail[apex]
	var la := a.length()
	var lb := b.length()
	if la < 1e-6 or lb < 1e-6:
		return _why_not("mark", "if la < 1e-6 or lb < 1e-6:")
	if _bbox(tail).size.length() > _mark_size * gdiag:
		return _why_not("mark", "if _bbox(tail).size.length() > _mark_size * gdiag:")
	if lb < _tail_min * gdiag or la < _mark_dip_min * gdiag or la > _mark_dip_max * gdiag:
		return _why_not("mark", "lengths la=%.2f lb=%.2f (x g)" % [la / gdiag, lb / gdiag])
	if not _has_power("mark") and lb < _core_tick * la:
		return _why_not("mark", "no power here, and not plainly a tick")
	if la < _mark_dip_ratio * lb or la > _mark_dip_max_ratio * lb:
		return _why_not("mark", "ratio la/lb=%.2f" % (la / lb))
	var ra := rad_to_deg(atan2(-b.y, b.x))
	if not ((ra >= _mark_rise_min and ra <= _mark_rise_max) or (ra >= 180.0 - _mark_rise_max and ra <= 180.0 - _mark_rise_min)):
		return _why_not("mark", "rise %.0f" % ra)
	var elev := ra if ra <= 90.0 else 180.0 - ra
	var tmax := 180.0
	if elev > _mark_steep_rise:
		tmax = _mark_turn_max_steep
	elif elev > _mark_cap_rise:
		tmax = _mark_turn_max
	var tn := rad_to_deg(absf(a.angle_to(b)))
	if tn < _mark_turn_min or tn > tmax:
		return _why_not("mark", "turn %.0f (max %.0f)" % [tn, tmax])
	if rad_to_deg(absf(a.angle_to(Vector2.DOWN))) > _mark_dip_cone:
		return _why_not("mark", "dip cone %.0f" % rad_to_deg(absf(a.angle_to(Vector2.DOWN))))
	if _bow_of(tail.slice(0, apex + 1)) > 2.0 * _bow or _bow_of(tail.slice(apex)) > 2.0 * _bow:
		return _why_not("mark", "bow %.2f %.2f" % [_bow_of(tail.slice(0, apex + 1)), _bow_of(tail.slice(apex))])
	# the dip"s own cue
	var ok := after_stop or bool(cue.get("loop", false))
	if not ok and not ends_going_down(glyph):
		ok = _turn_into(glyph, a, gdiag) >= _mark_kink or _speed_ratio(cue, 0, n - 1) >= _jump
	if not ok:
		return _why_not("mark", "no cue (down end %s, kink %.0f, speed %.2f)" % [ends_going_down(glyph), _turn_into(glyph, a, gdiag), _speed_ratio(cue, 0, n - 1)])
	var out := {"ending": "mark", "straight": 1.0, "len": clampf(lb / (0.5 * gdiag), 0.0, 1.0), "dir": b.normalized(), "apex": apex,
		"cue_loop": bool(cue.get("loop", false)), "kink": _turn_into(glyph, a, gdiag)}
	# a plain tick marks its own cut, as a closing loop does: a sharp corner and a rise longer than the dip
	if tn >= _tick_clear_turn and lb >= _tick_clear_ratio * la:
		out["cue_floor"] = _lead_cue
	return out


## Debug only: note why a tail is not a designed ending (last_debug["why"]), and return {}.
func _why_not(ending: String, why: String) -> Dictionary:
	if debug:
		if not last_debug.has("why"):
			last_debug["why"] = []
		(last_debug["why"] as Array).append("%s %s: %s" % [_why_tag, ending, why])
	return {}


## The turn (degrees) from the glyph's last direction (over its last ending.mark_pre_dir_frac x its diagonal) into d.
func _turn_into(glyph: PackedVector2Array, d: Vector2, gdiag: float) -> float:
	var n := glyph.size()
	if n < 2 or d.length_squared() < 1e-9:
		return 0.0
	var want := _mark_pre_dir * gdiag
	var acc := 0.0
	var k := n - 1
	while k > 0 and acc < want:
		acc += glyph[k].distance_to(glyph[k - 1])
		k -= 1
	var pre := glyph[n - 1] - glyph[k]
	if pre.length_squared() < 1e-9:
		return 0.0
	return rad_to_deg(absf(pre.angle_to(d)))


## The tail's peak pen speed over [a, b] (its own indices) over the glyph's median speed: a flick's speed-up (a short
## lead has few samples, and the speed window blurs them into the slower glyph and loop around it); 0 when unknown.
static func _speed_ratio(cue: Dictionary, a: int, b: int) -> float:
	var gs: float = float(cue.get("glyph_speed", 0.0))
	if gs <= 0.0 or not cue.has("vs"):
		return 0.0
	var vs: PackedFloat32Array = cue["vs"]
	var m := 0.0
	for k in range(maxi(0, a), mini(vs.size() - 1, b) + 1):
		m = maxf(m, vs[k])
	return m / gs


## Fraction of the glyph's points inside the closed loop, a point within margin px of the loop's line counting too.
func _enclosed_frac(loop: PackedVector2Array, glyph: PackedVector2Array, margin: float) -> float:
	if loop.size() < 3 or glyph.is_empty():
		return 0.0
	var inside := 0
	var count := 0
	var step := maxi(1, glyph.size() / 40)
	for k in range(0, glyph.size(), step):
		count += 1
		var q := glyph[k]
		if Geometry2D.is_point_in_polygon(q, loop):
			inside += 1
		elif margin > 0.0:
			for j in loop.size() - 1:
				if Geometry2D.get_closest_point_to_segment(q, loop[j], loop[j + 1]).distance_to(q) <= margin:
					inside += 1
					break
	return float(inside) / float(maxi(1, count))


## A long stop at a tick's corner: what follows it is a straight upward flick, and what comes before it ends in a straight
## dip that makes a tick with it (with the dip's own cue). Then the stop is neither a comma nor a charge.
func _tick_corner_stop(f: StrokeFeatures, from_k: int, st: Dictionary, stroke: Stroke) -> bool:
	var before := f.path(from_k, int(st["k0"]) - 1)
	var after := f.path(int(st["k1"]) + 1, f.last_k)
	var bp: PackedVector2Array = before["pts"]
	var ap: PackedVector2Array = after["pts"]
	if bp.size() < 8 or ap.size() < 3:
		return false
	var rise := ap[ap.size() - 1] - ap[0]
	if rise.y >= 0.0 or _bow_of(ap) > 2.0 * _bow:
		return false
	var d0 := _run_back(bp, bp.size() - 1)
	if d0 <= 2:
		return false
	var glyph := bp.slice(0, d0 + 1)
	var tail := bp.slice(d0)
	tail.append_array(ap)
	var gbox := _bbox(glyph)
	var vs: PackedFloat32Array = before["vs"]
	var cum: PackedFloat32Array = before["cum"]
	var stop_at_dip := false
	var ks: PackedInt32Array = before["ks"]
	for s2: Dictionary in f.stops_in(from_k, int(st["k0"]) - 1):
		var si := _index_after(ks, int(s2["k1"]))
		if absi(si - d0) <= 3 or bp[si].distance_to(bp[d0]) <= TICK_STOP_NEAR_FRAC * gbox.size.length():
			stop_at_dip = true
	var cue := {"stop": stop_at_dip, "loop": int(_strip_loops(glyph, gbox.size.length())["loops"]) > 0,
		"glyph_speed": _median_speed(vs, cum, float(before["len"]) * 0.6), "vs": vs.slice(d0)}
	return not _mark_of(tail, glyph, maxf(gbox.size.length(), 1.0), cue, stop_at_dip).is_empty()


## The sharpest turn inside a polyline: the angle between the chords to the points TAIL_BEND_SPAN of its length back
## and ahead, over the points at least that far from both ends (degrees).
static func _bend_of(pts: PackedVector2Array, arc: float) -> float:
	var n := pts.size()
	if n < 5 or arc <= 0.0:
		return 0.0
	var w := TAIL_BEND_SPAN * arc
	var cum := PackedFloat32Array()
	cum.resize(n)
	for k in range(1, n):
		cum[k] = cum[k - 1] + pts[k].distance_to(pts[k - 1])
	var best := 0.0
	var ia := 0
	var ib := 0
	for i in n:
		if cum[i] < w or cum[n - 1] - cum[i] < w:
			continue
		while cum[i] - cum[ia + 1] >= w:
			ia += 1
		while ib < n - 1 and cum[ib] - cum[i] < w:
			ib += 1
		var d1 := pts[i] - pts[ia]
		var d2 := pts[ib] - pts[i]
		if d1.length_squared() > 1e-9 and d2.length_squared() > 1e-9:
			best = maxf(best, absf(rad_to_deg(d1.angle_to(d2))))
	return best


## Largest perpendicular distance of a polyline from its chord, over the chord length.
static func _bow_of(pts: PackedVector2Array) -> float:
	var a := pts[0]
	var b := pts[pts.size() - 1]
	var ab := b - a
	var l := ab.length()
	if l < 1e-6:
		return INF
	var nrm := Vector2(-ab.y, ab.x) / l
	var m := 0.0
	for p in pts:
		m = maxf(m, absf((p - a).dot(nrm)))
	return m / l


## Start of the longest straight run that ends the path (each point within the bow limit of the run's chord).
func _straight_suffix(pts: PackedVector2Array, cum: PackedFloat32Array, total: float, tol: float = 0.6) -> int:
	var n := pts.size()
	var end := pts[n - 1]
	var best := -1
	var k := n - 3
	while k > 0:
		var ab := end - pts[k]
		var l := ab.length()
		if l > 1e-6:
			var nrm := Vector2(-ab.y, ab.x) / l
			var ok := true
			for j in range(k + 1, n - 1):
				if absf((pts[j] - pts[k]).dot(nrm)) > _bow * tol * l + 1.0:
					ok = false
					break
			if not ok:
				break
			best = k
		k -= 1
	if best < 0 or total - cum[best] < 0.05 * total:
		return -1
	return best


## Start of the straight run that ends at index `ia` (each point within the bow limit of the run's chord); -1 if none.
func _straight_run_before(pts: PackedVector2Array, ia: int) -> int:
	var end := pts[ia]
	var best := -1
	var k := ia - 2
	while k > 0:
		var ab := end - pts[k]
		var l := ab.length()
		if l > 1e-6:
			var nrm := Vector2(-ab.y, ab.x) / l
			for j in range(k + 1, ia):
				if absf((pts[j] - pts[k]).dot(nrm)) > _bow * 0.6 * l + 1.0:
					return best
			best = k
		k -= 1
	return best


## Corners along a path: local maxima of the turning over a window of ~6% of the length.
func _corners(pts: PackedVector2Array, cum: PackedFloat32Array, total: float) -> Array:
	var n := pts.size()
	var w := maxf(total * 0.06, 6.0)
	var out: Array = []
	var turns := PackedFloat32Array()
	turns.resize(n)
	var ia := 0
	var ib := 0
	for i in n:
		while ia < i and cum[i] - cum[ia + 1] >= w:
			ia += 1
		while ib < n - 1 and cum[ib] - cum[i] < w:
			ib += 1
		if cum[i] - cum[ia] < w * 0.5 or cum[ib] - cum[i] < w * 0.5:
			turns[i] = 0.0
			continue
		var d1 := pts[i] - pts[ia]
		var d2 := pts[ib] - pts[i]
		turns[i] = rad_to_deg(d1.angle_to(d2))
	for i in range(1, n - 1):
		var t_abs := absf(turns[i])
		if t_abs >= _corner and t_abs >= absf(turns[i - 1]) and t_abs > absf(turns[i + 1]):
			# keep one corner per window
			if not out.is_empty() and cum[i] - cum[int((out[out.size() - 1] as Dictionary)["i"])] < w:
				if t_abs > absf(float((out[out.size() - 1] as Dictionary)["turn"])):
					out[out.size() - 1] = {"i": i, "turn": turns[i]}
				continue
			out.append({"i": i, "turn": turns[i]})
	return out


func _turn_at(corners: Array, i: int) -> float:
	for c: Dictionary in corners:
		if absi(int(c["i"]) - i) <= 2:
			return float(c["turn"])
	return 0.0


## Start of a fast final run (a flick): walking back from the end while the pen is >= ending.speed_jump x the glyph's
## median speed. -1 if none, or if it is too short to be a flick.
func _speed_jump(vs: PackedFloat32Array, cum: PackedFloat32Array, total: float) -> int:
	var n := vs.size()
	var med := _median_speed(vs, cum, total * 0.6)
	if med <= 0.0:
		return -1
	var k := n - 1
	# ignore the deceleration of the very end
	while k > 0 and vs[k] < _jump * med and cum[n - 1] - cum[k] < 0.05 * total:
		k -= 1
	var end_fast := k
	while k > 0 and vs[k] >= _jump * med:
		k -= 1
	if end_fast == k or cum[end_fast] - cum[k] < 0.08 * total:
		return -1
	# the flick starts where the pen began to speed up: back to the slowest point before the run
	while k > 0 and vs[k - 1] < vs[k]:
		k -= 1
	return k


func _median_speed(vs: PackedFloat32Array, cum: PackedFloat32Array, upto: float) -> float:
	var a: Array = []
	for k in vs.size():
		if cum[k] > upto:
			break
		a.append(vs[k])
	if a.is_empty():
		return 0.0
	a.sort()
	return float(a[a.size() / 2])


static func _mean(vs: PackedFloat32Array, a: int, b: int) -> float:
	var s := 0.0
	var c := 0
	for k in range(maxi(0, a), mini(vs.size() - 1, b) + 1):
		s += vs[k]
		c += 1
	return s / float(c) if c > 0 else 0.0


static func _index_at(cum: PackedFloat32Array, s: float) -> int:
	for k in cum.size():
		if cum[k] >= s:
			return k
	return cum.size() - 1


static func _index_after(ks: PackedInt32Array, k: int) -> int:
	for i in ks.size():
		if ks[i] > k:
			return i
	return ks.size() - 1


static func _tail_len(h: Dictionary, total: float, cum: PackedFloat32Array) -> float:
	return 1.0 if h["kind"] != "fixed" else 0.8


## The start of a closing loop around the glyph (nova): walking back from the end, the angle swept around the centre of
## the first part of the stroke while staying outside most of it. Candidate cuts (a full turn back, and up to where the
## loop began when it overlaps itself); [] if it does not close.
func _nova_cut(pts: PackedVector2Array, cum: PackedFloat32Array, total: float) -> Array:
	var n := pts.size()
	if n < 12:
		return []
	# the ring's centre: the glyph's own (its first two fifths), or, where those are not the glyph alone (a short glyph in
	# a long ring) or the ring is off its centre, the ring's (_ring_centre)
	var i40 := _index_at(cum, total * 0.4)
	var c := Vector2.ZERO
	for k in i40 + 1:
		c += pts[k]
	c /= float(i40 + 1)
	var r := 0.0
	for k in i40 + 1:
		r = maxf(r, pts[k].distance_to(c))
	var out := _loop_about(pts, c, 0.75 * r)
	if out.is_empty():
		var ring := _ring_centre(pts)
		if ring.z > 0.0:
			out = _loop_about(pts, Vector2(ring.x, ring.y), 0.75 * ring.z).filter(
					func(k: int) -> bool: return not _curls_on(pts, k))
	return out


## The ring that ends the stroke, if it holds everything drawn before it: x, y its centre and z its smaller radius (0: none).
## It holds the whole stroke's box, so it starts from there and closes in on the pen's own last turn.
func _ring_centre(pts: PackedVector2Array) -> Vector3:
	var n := pts.size()
	var box := _bbox(pts)
	for step in 2:
		var c := box.get_center()
		var acc := 0.0
		var k := n - 1
		while k > 0 and absf(acc) < TAU:
			var a := pts[k] - c
			var b := pts[k - 1] - c
			if minf(a.length(), b.length()) < 0.25 * minf(box.size.x, box.size.y):
				break
			acc += b.angle_to(a)
			k -= 1
		if absf(rad_to_deg(acc)) < _nova_sweep:
			return Vector3.ZERO
		box = _bbox(pts.slice(k))
	var mid := box.get_center()
	return Vector3(mid.x, mid.y, 0.5 * minf(box.size.x, box.size.y))


## The cuts where the loop that ends the stroke begins, seen from `c` (at least `near` away from it all the way round).
func _loop_about(pts: PackedVector2Array, c: Vector2, near: float) -> Array:
	var n := pts.size()
	var acc := 0.0
	var k2 := n - 1
	var k_full := -1      # where the loop has swept a full turn back from the end
	var k_more := -1      # the loop usually overlaps a little: where it started, up to NOVA_MAX_SWEEP back
	while k2 > 0:
		var a := pts[k2] - c
		var b := pts[k2 - 1] - c
		if b.length() < near or a.length() < near:
			break
		acc += b.angle_to(a)
		k2 -= 1
		var sw := absf(rad_to_deg(acc))
		if sw >= 360.0 and k_full < 0:
			k_full = k2
		if sw >= 360.0:
			k_more = k2
		if sw >= NOVA_MAX_SWEEP:
			break
	if k_full < 0:
		k_full = k2
		k_more = k2
	if absf(rad_to_deg(acc)) < _nova_sweep or k_full <= n / 5:
		if debug:
			last_debug["nova_why"] = "sweep %.0f k_full %d of %d" % [absf(rad_to_deg(acc)), k_full, n]
		return []
	k2 = k_full
	# a loop around the glyph keeps its distance (a spiral's own outer turns keep growing away from the centre). The
	# roundness is measured on the closing loop alone (its last NOVA_FINAL_LOOP_DEG of turning: not the lead into it), in
	# its own box frame (the short axis stretched to the long one, up to ending.nova_loop_stretch_max), so the flat loop
	# that wraps a flat glyph is round there ("Nova שטוח")
	var q := pts.slice(k2)
	var kq := _final_loop(q, NOVA_FINAL_LOOP_DEG)
	if kq > 0:
		q = q.slice(kq)
	if q.size() < 6:
		return []
	var qb := _bbox(q)
	var qw := maxf(qb.size.x, 1e-6)
	var qh := maxf(qb.size.y, 1e-6)
	var stretch := minf(maxf(qw, qh) / minf(qw, qh), _nova_stretch)
	var sx := 1.0 if qw >= qh else stretch
	var sy := stretch if qw >= qh else 1.0
	var qc := Vector2.ZERO
	for p in q:
		qc += p
	qc /= float(q.size())
	var r_min := INF
	var r_max := 0.0
	var r_sum := 0.0
	for p in q:
		var rr := Vector2((p.x - qc.x) * sx, (p.y - qc.y) * sy).length()
		r_min = minf(r_min, rr)
		r_max = maxf(r_max, rr)
		r_sum += rr
	var r_mean := r_sum / float(q.size())
	if r_mean <= 0.0 or (r_max - r_min) / r_mean > _nova_loop_round:
		if debug:
			last_debug["nova_why"] = "round %.2f stretch %.2f" % [(r_max - r_min) / maxf(r_mean, 1e-6), stretch]
		return []
	var out := [k_full]
	if k_more < k_full - 2 and k_more > n / 5:
		out.append(k_more)
		out.append((k_full + k_more) / 2)
	for k in _ring_starts(pts, c, k_full):
		if out.all(func(o: int) -> bool: return absi(o - k) > 1):
			out.append(k)
	return out


## Where the pen left the glyph for the ring: a full turn back from the end is already on the ring, and the way out to it
## is no part of the glyph. Its sharpest turn, and where it was nearest to the ring's centre, within a fifth of the stroke
## before `k_full`.
func _ring_starts(pts: PackedVector2Array, c: Vector2, k_full: int) -> Array:
	var from := maxi(pts.size() / 5, k_full - pts.size() / 5)
	var turn := 0.0
	var k_turn := -1
	var near := INF
	var k_near := -1
	for k in range(maxi(from, 3), k_full):
		if pts[k].distance_to(c) < near:
			near = pts[k].distance_to(c)
			k_near = k
		if k + 3 < pts.size():
			var bend := absf((pts[k] - pts[k - 3]).angle_to(pts[k + 3] - pts[k]))
			if bend > turn:
				turn = bend
				k_turn = k
	return [k_turn, k_near].filter(func(k: int) -> bool: return k > 0 and not _curls_on(pts, k))


## Whether the stroke curls on through `cut` the way it came: a spiral's next turn, not a ring drawn round something.
## (nearly all the turning before the cut goes the way of the ring, a third of a turn of it at least, and no corner parts them)
func _curls_on(pts: PackedVector2Array, cut: int) -> bool:
	const STEP := 3
	var signed := 0.0
	var turned := 0.0
	var ring := 0.0
	var corner := 0.0
	for k in range(STEP, pts.size() - STEP):
		var bend := (pts[k] - pts[k - STEP]).angle_to(pts[k + STEP] - pts[k])
		if absi(k - cut) <= STEP:
			corner = bend if absf(bend) > absf(corner) else corner
		elif k < cut:
			signed += bend / float(STEP)
			turned += absf(bend) / float(STEP)
		else:
			ring += bend
	# (a spiral's middle is tight: its own curl can turn 90 degrees over these samples)
	return corner * ring > 0.0 and absf(corner) < 0.55 * PI and absf(signed) >= 0.6 * PI and signed * ring > 0.0 and absf(signed) >= 0.7 * turned


## A loop around the glyph clears it: past its first fifth (the pen reaching out) it stays at least
## NOVA_CLEARANCE x the glyph's half-diagonal from the glyph's centre (a spiral's next turn hugs the turn before).
func _clears(loop: PackedVector2Array, gbox: Rect2) -> bool:
	var c := gbox.get_center()
	var hd := gbox.size.length() * 0.5
	for k in range(loop.size() / 5, loop.size()):
		if loop[k].distance_to(c) < NOVA_CLEARANCE * hd:
			return false
	return true


## A loop around the glyph holds >= ending.nova_enclose_frac of its points, a point within ending.nova_enclose_margin_frac
## x the glyph's diagonal of the loop's line counting as held (a loop that hugs a flat glyph touches it).
func _encloses(loop: PackedVector2Array, glyph: PackedVector2Array) -> bool:
	if loop.size() < 3 or glyph.is_empty():
		return false
	return _enclosed_frac(loop, glyph, _nova_margin * _bbox(glyph).size.length()) >= _nova_enclose


## Small closed loops at the end of a glyph (the modifier, not the glyph's own). {pts (the glyph without them), loops}
func _strip_loops(pts: PackedVector2Array, gdiag: float) -> Dictionary:
	var n := pts.size()
	if n < 8 or gdiag <= 0.0:
		return {"pts": pts, "loops": 0}
	var min_seg := gdiag * 0.02
	var acc := 0.0
	var loops := 0
	var cut := n - 1
	var k := n - 1
	var prev_dir := Vector2.ZERO
	var anchor := pts[n - 1]
	var mn := anchor
	var mx := anchor
	var sign_seen := 0.0
	while k > 0:
		k -= 1
		var d := anchor - pts[k]
		if d.length() < min_seg:
			continue
		mn = Vector2(minf(mn.x, pts[k].x), minf(mn.y, pts[k].y))
		mx = Vector2(maxf(mx.x, pts[k].x), maxf(mx.y, pts[k].y))
		if (mx - mn).length() > _loop_max * gdiag:
			break
		if prev_dir != Vector2.ZERO:
			var t := prev_dir.angle_to(d)
			if sign_seen == 0.0 and absf(t) > 0.05:
				sign_seen = signf(t)
			if sign_seen != 0.0 and signf(t) != sign_seen and absf(t) > 0.6:
				break
			acc += t
		prev_dir = d
		anchor = pts[k]
		if absf(rad_to_deg(acc)) >= _loop_turn:
			loops += 1
			acc = 0.0
			cut = k
			mn = pts[k]
			mx = pts[k]
	if loops == 0:
		return {"pts": pts, "loops": 0}
	# modifier loops sit at the glyph's end, not in its middle (a spiral drawn inward, the eye's pupil)
	var lc := Vector2.ZERO
	for j in range(cut, n):
		lc += pts[j]
	lc /= float(n - cut)
	var gb := _bbox(pts.slice(0, cut + 1))
	if gb.grow_individual(-gb.size.x * 0.25, -gb.size.y * 0.25, -gb.size.x * 0.25, -gb.size.y * 0.25).has_point(lc):
		return {"pts": pts, "loops": 0}
	return {"pts": pts.slice(0, cut + 1), "loops": loops}


# =====================================================================================================================
# quality

## The doc's table ("כשל הטלה") on the subject's confidence: clean above quality.clean_min; in the mixture band the two
## closest symbols combine (the reading and its runner-up: a reading in the band always gets one, the nearest other
## symbol it may draw, so a crooked drawing mixes as the phase gate asks, "ציור עקום מוציא תערובת"); below
## quality.mixture_min it crumbles ("מתחת ל-0.45 הקסם מתפורר"); below quality.crumble_min it backfires.
func _quality(res: RecognitionResult, subj: RecognitionResult.Glyph, stroke: Stroke, opts: Dictionary,
		subj_pts: PackedVector2Array = PackedVector2Array(), syms: Array = [], strict: float = 1.0) -> void:
	# The ink stain subtracts a fixed amount. A leech weighs the whole arm down.
	var conf := maxf(0.0, subj.confidence * (1.0 - float(opts.get("leech", 0.0))) - float(opts.get("ink", 0.0)))
	var clean := Tuning.f("quality.clean_min")
	var mixture := Tuning.f("quality.mixture_min")
	var crumble := Tuning.f("quality.crumble_min")
	if opts.get("accessibility", false):
		var drop := Tuning.f("casting.accessibility_threshold_drop")
		clean -= drop
		mixture -= drop
		crumble -= drop
	if opts.get("gamepad", false):
		var sc := Tuning.f("casting.gamepad_threshold_scale")
		clean *= sc
		mixture *= sc
		crumble *= sc
	if conf < clean and subj.runner_up == "" and subj_pts.size() >= 2:
		# no runner-up came out of the search that read it (a restricted or per-label search): the nearest other symbol
		var others: Array = []
		for sym: String in syms:
			if sym != subj.symbol:
				others.append(sym)
		if not others.is_empty():
			var sr := _search(subj_pts, others, opts, strict)
			if String(sr.get("label", "")) != "":
				subj.runner_up = sr["label"]
				subj.runner_up_confidence = clampf(float(sr.get("score", 0.0)), 0.0, conf)
			else:
				# every other symbol's structure rules it out (no score above 0): the nearest by shape alone, at 0
				var ch := q.chamfers(QPointRecognizer.make_cloud(subj_pts), others, true)
				var best_d := INF
				for key: String in ch.keys():
					var lab := key.trim_suffix("~")
					if others.has(lab) and float(ch[key]) < best_d:
						best_d = float(ch[key])
						subj.runner_up = lab
				subj.runner_up_confidence = 0.0
	if conf >= clean:
		res.quality = RecognitionResult.Quality.CLEAN
	elif conf >= mixture:
		res.quality = RecognitionResult.Quality.MIXTURE if subj.runner_up != "" else RecognitionResult.Quality.CRUMBLE
	elif conf >= crumble:
		res.quality = RecognitionResult.Quality.CRUMBLE
	else:
		res.quality = RecognitionResult.Quality.BACKFIRE
	# a form that could as well be another comes out crumbled, and says so: never a confident different spell
	if res.unclear & RecognitionResult.UNCLEAR_ENDING and res.quality in [RecognitionResult.Quality.CLEAN, RecognitionResult.Quality.MIXTURE]:
		res.quality = RecognitionResult.Quality.CRUMBLE
	# accuracy: the off hand is 30% less accurate (its error grows by casting.offhand_accuracy_penalty)
	var off: bool = opts.get("off_hand", stroke.hand != stroke.dominant_hand)
	var acc := conf
	if off:
		acc = 1.0 - (1.0 - conf) * (1.0 + Tuning.f("casting.offhand_accuracy_penalty"))
	res.accuracy = clampf(acc, 0.0, 1.0)
	var pmin := Tuning.f("quality.perfect_min_ranked") if opts.get("ranked", false) else Tuning.f("quality.perfect_min")
	res.perfect = res.quality == RecognitionResult.Quality.CLEAN and res.accuracy >= pmin


static func _bbox(pts: PackedVector2Array) -> Rect2:
	if pts.is_empty():
		return Rect2()
	var mn := pts[0]
	var mx := pts[0]
	for p in pts:
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
	return Rect2(mn, mx - mn)

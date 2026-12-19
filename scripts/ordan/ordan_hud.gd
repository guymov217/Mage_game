class_name OrdanHud
extends CanvasLayer
## The duel's HUD (docs/DESIGN.md "מאנה, ריכוז וסיכון"; docs/style/style_guide.html): two slim bars in the bottom-left
## corner, NO TEXT and no health bar ("אין פס חיים": the body shows the wounds). Not Wrecksmith's Hud.
##   mana   the longer, thicker bar: a saturated arcane blue (hud.mana_hex) that glows (magic is the only saturated thing);
##          what a cast took stays pale for hud.ghost_s, then drains away, so the price is seen; while it refills its
##          leading edge is lit
##   focus  the thinner bar under it, candle gold (hud.focus_hex); below focus.low_tremor_below it trembles (the line
##          shakes too: "ריכוז נמוך מוסיף רעידה")
## Both on a dark night-blue plate with a thin brass rim; sized for a 900-high screen and scaled with the viewport.
## Reads a ManaPool (its owner's, the player's Caster).

var pool: ManaPool
var bars: Control
var shown := {"mana": 0.0, "focus": 0.0}      # the value drawn (eased a little)
var ghost := {"mana": 0.0, "focus": 0.0}      # the pale mark of what was just taken
var ghost_t := {"mana": 0.0, "focus": 0.0}    # how long the ghost has waited
var t := 0.0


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
	parent.add_child(h)
	if p != null:
		for k: String in ["mana", "focus"]:
			h.shown[k] = h._value(k)
			h.ghost[k] = h.shown[k]
	return h


func _value(k: String) -> float:
	if pool == null:
		return 0.0
	return pool.mana if k == "mana" else pool.focus


func _max(k: String) -> float:
	return Tuning.f("mana.max" if k == "mana" else "focus.max")


func _process(dt: float) -> void:
	t += dt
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
	bars.queue_redraw()


## The bars' screen rectangles (tests, probes): {"mana": Rect2, "focus": Rect2}.
func rects() -> Dictionary:
	var vs := bars.get_viewport_rect().size if bars.is_inside_tree() else Vector2(1600, 900)
	var k := vs.y / 900.0
	var w := Tuning.f("hud.width_px") * k
	var mh := Tuning.f("hud.mana_h_px") * k
	var fh := Tuning.f("hud.focus_h_px") * k
	var m := Tuning.f("hud.margin_px") * k
	var gap := Tuning.f("hud.gap_px") * k
	var focus_r := Rect2(m, vs.y - m - fh, w, fh)
	var mana_r := Rect2(m, focus_r.position.y - gap - mh, w, mh)
	return {"mana": mana_r, "focus": focus_r}


static func _hex(key: String, a := 1.0) -> Color:
	var c := Color.hex((Tuning.i(key) << 8) | 0xff)
	return Color(c.r, c.g, c.b, a)


func _draw_bars() -> void:
	if pool == null:
		return
	var rs := rects()
	var k := bars.get_viewport_rect().size.y / 900.0
	_bar(rs["mana"], "mana", _hex("hud.mana_hex"), k)
	var fr: Rect2 = rs["focus"]
	var low := Tuning.f("focus.low_tremor_below")
	if pool.focus < low and low > 0.0:
		var amp := Tuning.f("hud.shake_px") * k * clampf((low - pool.focus) / low, 0.0, 1.0)
		fr.position += Vector2(sin(t * 53.0), cos(t * 41.0)) * amp
	_bar(fr, "focus", _hex("hud.focus_hex"), k)


func _bar(r: Rect2, key: String, c: Color, k: float) -> void:
	var mx := _max(key)
	var u := clampf(float(shown[key]) / mx, 0.0, 1.0)
	var g := clampf(float(ghost[key]) / mx, 0.0, 1.0)
	var pad := maxf(1.0, 2.0 * k)
	var plate := r.grow(pad)
	# a soft dark shadow so it reads on the moonlit stone, then the plate and its brass rim
	bars.draw_rect(plate.grow(2.0 * k), Color(0, 0, 0, 0.25))
	bars.draw_rect(plate, _hex("hud.plate_hex", 0.82))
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
	# mana refilling: its leading edge lit
	if key == "mana" and pool.time >= pool.last_cast_time + Tuning.f("mana.regen_delay_s") and u < 1.0 and not pool.ward_up:
		var ex := r.position.x + r.size.x * u
		bars.draw_rect(Rect2(Vector2(ex - 2.0 * k, r.position.y - 1.0 * k), Vector2(3.0 * k, r.size.y + 2.0 * k)), Color(c.lerp(Color.WHITE, 0.7), 0.9))

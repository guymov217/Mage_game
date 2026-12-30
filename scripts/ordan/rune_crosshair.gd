class_name RuneCrosshair
extends Control
## The magister camera's crosshair (docs/DESIGN.md, "מצלמת המגיסטר": a small rune-shaped crosshair in the middle of the
## screen): an open diamond, its four strokes not meeting at the corners, a short tick above it and a dot in the middle;
## pale candle-gold over a dark rim so it reads on night stone and on bright magic alike. No text.
## While a stroke is drawn it also draws the pen (`pen`): the cursor, a small glowing point where the mouse is.
## A held flick shows the active ending beside the ring while a spell name is allowed.
## Sizes scale with the screen height (aim.crosshair_px is at 900 px high).
## Draw-then-aim (DESIGN "צייר, ואז כוון" 4; docs/style/hud_hub.md A4): while a spell waits charged (`form` set by
## ChargeView) the crosshair morphs over hud.reticle_morph_s (a crossfade, never a one-frame swap) into the form's
## reticle: "bolt" a dot and four short ticks (Bolts, flowing spells, Mark, Tether), "beam" an open ring, "wall" a short
## horizontal bar, "rune" a small circle, "summon" a small up-chevron; "" the rune crosshair. Round it the FUSE RING
## (`fuse` 1 -> 0 over this charge's aim time): hud.fuse_ticks ticks in the school's colour over the dark rim, going out
## clockwise from the top; in the last hud.fuse_flash_s they flash white as the hum rises. `shake` moves the reticle (a
## broken wand arm, Caster.reticle_shake). No text.

const Vision := preload("res://scripts/ordan/vision.gd")
const INK := Color(1.0, 0.93, 0.76, 0.92)
const RIM := Color(0.02, 0.03, 0.07, 0.55)
const PEN := Color(1.0, 0.9, 0.62, 1.0)

var held_spec: SpellSpec   # local caster only, cleared with the charge
var _profile := "standard"
var pen: Variant = null          # Vector2 while a stroke is drawn (the cursor), else null
var pen_fit := 1.0               # uniform display scale, never fed back to the recognizer
var _pen_origin := Vector2.ZERO
var hold := -1.0                 # 0..1: a held flick on its way to a Beam (Caster), a ring round the pen; < 0: none
var cut := -1.0                  # 0..1: a hold cut short at the pen breaks its ring (break_hold), this far through it; < 0: none
var _cut_k := 0.0
var _cut_at := Vector2.ZERO
var _ink_trace: WandTrace
var _path: Stroke                # local hand only. Guests have a predicted Line2D instead.
const EndingHelp := preload("res://scripts/ordan/book/ending_help.gd")
var pause_fraction := -1.0        # ready to append another symbol
var tip_fraction := -1.0         # 0..1 only for a recognized Bolt ending
var dim := false                 # a stroke is being drawn: the crosshair steps back, the pen leads
var form := ""                   # the charged form's reticle ("" the crosshair): bolt | beam | wall | rune | summon
var fuse := -1.0                 # the charged spell's fuse left, 1..0 (< 0: none)
var fuse_left_s := -1.0          # seconds, so the flash starts with the hum even in extended practice
var fuse_color := Color.WHITE    # the school's colour
var shake := Vector2.ZERO        # px: a broken wand arm shakes the charged reticle
var shown := ""                  # the reticle drawn now (after the morph); tests
var _prev := ""
var _morph := 1.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Zoom out about the crosshair before the pen hits an edge. The response
## eases toward the rim, so a continuing motion still advances the cursor.
## Taking the minimum over a stroke keeps every previous point visible.
static func fit_pen(offset: Vector2, half: Vector2) -> float:
	var reach := maxf(absf(offset.x) / maxf(half.x, 1.0), absf(offset.y) / maxf(half.y, 1.0))
	const START := 0.80
	const RIM_GAP := 0.03
	const SPAN := 1.0 - RIM_GAP - START
	if reach <= START:
		return 1.0
	return (START + SPAN * (reach - START) / (SPAN + reach - START)) / reach


func begin_pen(viewport_size: Vector2, path: Stroke = null, ink_trace: WandTrace = null) -> void:
	_ink_trace = ink_trace
	_pen_origin = viewport_size * 0.5
	pause_fraction = -1.0
	tip_fraction = -1.0
	pen_fit = 1.0
	_path = path
	pen = _pen_origin
	dim = true


func move_pen(raw: Vector2) -> void:
	var offset := raw - _pen_origin
	pen_fit = minf(pen_fit, fit_pen(offset, _pen_origin))
	pen = _pen_origin + offset * pen_fit


## He let go before the ring closed: it breaks at the pen's last place, `k` of it lit (CasterInput.cut_hold).
func break_hold(k: float, raw: Vector2) -> void:
	var offset := raw - _pen_origin
	_cut_k = k
	_cut_at = _pen_origin + offset * fit_pen(offset, _pen_origin)
	cut = 0.0


func end_pen() -> void:
	pen = null
	hold = -1.0
	pause_fraction = -1.0
	tip_fraction = -1.0
	pen_fit = 1.0
	_path = null
	_ink_trace = null
	dim = false


func _process(dt: float) -> void:
	if form != shown:
		_prev = shown
		shown = form
		_morph = 0.0
	if cut >= 0.0:
		cut += dt / maxf(Tuning.f("trace.hold_cut_s"), 1e-3)
		if cut >= 1.0:
			cut = -1.0
	_morph = minf(1.0, _morph + dt / maxf(Tuning.f("hud.reticle_morph_s"), 1e-3))
	queue_redraw()


## The reticle a form shows while charged, its shapes, the fuse's lit ticks and the rune: pure, in ChargeRules.
static func reticle_of(form_: String) -> String:
	return ChargeRules.reticle_of(form_)


static func reticle_shapes(r: String, c: Vector2, k: float, crosshair_px: float) -> Dictionary:
	return ChargeRules.reticle_shapes(r, c, k, crosshair_px)


static func fuse_lit(frac: float, n: int) -> Array:
	return ChargeRules.fuse_lit(frac, n)


static func rune_lines(s: float) -> Array:
	return ChargeRules.rune_lines(s)


## The zoomed-out copy belongs to the same live stroke as the 3D ribbon.
## Use the ribbon's own points for a chain: its part boundaries are in
## filtered samples, not raw high-frequency mouse reports.
func _scaled_ink(width: float) -> void:
	var tr := _ink_trace
	if not is_instance_valid(tr) or tr.pts.size() < 2:
		draw_polyline(_path.points,Color(PEN,0.45),width,true)
		return
	if tr.part_count() == 1:
		draw_polyline(_path.points,Color(tr.part_color(0),0.65),width,true)
		return
	for i in tr.part_count():
		var first := maxi(0,tr.part_starts[i]-1)
		var end_at := tr.part_starts[i+1] if i+1 < tr.part_count() else tr.pts.size()
		if end_at-first >= 2:
			draw_polyline(tr.pts.slice(first,end_at),Color(tr.part_color(i),0.65),width,true)


func _draw() -> void:
	_profile = Vision.mode()
	var vs := get_viewport_rect().size
	var k := vs.y / 900.0
	var c := vs * 0.5
	var a := 0.45 if dim else 1.0
	var cs := c + shake
	var mk := _morph * _morph * (3.0 - 2.0 * _morph)
	if _morph < 1.0:
		_draw_reticle(_prev, cs if _prev != "" else c, k, a * (1.0 - mk))
	_draw_reticle(shown, cs if shown != "" else c, k, a * (mk if _morph < 1.0 else 1.0))
	if fuse >= 0.0:
		_draw_fuse(cs, k)
	if cut >= 0.0:
		_draw_cut(k)
	if pen is Vector2:
		var p: Vector2 = pen
		if pen_fit < 1.0 and _path != null and _path.size() > 1 and not has_meta(&"dark_wand"):
			# A faint, unmirrored copy shows the new scale during a large
			# stroke. Draw the original points in one transform per frame.
			draw_set_transform(_pen_origin * (1.0 - pen_fit), 0.0, Vector2.ONE * pen_fit)
			_scaled_ink(maxf(1.5, 2.0 * k) / pen_fit)
			draw_set_transform(Vector2.ZERO)
		draw_circle(p, 9.0 * k, Color(PEN.r, PEN.g, PEN.b, 0.18))
		draw_circle(p, 5.0 * k, Color(PEN.r, PEN.g, PEN.b, 0.45))
		if _profile!="standard":
			draw_circle(p, maxf(4.0,5.2*k), Vision.RIM)
			draw_circle(p, maxf(2.5,3.4*k), Color.WHITE)
		else:
			draw_circle(p, 2.4 * k, PEN)
		# The shared hold ring takes priority, including on guests. Use
		# the local guide only while no authoritative ring is drawn.
		var progress := tip_fraction if tip_fraction>=0.0 else pause_fraction
		if hold < 0.0 and progress >= 0.0:
			var radius := maxf(11,14*k)
			var mint := Color("90ffe0")
			draw_arc(p,radius,0,TAU,40,Color("101628db"),5*k,true)
			if progress>0.0:
				draw_arc(p,radius,-PI/2,TAU*progress-PI/2,40,mint if progress>=1.0 else PEN,3*k,true)
			if progress>=1.0:
				draw_circle(p,0.82*radius,Color("101628ec"))
				draw_polyline([p+Vector2(-0.51,0.0)*radius,p+Vector2(-0.13,0.4)*radius,p+Vector2(0.54,-0.33)*radius],mint,2.6*k,true)
		if hold < 0.0 and tip_fraction >= 0.0 and OrdanHud.name_mode() != "off":
			_draw_tip(p,vs,clampf(k,0.78,1.7))
		if hold >= 0.0:
			_draw_hold(p, k)


## The host and guest use the same hold fraction, with no timer on the HUD.
static func release_form(progress: float) -> String:
	return "" if progress < 0.0 else ("beam" if progress >= 1.0 else "bolt")


## Keep the words on the same side of the ring even when the active ending flips.
## Prefer the space above the pen, move below near the upper edge.
static func cue_origin(p: Vector2, screen: Vector2, box: Vector2, gap: float) -> Vector2:
	var x := clampf(p.x - box.x * 0.5, 4.0, maxf(4.0, screen.x - box.x - 4.0))
	var y := p.y - gap - box.y
	if y < 4.0:
		y = p.y + gap
	return Vector2(x, clampf(y, 4.0, maxf(4.0, screen.y - box.y - 4.0))).round()


## Only the active ending is underlined. The chevron shows what keeping the
## button down will do, including in languages without an arrow in the font.
func _draw_ending(p: Vector2, k: float, radius: float) -> void:
	if OrdanHud.name_mode() == "off":
		return
	var font := OrdanFonts.name_font(Loc.code())
	var px := maxi(13, roundi(19.0 * k))
	var names := [Loc.t("Bolt"), "Ray" if Loc.code() == "en" else Loc.t("Beam")]
	var w0 := font.get_string_size(names[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var w1 := font.get_string_size(names[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var pad := maxf(4.0, k * 5.0)
	var line := font.get_height(px)
	var box := Vector2(w0 + w1 + pad * 7.0, line + pad * 1.5)
	var origin := cue_origin(p, get_viewport_rect().size, box, radius + pad * 1.5)
	var active := 1 if release_form(hold) == "beam" else 0
	var ink := Color.WHITE if _profile != "standard" else (Color("95f5e7") if active == 1 else PEN)
	draw_rect(Rect2(origin, box), Color(0.035, 0.043, 0.086, 0.89))
	var arrow := origin + Vector2(w0 + pad * 3.5, box.y * 0.5)
	draw_polyline(PackedVector2Array([arrow + Vector2(-pad * 0.55, -pad), arrow + Vector2(pad * 0.55, 0), arrow + Vector2(-pad * 0.55, pad)]), INK, maxf(1.7, k * 2.0), true)
	for i in 2:
		var a := origin + Vector2(pad if i == 0 else w0 + pad * 6.0, pad * 0.55)
		var col := ink if i == active else Color("adb3c1")
		draw_string(font, a + Vector2.DOWN * font.get_ascent(px), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		if active == i:
			var left := a + Vector2.DOWN * line
			draw_line(left, left + Vector2.RIGHT * (w0 if i == 0 else w1), ink, maxf(2.0, k * 2.0), true)


## The ring keeps its diameter at commitment. The Beam reticle lights inside it.
func _draw_hold(p: Vector2, k: float) -> void:
	var assist := _profile != "standard"
	var r := Tuning.f("hud.hold_ring_r_px") * k
	_draw_ending(p, k, r)
	if hold >= 1.0:
		_draw_reticle("beam", p, k, 1.0)
	var w := Tuning.f("hud.hold_ring_w_px") * (1.3 if assist else 1.0) * k
	var rim: Color = Vision.RIM if assist else RIM
	var ink: Color = Color.WHITE if assist else (Color("95f5e7") if hold >= 1.0 else INK)
	draw_arc(p, r, 0.0, TAU, 40, rim, w + 2.4 * k, true)
	draw_arc(p, r, 0.0, TAU, 40, Color(ink, 0.25), w, true)
	draw_arc(p, r, -PI * 0.5, -PI * 0.5 + TAU * maxf(hold, 0.001), 40, ink, w, true)


## The broken ring: its five shards slide out, the lit ones bright as far as it had filled, the missing ones dim.
func _draw_cut(k: float) -> void:
	const SHARDS := 5
	var assist := _profile != "standard"
	var r := Tuning.f("hud.hold_ring_r_px") * k
	var w := Tuning.f("hud.hold_ring_w_px") * (1.3 if assist else 1.0) * k
	var fade := 1.0 - cut * cut
	var rim: Color = Vision.RIM if assist else RIM
	var ink: Color = Color.WHITE if assist else INK
	for i in SHARDS:
		var a0 := -PI * 0.5 + TAU * (float(i) + 0.08) / float(SHARDS)
		var a1 := -PI * 0.5 + TAU * (float(i) + 0.92) / float(SHARDS)
		var lit := clampf(-PI * 0.5 + TAU * _cut_k, a0, a1)
		var p := _cut_at + Vector2.from_angle((a0 + a1) * 0.5) * r * 0.55 * cut
		draw_arc(p, r, a0, a1, 10, Color(rim, rim.a * fade), w + 2.4 * k, true)
		draw_arc(p, r, a0, a1, 10, Color(ink, 0.3 * fade), w, true)
		if lit > a0:
			draw_arc(p, r, a0, lit, 10, Color(ink, ink.a * fade), w, true)


## Keep the form meter beside the fitted pen even on very large drawings.
## The bright underline changes sides so colour is not the only cue.
func _draw_tip(p: Vector2, vs: Vector2, k: float) -> void:
	var font := OrdanFonts.name_font(Loc.code())
	var px := roundi(18*k)
	var bolt := Loc.t("Bolt")
	var ray := EndingHelp.form_name("beam")
	var left := ceilf(font.get_string_size(bolt,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)
	var right := ceilf(font.get_string_size(ray,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)
	var w := minf(left+right+85*k,vs.x-12)
	var pos := Vector2(clampf(p.x-w*0.5,6.0,vs.x-w-6),p.y+20*k)
	if pos.y+40*k>vs.y:
		pos.y = p.y-55*k
	var active := tip_fraction>=1.0
	var dimmed := Color("bdc3c9")
	var mint := Color("90ffe0")
	draw_rect(Rect2(pos,Vector2(w,34*k)),Color("101628ed"))
	var y := 17*k
	var x0 := 10*k
	var x1 := w-right-10*k
	draw_string(font,pos+Vector2(x0,22*k),bolt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,dimmed if active else PEN)
	draw_string(font,pos+Vector2(x1,22*k),ray,HORIZONTAL_ALIGNMENT_LEFT,-1,px,mint if active else dimmed)
	var a := pos+Vector2(x0+left+9*k,y)
	var b := pos+Vector2(x1-9*k,y)
	draw_line(a,b,Color("525768"),3*k,true)
	draw_line(a,a.lerp(b,tip_fraction),mint if active else PEN,3*k,true)
	draw_circle(a.lerp(b,tip_fraction),3.4*k,mint if active else PEN)
	var edge := pos+Vector2(x1 if active else x0,29*k)
	draw_line(edge,edge+Vector2.RIGHT*(right if active else left),mint if active else PEN,2*k,true)


func _draw_reticle(r: String, c: Vector2, k: float, a: float) -> void:
	if a <= 0.0:
		return
	var sh := reticle_shapes(r, c, k, Tuning.f("aim.crosshair_px"))
	for pass_i in 2:
		var col := RIM if pass_i == 0 else INK
		var wdt := (3.4 if pass_i == 0 else 1.6) * k
		if _profile!="standard":
			col = Vision.RIM if pass_i==0 else Color.WHITE
			wdt = maxf(4.2,5.1*k) if pass_i==0 else maxf(1.7,2.1*k)
		col.a *= a
		for ln: Array in sh.lines:
			draw_line(ln[0], ln[1], col, wdt, true)
		for ar: Array in sh.arcs:
			draw_arc(ar[0], float(ar[1]), float(ar[2]), float(ar[3]), 32, col, wdt, true)
		for d: Vector2 in sh.dots:
			var dot_size := (2.6 if pass_i == 0 else 1.5) * k
			if _profile!="standard":
				dot_size = maxf(3.0,3.7*k) if pass_i==0 else maxf(1.5,1.9*k)
			draw_circle(d,dot_size,col)


## The fuse ring: hud.fuse_ticks ticks round the reticle, lit in the school's colour, going out clockwise; white in the
## last hud.fuse_flash_s.
func _draw_fuse(c: Vector2, k: float) -> void:
	var n := Tuning.i("hud.fuse_ticks")
	var r := Tuning.f("hud.fuse_r_px") * k
	var R: Dictionary = Tuning.value("hud.reticle_px")
	var tl := float(R.fuse_tick) * k
	var w := float(R.fuse_w) * k
	var hot := fuse_left_s >= 0.0 and fuse_left_s <= Tuning.f("hud.fuse_flash_s")
	var lit := fuse_lit(fuse, n)
	var assist := _profile!="standard"
	if assist:
		w = maxf(1.7,w*1.38)
		tl *= 1.36
		if held_spec!=null:
			var schools := Vision.order_of(held_spec.subject,held_spec.payload,str(Grammar.extras(held_spec).get("payload2","")))
			var span := maxf(14.0,18.0*k)
			Vision.held(self,_profile,schools,c+Vector2.DOWN*(r+tl+span),span)
		if hot:
			# Final beat has two inward chevrons, even in monochrome.
			for s: float in [-1.0,1.0]:
				var p := c+Vector2.RIGHT*s*(r+tl+maxf(2.0,3.0*k))
				var v := PackedVector2Array([p+Vector2(s,-1)*tl,p,p+Vector2(s,1)*tl])
				draw_polyline(v,Vision.RIM,w+2.4,true)
				draw_polyline(v,Vision.tone(_profile,true,Color.WHITE),w,true)
	for i in n:
		var ang := -PI * 0.5 + TAU * (float(i) + 0.5) / float(n)
		var d := Vector2(cos(ang), sin(ang))
		var p0 := c + d * (r - tl * 0.5)
		var p1 := c + d * (r + tl * 0.5)
		var on: bool = lit[i]
		var rim := Vision.RIM if assist else RIM
		if assist and not on:
			p0 = c+d*(r-0.5*k)
			p1 = c+d*(r+0.5*k)
		rim.a *= 1.0 if on else 0.5
		draw_line(p0, p1, rim, w + 1.8 * k, true)
		var col := (Color.WHITE if hot else fuse_color) if on else Color(INK.r, INK.g, INK.b, 0.18)
		if assist:
			col = Vision.tone(_profile,hot,fuse_color) if on else Color(Color.WHITE,0.4)
		draw_line(p0, p1, col, w, true)

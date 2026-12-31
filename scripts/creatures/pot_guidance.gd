extends RefCounted
## The first story boss. Show one action at a time, read directly from HeartActs' step.
## A route means the next thing to do is move, even for a root or an already charged shot.
const Clue := preload("res://scripts/creatures/boss_clue.gd")


## Waiting to read or releasing a key between taps is not a collision.
## Watch horizontal progress while a direction is held. Keep the remedy visible
## until the player gets clear, even if they stop to read it.
var hop := false
var _at := Vector3.INF
var _since := 0.0
var _last_press := -INF


func track(now: float, feet: Vector3, route: bool, walking: bool) -> void:
	if not route or not _at.is_finite() or now < _since or (feet-_at).slide(Vector3.UP).length() > 0.55:
		_at = feet
		_since = now
		hop = false
	if not route:
		_last_press = -INF
		return
	if not hop and now-_last_press > 0.3:
		_at = feet
		_since = now
	if walking:
		_last_press = now
		if now-_since >= 0.85:
			hop = true


static func plan(s: Dictionary, memory: Dictionary, stalled := false) -> Dictionary:
	if s.is_empty():
		return {}
	var part := String(s.id).trim_suffix("_behind")
	if not s.via.is_empty():
		if stalled:
			return {"goal":Loc.t("Press Space to jump over the obstacle or walk around it."), "release":true, "hop":true}
		var goal := Loc.t("Follow the arrows for a clear shot at the heart.")
		if part == "root":
			goal = Loc.t("Follow the arrows for a clear shot at the root.")
		elif part == "jar":
			goal = Loc.t("Follow the arrows for a clear shot at the glass.")
		return {"goal":goal, "release":true}
	var show := Clue.shown(s)
	match part:
		"root":
			if s.slot in memory.get("loose",[]):
				show.goal = Loc.t("Hit the raised root in the gold ring.")
			elif s.school == "earth":
				show.goal = Loc.t("Hit the same root twice. Aim at the gold ring.")
			else:
				show.goal = Loc.t("Aim low. Hit the root in the gold ring.")
		"jar":
			show.goal = Loc.t("Break the glass around the heart.")
	return show


## In combat let the player notice the change. Tab always opens the detailed
## plan. If the guiding thread has already come on its own, offer that plan
## until the next successful interaction.
static func hint(step: Dictionary, full: Dictionary, helped: bool) -> Dictionary:
	# (on the way round it says at once what to do: "no clear shot" told him what was wrong, and left him standing there)
	if helped or full.get("hop",false) or step.is_empty() or not step.via.is_empty():
		return full.duplicate()
	var sign := ""
	match String(step.id).trim_suffix("_behind"):
		"root": sign = Loc.t("A root comes loose.") if full.goal==Loc.t("Hit the raised root in the gold ring.") else Loc.t("The roots are drinking.")
		"jar": sign = Loc.t("The glass trembles.")
		"crown": sign = Loc.t("Thorns close around the heart.")
		"heart": sign = Loc.t("The heart lies bare.")
		"vines": sign = Loc.t("Vines block the way.")
	if sign.is_empty() or not full.has("school"):
		return full.duplicate()
	return {"goal":sign,"ask":true}


## Forward is up on the screen. A high or low aim must never change a walking instruction.
static func direction(via: Array, player: Vector3, right: Vector3) -> Vector2:
	var side := right.slide(Vector3.UP).normalized()
	var back := side.cross(Vector3.UP)
	for point: Vector3 in via:
		var delta := point-player
		var walk := Vector2(delta.dot(side),delta.dot(back))
		if walk.length() > 0.1:
			return walk.normalized()
	return Vector2.ZERO


static func arrows(ui: Control, at: Vector2, walk: Vector2, tint: Color, ink: Color, clock: float) -> void:
	var normal := walk.orthogonal()*12.0
	for offset: float in [-4.0,10.0]:
		var tip := at+walk*(offset+3.0*sin(clock*5.0))
		var base := tip-walk*10.0
		ui.draw_polyline([base-normal,tip,base+normal],ink,8.0,true)
		ui.draw_polyline([base-normal,tip,base+normal],tint,4.0,true)


## The diamonds above this strip count heart blows. Smaller dots beside the
## root glyph show how many roots are down in this round, without a countdown.
static func paint(view, tip: Dictionary, step: Dictionary, size: Vector2) -> void:
	var ui: Control = view._ui
	var at := Vector2(28,62)
	var glyph := tip.has("school")
	var width := minf(338.0,size.x-56.0)
	var arrow: bool = not glyph and not tip.move.is_zero_approx()
	var text_x := 84.0 if glyph else (62.0 if arrow else 12.0)
	var goal_width := width-14.0 if glyph else width-text_x-12.0
	var top := 74.0 if glyph else 13.0
	var tall: float = view._tall(tip.goal,goal_width,19)
	var bottom := maxf(58.0 if arrow or glyph else 38.0,top+tall)
	ui.draw_rect(Rect2(at,Vector2(width,bottom+38)),Color(view.INK,0.88))
	ui.draw_rect(Rect2(at,Vector2(3,bottom+38)),view.GOLD if glyph else view.MINT)
	if glyph:
		view._icon(tip.school,at+Vector2(45,43),0.92,false)
		view._label(TrialGuide.label_of(tip),at+Vector2(text_x,45),21,view.GOLD,width-text_x-12.0)
	elif arrow:
		arrows(ui,at+Vector2(32,bottom*0.5),tip.move,view.MINT,view.INK,view.d.clock)
	view._block(tip.goal,at+Vector2(10.0 if glyph else text_x,top),goal_width,19,view.WHITE)
	view._label("Tab   ·   "+Loc.t("Hold for a hint"),at+Vector2(10,bottom+24),16,view.MINT,width-20)
	if step.id == "root" and int(step.parts[1]) > 1:
		for i in int(step.parts[1]):
			var pos := at+Vector2(width-14.0-i*15.0,12)
			ui.draw_circle(pos,5.0,view.MINT)
			if i >= int(step.parts[0]):
				ui.draw_circle(pos,3.2,view.INK)

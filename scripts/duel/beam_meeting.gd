extends "res://scripts/duel/school_resonance_art.gd"
## Two interlocked faceted shells, coloured by the actual live beams.
## One mesh, no permanent lights. The chalk card leaves the reticle free.
var contest: Node
var duel: DuelMatch
var hint: Label
var quiet := false
var show_until := -1.0
var finish_until := -1.0
var last := ""
var point := Vector3.ZERO
var way := Vector3.ZERO
var tint := FOAM


func prepare(owner_node: Node, arena: DuelMatch) -> void:
	contest = owner_node
	duel = arena
	if not is_instance_valid(duel.court.hud):
		return
	quiet = duel.court.hud.reduce_motion
	hint = Label.new()
	duel.court.hud.add_child(hint)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font",OrdanFonts.name_font(Loc.code()))
	hint.add_theme_constant_override("outline_size",5)
	hint.add_theme_color_override("font_outline_color",Color("11192a"))
	hint.add_theme_color_override("font_color",Color("fff0b9"))
	get_viewport().size_changed.connect(_fit)
	_fit()
	hint.hide()


func _fit() -> void:
	var size := get_viewport().get_visible_rect().size
	var k := clampf(size.x/1366.0,0.68,1.6)
	hint.size = Vector2(size.x*0.49,0.0)
	hint.position = Vector2(size.x*0.255,size.y*0.16)
	hint.add_theme_font_size_override("font_size",roundi(22*k))


func _instruction(pad: bool) -> String:
	if duel.phase!="fight":
		return ""
	if contest.center.is_finite():
		if "fire" in contest._schools and "water" in contest._schools:
			return Loc.t("Fire meets Water. Let the steam hide you.")
		if pad:
			return Loc.t("Circle the right stick. Release to break away.")
		return Loc.t("Keep holding and circle the mouse. Let go to break away.")
	if duel.clock < show_until:
		return last
	if contest.subject=="" or duel.inputs[0].fire_held:
		return ""
	var charge: ChargedSpell = duel.casters[0].charge
	if charge!=null:
		if not contest.eligible(charge.ev):
			return Loc.t("Draw a Ray instead. Finish up and right, then hold still.")
		var aim := Loc.t("Aim at their wand. Hold to fire when their Ray appears.")
		return "◆   "+aim+"   ◆" if duel.inputs[1].fire_held else aim
	var teacher := Loc.t("Their Ray")+"   ·   "+Loc.t(contest.subject.capitalize())
	if contest.subject=="water":
		teacher = Loc.t("Fire meets Water. Let the steam hide you.")
	return teacher+"\n"+Loc.t("Draw M and flick up and right. Hold until the ring fills, then release.")


func _process(_dt: float) -> void:
	if not is_instance_valid(duel) or not is_instance_valid(contest) or not is_instance_valid(hint):
		return
	var session := duel.get_parent() as AcademySession
	var line := _instruction(session!=null and is_instance_valid(session.ui) and session.ui.pad)
	hint.visible = not line.is_empty()
	if hint.text!=line:
		hint.text = line
		hint.size.y = 0.0
	if duel.clock<finish_until:
		_burst(1.0-(finish_until-duel.clock)/0.24)
	elif not contest.center.is_finite() and visible:
		hide()


func finish(reason: String, slot: int) -> void:
	if not is_instance_valid(duel):
		return
	last = ""
	if reason=="steam":
		last = Loc.t("Steam blocks sight.")
	elif reason=="push":
		way = point.direction_to(duel.wizard(1-slot).f.torso.global_position)
		tint = Caster.school_color(contest.channel[slot].school)
		finish_until = duel.clock+0.24
		last = Loc.t("Your Ray wins!") if slot==0 else Loc.t("Their Ray wins!")
	show_until = duel.clock+0.95 if not last.is_empty() else -1.0
	if contest.subject!="" and not last.is_empty():
		last += "\n"+Loc.t("Try again or leave through the menu.")
		show_until = duel.clock+2.2


func _burst(t: float) -> void:
	if not _begin("burst",floori(t*12)):
		return
	for i in 14:
		var side := X.rotated(U,i*2.4)+U*sin(i*1.6)
		var p := point+(way*1.25+side*0.55)*(0.18 if quiet else t)
		_spar(p,p+way*0.25,0.045*(1.0-t),FOAM if i%3==0 else tint)
	pen.surface_end()


func paint(source: Node) -> void:
	var age: float = source.age
	if not _begin("lock",floori(age*48)):
		return
	show()
	point = source.center
	var axis: Vector3 = source.channel[0].tip().direction_to(source.channel[1].tip())
	var side := axis.cross(U).normalized()
	var pair: Array = source._schools
	var spin := 0.0 if quiet else age*3.0
	var glass := "telekinesis" in pair
	var grit := "earth" in pair and "air" in pair
	var drip := "ice" in pair and "fire" in pair
	for s in 2:
		var color := Caster.school_color(pair[s]).lightened(0.12)
		var toward := axis*(1.0 if s==1 else -1.0)
		var peak := point+toward*(0.075 if glass else 0.23)
		var since: float = age-source.pulse[s]
		if since<0.19:
			var ray := source.channel[s] as BeamFx
			var bead := ray.tip().lerp(point,clampf(since/0.19,0.0,1.0))
			_grain(bead,0.085,FOAM)
		for i in 12:
			var d := side.rotated(axis,spin+i*TAU/12.0)
			var e := side.rotated(axis,spin+(i+1)*TAU/12.0)
			var r := 0.32 if glass else 0.20
			var x := point+d*r
			var y := point+e*r
			_tri(x,y,peak,color.darkened(0.38 if i%3==s else 0.14))
			_spar(x,y,0.016,FOAM if glass else color)
			var u := 0.38 if quiet else fposmod(age*2.1+float(i)*0.37+s*0.23,1.0)
			var flake := point+toward*0.12+d*(r+u*0.61)-U*u*u*0.19
			if drip and i%2==0:
				flake -= U*u*0.71
			if grit:
				flake = point+X.rotated(U,i*0.53+spin)*0.56+U*(u-0.5)*0.35
			_grain(flake,0.031*(1.0-u)+0.008,color if not grit else HONEY)
	pen.surface_end()

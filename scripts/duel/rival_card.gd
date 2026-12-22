extends Control
## The tower's sparring aid uses the actual visible release, in the same
## screen orientation as pen input. No target information or aim assist.
const LIFE := 6.0
const CYCLE := 2.2
var duel: DuelMatch
var path := PackedVector2Array()
var tint := Color.WHITE
var title := ""
var start := 0.0


func show_line(m: DuelMatch, stroke: PackedVector2Array, school: String) -> void:
	duel = m
	path = stroke
	start = m.clock
	tint = Caster.school_color(school).lerp(Color.WHITE,0.44)
	title = Loc.t(school.capitalize())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	queue_redraw()


func _process(_dt: float) -> void:
	if not is_instance_valid(duel) or duel.phase != "fight" or duel.clock - start >= LIFE:
		queue_free()
	else:
		modulate.a = clampf((LIFE-(duel.clock-start))*3,0,1)
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(duel) or path.size() < 3:
		return
	var age := maxf(0.0,duel.clock-start)
	var progress := minf(1.0, fmod(age,CYCLE) / 1.48)
	var k := clampf(minf(size.x/1280.0,size.y/720.0),0.65,1.65)
	var center := Vector2(size.x-112.0*k,size.y*0.54)
	var ink := Color("efc36b")
	var font := HubFonts.face(true)
	var font_size := maxi(12,roundi(17*k))
	var width := maxf(142*k, font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x + 16*k)
	center.x = minf(center.x,size.x-16*k-width*0.5)
	var rect := Rect2(center-Vector2(width*0.5,73*k),Vector2(width,146*k))
	var ghosts := Transform2D(0,Vector2.ONE*96*k,0,center-Vector2(48,34)*k) * path
	draw_rect(rect,Color(0.05,0.06,0.12,0.83))
	draw_rect(rect,Color(ink,0.66),false,1.4*k)
	draw_string(font,rect.position+Vector2(0,23*k),title,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,tint)
	draw_polyline(ghosts,Color(tint,0.37),3.0*k,true)
	var last := int(progress * (ghosts.size()-1))
	if last>0:
		draw_polyline(ghosts.slice(0,last+1),tint,3.5*k,true)
	draw_circle(ghosts[0],5.5*k,ink)
	if progress<1.0:
		draw_circle(ghosts[last],3.7*k,Color.WHITE)

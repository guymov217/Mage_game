extends Control
## Shared spectator sheet. Real positions and ward/KO flags from the authority.
## Lines show recent movement. A spark means release, not a claimed impact.
const Draft := preload("res://scripts/duel/draft_view.gd")
const Stage := preload("res://scripts/duel/league/gallery_stage.gd")
const Feed := Stage.Feed
const WaveView := preload("res://scripts/duel/league/gallery_wave_view.gd")
const GOLD := Color("e9bb72")
const PAPER := Color("ffeed0")
const SOFT := Color("a9c2cc")
const COLORS := ["70ebd9","ffc76d","ee8fb6","93bfff","d3f17f","c0a1ff","ff8e67","fff9e7"]
const WIDTH := 1440.0
const HEIGHT := 810.0
var status := "Joining the courtyard..."
var sheet := {}
var scores := []
var selected := -1
var stage: Stage
var wave_view: WaveView
var wave := {}
var leaders := []
var last := -1
var trails := {}
var bell_states := PackedByteArray()
var pedestals := PackedVector2Array()
var _clock := 0.0
var _font: Font
var _heading: Font


func _ready() -> void:
	_font = HubFonts.face(false)
	_heading = load("res://art/fonts/Cinzel.ttf") if Loc.code()=="en" else HubFonts.face(true)


func accept(frame: Dictionary) -> void:
	var keep_stage := stage!=null and frame.has("scene")
	if not status.is_empty() or sheet.is_empty() or sheet.session!=frame.session or sheet.round!=frame.round \
			or sheet.arena!=frame.arena or sheet.area!=frame.area or sheet.teams!=frame.teams or sheet.coop!=frame.coop \
			or scores.size()!=frame.score.size():
		close_stage()
		trails.clear()
		selected = -1
		leaders.clear()
		pedestals = Feed.market_layout(frame.arena,frame.area,frame.score.size(),frame.teams,frame.coop)
	sheet = frame
	scores = frame.score
	bell_states = Feed.bell_states(frame)
	wave = Feed.Wave.read(frame.wave) if frame.has("wave") else {}
	last = Time.get_ticks_msec()
	status = ""
	for slot in scores.size():
		var figure: Array = sheet.figures[slot]
		if not trails.has(slot):
			trails[slot] = []
		var line: Array = trails[slot]
		if figure[1] or (not line.is_empty() and line.back().distance_to(figure[0])>4.0):
			line.clear()
		line.append(figure[0])
		if line.size()>16:
			line.pop_front()
	if keep_stage:
		_update_stage()
	elif stage!=null:
		close_stage()
	queue_redraw()


func _update_stage() -> void:
	if stage==null:
		stage = Stage.new()
		var friends: int = 0 if sheet.coop else sheet.figures.size()
		stage.install(self,sheet.area,sheet.arena,friends,sheet.teams)
	var colors := []
	for slot in scores.size():
		colors.append(_color(slot))
	stage.accept(sheet,colors,selected)
	stage.set_bells(bell_states)
	if not wave.is_empty() and wave_view==null:
		wave_view = WaveView.new()
		stage.add_child(wave_view)
	if wave_view!=null:
		wave_view.present(wave)


func toggle_stage() -> void:
	if stage!=null:
		close_stage()
	elif status.is_empty() and sheet.has("scene"):
		_update_stage()
	queue_redraw()


func close_stage() -> void:
	wave_view = null
	if stage!=null:
		stage.queue_free()
		stage = null


func verdict(packet: Dictionary) -> void:
	close_stage()
	wave = {}
	bell_states = PackedByteArray()
	scores = packet.score
	if sheet.is_empty() or sheet.session!=packet.session:
		sheet = {}
		trails.clear()
	status = "Match cancelled" if packet.winner==-2 else ("Draw" if packet.winner==-1 else "Winner")
	leaders.clear()
	if packet.coop:
		status = "Victory" if packet.winner==0 else ("Defeat" if packet.winner==-1 else "Match cancelled")
	elif packet.winner>=0:
		for index in scores.size():
			if index==packet.winner or (packet.teams and RoundRules.team_leader(index,scores.size())==packet.winner):
				leaders.append(index)
	selected = -1
	queue_redraw()


func choose(step: int) -> void:
	if scores.is_empty():
		return
	selected = -1 if step==0 else posmod((0 if selected<0 and step<0 else selected)+step,scores.size())
	if stage!=null:
		stage.follow(selected)
	queue_redraw()


func _process(dt: float) -> void:
	if not status.is_empty():
		if not wave.is_empty():
			wave = {}
		return
	# A stalled feed is unknown. Never let an old warning keep ringing.
	if not bell_states.is_empty() and Time.get_ticks_msec()-last>500:
		bell_states = PackedByteArray()
		if stage!=null:
			stage.set_bells(bell_states)
	if not wave.is_empty() and Time.get_ticks_msec()-last>500:
		wave = {}
		if wave_view!=null:
			wave_view.present(wave)
	_clock += dt
	if _clock>0.033:
		_clock = 0.0
		queue_redraw()


func _words(text: String, at: Vector2, pt: int, color: Color, space: float, heading := false) -> void:
	var face: Font = _heading if heading else _font
	while pt>12 and face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>space:
		pt -= 1
	draw_string(face,at-Vector2(space*0.5,0),text,HORIZONTAL_ALIGNMENT_CENTER,space,pt,color)


func _diamond(pos: Vector2, radius: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([pos+Vector2.UP*radius,pos+Vector2.RIGHT*radius,pos+Vector2.DOWN*radius,pos+Vector2.LEFT*radius]),tint)


func _point(p: Vector2) -> Vector2:
	var area: Rect2 = sheet.area
	var centre := area.get_center()
	var magnify := 1.0
	if selected>=0 and selected<sheet.figures.size():
		centre = sheet.figures[selected][0]
		magnify = 1.6
	var relative := (p-centre)*magnify*minf(840.0/area.size.x,504.0/area.size.y)
	return Vector2(523,425) + relative.clamp(Vector2(-440,-263),Vector2(440,263))


func _color(i: int) -> Color:
	if sheet.get("teams",false):
		return Color(COLORS[0 if i<scores.size()/2.0 else 2])
	return Color(COLORS[i])


func _plot_wave() -> void:
	var title := Loc.t("Wave %d") % wave.wave
	if wave.phase=="rest":
		title = Loc.t("Waves cleared") + "   %d" % wave.wave
	_words(title + " / 10",Vector2(1214,180),29,GOLD,324)
	# Each line describes one visible species on the board, never the
	# number of hidden creatures or future arrivals.
	var keys := []
	var area: Rect2 = sheet.area
	var centre: Vector2 = sheet.figures[selected][0] if selected>=0 else area.get_center()
	var scale_px := minf(840.0/area.size.x,504.0/area.size.y)*(1.6 if selected>=0 else 1.0)
	var panel := Rect2(45,124,956,597)
	for row: Dictionary in wave.enemies:
		var tone := Color(WaveView.TONES[row.kind])
		if not keys.has(row.kind):
			var y := 620.0+keys.size()*26
			_diamond(Vector2(1064,y-6),7.0,tone)
			_words(Loc.t(WaveView.TITLES[row.kind]),Vector2(1224,y),19,tone,292)
			keys.append(row.kind)
		if stage!=null:
			continue
		# Clip actual world-space segments. A large bell shockwave can
		# cross the panel even when its centre is off the magnified map.
		if row.radius>0.0:
			var mark: Vector2 = row.at
			var target := Vector2(523,425)+(mark-centre)*scale_px
			var radius := float(row.radius)*scale_px
			var lines := PackedVector2Array()
			var prev := target+Vector2.RIGHT*radius
			for i in range(1,97):
				var next := target+Vector2.from_angle(TAU*i/96.0)*radius
				if panel.has_point(prev) and panel.has_point(next):
					lines.append(prev)
					lines.append(next)
				prev = next
			if not lines.is_empty():
				draw_multiline(lines,tone,3.0)
		var p := Vector2(523,425)+(Vector2(row.pos.x,row.pos.z)-centre)*scale_px
		if panel.grow(-19).has_point(p):
			_diamond(p,17.0,Color("100f21"))
			_diamond(p,14.0,tone)
			_diamond(p,6.0,Color("261a33"))


func _plot_bells() -> void:
	for i in bell_states.size():
		if bell_states[i]==Feed.Bell.SPENT:
			continue
		var pos := _point(pedestals[i])
		# In the magnified view, omit off-screen fixtures instead of
		# pinning a false warning to the edge of the map.
		if absf(pos.x-523)>=440 or absf(pos.y-425)>=263:
			continue
		var active := bell_states[i]==Feed.Bell.WARNING
		var brass := Color("ffdc65") if active else GOLD
		draw_circle(pos,11.0,Color("502641"))
		draw_circle(pos+Vector2.UP*2,5.0,brass)
		draw_rect(Rect2(pos+Vector2(-5,-2),Vector2(10,6)),brass)
		draw_line(pos+Vector2(-7,4),pos+Vector2(7,4),brass,2.0,true)
		draw_circle(pos+Vector2.DOWN*7,1.6,brass)
		if active:
			for direction in [0.0,PI]:
				for radius in [14.0,19.0]:
					draw_arc(pos,radius,direction-0.67,direction+0.67,12,brass,2.5,true)


func _plot(index: int) -> void:
	var fig: Array = sheet.figures[index]
	var pos := _point(fig[0])
	var tint := _color(index)
	var line: Array = trails[index]
	if selected>=0 and selected!=index:
		tint = tint.darkened(0.37)
	for i in range(1,line.size()):
		draw_line(_point(line[i-1]),_point(line[i]),Color(tint,0.05+0.56*i/line.size()),1.5+3.0*i/line.size(),true)
	if fig[1]:
		for v in [Vector2(8,8),Vector2(8,-8)]:
			draw_line(pos-v,pos+v,Color(tint,0.56),3.0,true)
		return
	if selected==index:
		_diamond(pos,37,GOLD)
		_diamond(pos,34,Color("132436"))
	if fig[2]:
		draw_arc(pos,28,0,TAU,44,PAPER,3,true)
	var cap := PackedVector2Array([pos+Vector2(-20,11),pos+Vector2(-12,5),pos+Vector2(-3,-20),
		pos+Vector2(11,-25),pos+Vector2(5,-17),pos+Vector2(13,5),pos+Vector2(20,11),pos+Vector2(0,15)])
	draw_colored_polygon(cap,tint)
	_words("ABCDEFGH"[index],pos+Vector2(0,9),17,Color("0a1820"),26,true)
	if status.is_empty() and not fig[3].is_empty():
		var spark := Wizard.school_color(fig[3])
		for ray in 8:
			var axis := Vector2.from_angle(PI*ray/4)
			draw_line(pos+axis*31,pos+axis*(44 if ray%2==0 else 38),spark,3,true)


func _grid() -> void:
	draw_rect(Rect2(42,121,962,603),Color("102435"))
	for i in 24:
		var x := 63.0+40*i
		draw_line(Vector2(x,122),Vector2(x,723),Color("1b3546"),1.0)
	for i in 15:
		var y := 143.0+40*i
		draw_line(Vector2(43,y),Vector2(1003,y),Color("1b3546"),1.0)
	for i in 3:
		draw_arc(Vector2(523,425),82*(i+1),0,TAU,120,Color("214459"),1.0,true)
	for j in 16:
		var dir := Vector2.from_angle(j*TAU/16)
		draw_line(Vector2(523,425)+dir*231,Vector2(523,425)+dir*(262 if j%4==0 else 251),Color("436073"),2.0,true)


func _draw() -> void:
	if size.x<1 or size.y<1:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("090e1d"))
	var zoom := minf(size.x/WIDTH,size.y/HEIGHT)
	draw_set_transform((size-Vector2(WIDTH,HEIGHT)*zoom)*0.5,0,Vector2.ONE*zoom)
	if stage!=null:
		draw_texture_rect(stage.get_texture(),Rect2(42,121,962,603),false)
	else:
		_grid()
	for box in [Rect2(42,121,962,603),Rect2(1030,121,368,603)]:
		draw_rect(box,Color("977951"),false,1.5)
		for corner in [box.position,box.end,Vector2(box.position.x,box.end.y),Vector2(box.end.x,box.position.y)]:
			_diamond(corner,5.5,GOLD)
	_words(Loc.t("The gallery"),Vector2(205,78),40,GOLD,330,true)
	var banner := Loc.t(status) if not status.is_empty() else Draft.arena_title(sheet.arena)
	_words(banner,Vector2(713,76),36,PAPER,607,true)
	if not sheet.is_empty() and scores.size()==sheet.figures.size():
		var time := int(sheet.clock)
		var live := "%02d:%02d" % [int(time/60.0),time%60] if Time.get_ticks_msec()-last<3500 or not status.is_empty() else "– – : – –"
		_words("◇ %d    /    %s" % [sheet.round,live],Vector2(1214,76),31,SOFT,340)
		if status.is_empty() and not wave.is_empty():
			_plot_wave()
		if stage==null:
			_plot_bells()
			for i in scores.size():
				if i!=selected:
					_plot(i)
			if selected>=0 and selected<scores.size():
				_plot(selected)
	if not scores.is_empty():
		var gap := minf(90,554.0/scores.size())
		for i in scores.size():
			var y := 422.0+(i-(scores.size()-1)*0.5)*gap
			var shade := _color(i)
			draw_rect(Rect2(1047,y-28,334,56),Color("26394d") if selected==i or i in leaders else Color("111e30"))
			_diamond(Vector2(1086,y),21,shade)
			_words("ABCDEFGH"[i],Vector2(1086,y+8),19,Color("10202e"),36,true)
			var fig: Array = sheet.figures[i] if status.is_empty() else [Vector2.ZERO,false,false,""]
			var cue := "★" if i in leaders else ("×" if fig[1] else (Loc.t("Ward") if fig[2] else ""))
			if not fig[3].is_empty() and status.is_empty():
				cue = Loc.t(String(fig[3]).capitalize())
			_words(cue,Vector2(1198,y+8),21,PAPER,168)
			_words(str(scores[i]),Vector2(1335,y+11),32,GOLD,82,true)
	if status.is_empty() and sheet.has("scene"):
		var next_view := Loc.t("3D view") if stage==null else Loc.t("2D map")
		_words("C   "+next_view,Vector2(160,778),22,GOLD,224)
		_words(Loc.t("Arrows to follow   /   Space to show all"),Vector2(640,778),22,SOFT,697)
	else:
		_words(Loc.t("Arrows to follow   /   Space to show all"),Vector2(523,778),22,SOFT,938)
	_words("Esc   "+Loc.t("Leave"),Vector2(1214,778),22,GOLD,336)

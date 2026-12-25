extends CanvasLayer
## The danger he does not see (boss_ground.gd): he looks up at a body over him, or the other way, and a shape on the floor under him
## is about to strike. Points of the coming matter rise into his picture from the side the danger lies on, in its own colour, higher
## the nearer the strike. Nothing shows for a danger that is in the picture, or that he does not stand in.
const Look := preload("res://scripts/creatures/boss_ground_look.gd")
var ground
var _paper: Control
var _by := {}        # a danger's id -> how much of its warning shows, 0..1


static func attach(g) -> void:
	var e = new()
	e.name = "BossEdge"
	e.layer = 4
	e.ground = g
	g.add_child(e)


func _ready() -> void:
	_paper = Control.new()
	_paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.draw.connect(_draw_edge)
	add_child(_paper)


func _process(dt: float) -> void:
	var due := {}
	for h: Dictionary in ground.list:
		if ground.unseen(h):
			due[h.id] = true
			_by[h.id] = minf(1.0,float(_by.get(h.id,0.0))+dt/0.12)
	for id in _by.keys():
		if not due.has(id):
			_by[id] = float(_by[id])-dt/0.2
			if _by[id] <= 0.0:
				_by.erase(id)
	visible = not _by.is_empty()
	if visible:
		_paper.queue_redraw()


func _draw_edge() -> void:
	var c: Dictionary = ground.cfg("rules").edge
	var size := _paper.size
	var u := size.y*float(c.cell)
	for h: Dictionary in ground.list:
		var k := float(_by.get(h.id,0.0))
		if k <= 0.0:
			continue
		var tone: Color = Look.glow(h.look)
		var near := 1.0-clampf(ground.eta(h)/float(c.show_s),0.0,1.0)
		# Straight behind him or under his feet it comes from below; a danger at his side leans to that side.
		var cam: Camera3D = ground.d.yard.magister
		var to: Vector3 = ground._flat((h.at as Vector3)-ground.d.player())
		var lean := clampf(to.dot(ground._flat(cam.global_transform.basis.x))/4.0,-1.0,1.0)
		var mid := size.x*(0.5+0.32*lean)
		var wide := size.x*float(c.wide)*0.5
		var n := int(wide*2.0/(u*1.5))
		for i in n:
			var x := mid-wide+(i+0.5)*u*1.5
			var fall := 1.0-pow(absf(x-mid)/wide,2.0)
			var beat := 0.65+0.35*sin(i*2.4+float(h.age)*(7.0+9.0*near))
			var high := (float(c.low)+(float(c.high)-float(c.low))*near)*fall*beat*k
			var rows := ceili(high)
			for j in rows:
				var s := u*(1.0-0.45*float(j)/maxf(1.0,rows))
				var at := Vector2(x,size.y-(j+0.5)*u*1.25)
				_paper.draw_rect(Rect2(at-Vector2.ONE*(s*0.5+u*0.14),Vector2.ONE*(s+u*0.28)),Color(0.03,0.02,0.06,0.75*k))
				_paper.draw_rect(Rect2(at-Vector2.ONE*s*0.5,Vector2.ONE*s),Color(tone.lerp(Color.WHITE,0.35*near*float(j == rows-1)),k))

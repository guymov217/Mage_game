extends CanvasLayer
## A reversible preview. Only Equip writes to the profile.
signal closed
const Parts := preload("res://scripts/duel/wand_parts.gd")
const GOLD := Color("ffc462")
const INK := Color("121627")
const PAPER := Color("f8e7c9")
const COOL := Color("94e9da")
const DIM := Color("b5bed4")
var code := 0
var slot := 0
var canvas: Control
var _factor := 1.0
var _corner := Vector2.ZERO
var _closing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 42
	code = Parts.saved(Save)
	canvas = Control.new()
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_paint)


func _text(s: String, x: float, y: float, size: int, c: Color, bold := false, limit := -1.0) -> void:
	var face := HubFonts.face(bold)
	var text := Loc.t(s)
	var extent := limit if limit>0.0 else 955.0-x
	var measured := face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var px := mini(size,maxi(12,floori(size*extent/maxf(1,measured))))
	canvas.draw_string(face, Vector2(x,y), text, HORIZONTAL_ALIGNMENT_LEFT, int(extent), px, c)


func _box(x: float, y: float, w: float, h: float, color: Color) -> void:
	canvas.draw_rect(Rect2(x,y,w,h),color)


func _paint() -> void:
	var viewport := canvas.size
	_factor = minf(viewport.x/1050.0,viewport.y/690.0)
	_corner = (viewport-Vector2(984,606)*_factor)*0.5
	canvas.draw_rect(Rect2(Vector2.ZERO,viewport),Color("060913ae"))
	canvas.draw_set_transform(_corner,0.0,Vector2.ONE*_factor)
	_box(0,0,984,606,INK)
	canvas.draw_rect(Rect2(0,0,984,606),Color("956e37"),false,2.0)
	_text("ORDAN    /    ACADEMY",34,40,18,GOLD,true)
	_text("The Wand House",33,88,44,PAPER,true,415.0)
	_text("64 builds     /     Standard wand in ranked games and cups",456,51,20,DIM,false,491.0)
	_text("Esc    Cancel",835,84,19,PAPER,true)
	_box(32,110,920,116,Color("0b101e"))
	var shaft := Color(Parts.PAINT[0][Parts.part(code,0)])
	var heart := Color(Parts.PAINT[1][Parts.part(code,1)])
	var gem := Color(Parts.PAINT[2][Parts.part(code,2)])
	for i in 18:
		var w := 30-i
		_box(142+i*38,168-w/2.0,39,w,shaft.darkened(0.17*(i%2)))
		_box(142+i*38,168-w/2.0,39,3,shaft.lightened(0.34))
	for i in 6:
		_box(151+24*i,151,10,34,GOLD.darkened(0.27))
	_box(297,159,502,16,Color("201729"))
	_box(297,164,502,6,heart)
	for x in [135,290,803]:
		_box(x,148,17,40,GOLD)
		_box(x+5,145,6,46,heart)
	for i in 5:
		canvas.draw_circle(Vector2(844,168),50-i*6,Color(gem,0.075))
	for j in 9:
		var w := 8+(4-absi(4-j))*10
		_box(844-w/2.0,142+6*j,w,6,gem.lightened(0.48-0.085*j) if j<6 else gem.darkened(0.11*(j-5)))
	_text("Shaft",142,213,17,DIM)
	_text("Core",487,213,17,DIM)
	_text("Gem",825,213,17,DIM)
	for j in 3:
		var k := Parts.part(code,j)
		var y := 242+66*j
		_box(32,y,920,59,Color("273047") if j==slot else Color("1b2032"))
		_box(32,y,4,59,GOLD if j==slot else Color("303a50"))
		_text(["Shaft","Core","Gem"][j],52,y+38,21,GOLD,true,88.0)
		_text("<",147,y+38,24,PAPER,true)
		_text(Parts.NAMES[j][k],187,y+39,24,PAPER,true,160.0)
		_text(">",355,y+38,24,PAPER,true)
		var note := String(Parts.NOTES[j][k])
		if j == 1 and Parts.iron_pin(code):
			note = "Iron pin. Magnets can pull it from a wet hand."
		if j==2 and k!=0:
			note=Loc.t("%s +6% power, other schools -4%").replace("%s",Loc.t(note))
		_text(note,406,y+37,20,COOL,false,534.0)
	_text("Total bonuses are capped at +12% power and +22% bolt speed.",36,466,19,DIM,false,906.0)
	_text("Choose with arrows or click a row.    R    Reset",36,521,21,PAPER,false,621.0)
	_text("Equipped for training, academy trials and private group rooms.",36,565,19,DIM,false,621.0)
	_box(685,496,267,71,GOLD)
	_text("Enter     Equip wand",714,540,25,INK,true,219.0)


func _close(accept: bool) -> void:
	if _closing:
		return
	_closing = true
	if accept:
		Save.set_value(Parts.KEY, code)
	closed.emit()
	queue_free()


func handle_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		match k:
			KEY_UP,KEY_DOWN: slot=posmod(slot+(-1 if k==KEY_UP else 1),3)
			KEY_LEFT,KEY_RIGHT: code=Parts.cycle(code,slot,-1 if k==KEY_LEFT else 1)
			KEY_ENTER,KEY_KP_ENTER: _close(true)
			KEY_R: code=0
			KEY_ESCAPE,KEY_I: _close(false)
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var p: Vector2 = (event.position-_corner)/maxf(0.01,_factor)
		if Rect2(685,496,267,71).has_point(p):
			_close(true)
		elif Rect2(810,59,160,42).has_point(p):
			_close(false)
		else:
			for j in 3:
				if Rect2(32,242+j*66,920,59).has_point(p):
					slot=j
					code=Parts.cycle(code,j,-1 if p.x<177 else 1)
	canvas.queue_redraw()
	return true

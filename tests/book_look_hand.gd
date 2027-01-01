extends "res://tests/fav_book_hand.gd"
## The sketch's hand and pose (fav_book_hand.gd) round the real book of the new look (book_model.gd): pictures only, until the
## held book of the book branch wears it.
const Model := preload("res://scripts/ordan/book/book_model.gd")
var model := Model.new()
const LOW := 0.044          # (it stands deeper in the hand than the sketch did: palm under the spine, thumb on the page)
var _page := -1


func _init() -> void:
	super()
	back_m = 0.100
	for n: VisualInstance3D in find_children("*", "VisualInstance3D", true, false):
		if n != _grip:
			n.layers = 0
	add_child(model)
	model.position.y = -LOW
	model.scale = Vector3.ONE / zoom          # (the hand measures in its own sketch's units)


func set_cards(rows: Array, page: int) -> void:
	if page != _page and _page >= 0 and unfold > 0.9:
		model.turn_page()
	_page = page
	model.show_spell(rows[page])
	model.set_ribbons(rows, page)


func set_recipe(_a: PackedVector2Array, _b: PackedVector2Array, _ink_a: Color, _ink_b: Color, _form: String, _title: String) -> void:
	pass


func _process(dt: float) -> void:
	super(dt)
	model.unfold(smoothstep(0.0, 1.0, unfold))
	model.tick(dt)

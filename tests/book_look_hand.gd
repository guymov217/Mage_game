extends "res://tests/fav_book_hand.gd"
## The sketch's hand and pose (fav_book_hand.gd) round the real book of the new look (book_model.gd): pictures only, until the
## held book of the book branch wears it.
const Model := preload("res://scripts/ordan/book/book_model.gd")
var model := Model.new()
const LOW := 0.029          # (this book is less tall than the sketch's)
var _page := -1


func _init() -> void:
	super()
	back_m = 0.052
	for n: VisualInstance3D in find_children("*", "VisualInstance3D", true, false):
		if n != _grip:
			n.layers = 0
	add_child(model)
	model.position.y = -LOW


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
	# (the thumb of _hold, seen from the book's own frame)
	var s := float(_wizard.f.arm["L"].fore.part_scale) if is_instance_valid(_wizard) and is_instance_valid(_wizard.f) else 1.0
	var size := zoom
	var left := -1.0 if _wizard.wand_side() == "R" else 1.0
	model.thumb(Vector2(left * (0.019 * s - along) / size, (0.030 * s - RISE * size) / size + LOW) if unfold >= 1.0 else Vector2.INF)

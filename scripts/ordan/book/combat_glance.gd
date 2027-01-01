extends Node
## The reader's own half of the book in his empty hand (docs/tech/spellbook.md): the keys, the page and the leafing, on his
## own machine only. F or the left shoulder opens it and holds it up close; let go, it stays beside him, lower, until the
## spell on the page has been cast; pressed again it is put away. The wheel leafs as long as it is open, and with F held 1 to 4
## open it at that ribbon. There is nothing on the screen: the recipe is drawn on the pages. Whether the hand can hold it is
## OffHandBook's (and the host's) word.
## The pages are chosen and cut when the court is built (renew), and again when the academy's book was open over it: what he
## discovers in a fight has its page the next time, for nothing is cut from cells while he fights.
const Hand := preload("res://scripts/ordan/book/off_hand_book.gd")
const Pages := preload("res://scripts/ordan/book/glance_pages.gd")

const GROUP := &"ordan_quick_book"   ## (the academy's book tells it when a ribbon or a name has changed)

var input: CasterInput
var caster: Caster
var cards: Array = []
var page := 0
var showing := false             ## the key is down: held up close
var _preset: Array
var _renewed := 0
var _ready_for: Node3D           ## the book in which the pages lie
var _hand: Node                  ## the book of the body he has now (a return brings a new one)


static func attach(court: Node, ci: CasterInput, cs: Caster, recipes: Array = []) -> Node:
	var g := new()
	g.name = "QuickBook"
	g.input = ci
	g.caster = cs
	g._preset = recipes.slice(0, Pages.LIMIT)
	court.add_child(g)
	ci.book_key.connect(g._key)
	ci.book_leaf.connect(g.step_page)
	ci.book_page.connect(g.open_at)
	ci.stroke_started.connect(func(_h: int, _at: Vector3): g.lower())
	cs.cast.connect(func(ev: CastEvent):
		if ev.spec != null:
			g.spoke(ev.spec.subject, ev.spec.payload, ev.spec.form))
	g.add_to_group(GROUP)
	g._prepare.call_deferred()
	return g


static func of(court: Node) -> Node:
	return court.get_node_or_null(^"QuickBook") if is_instance_valid(court) else null


## His hand's book, whichever body he is in.
func hand() -> Node:
	var b := Hand.of(input.wizard) if is_instance_valid(input) else null
	if b != _hand:
		_hand = b
		if b != null:
			b.opened.connect(_opened)
			b.shut.connect(_shut)
	return b


func is_open() -> bool:
	var b := hand()
	return b != null and b.open


## Everything before he first needs it: the pages chosen and cut, and the book drawn once too small to see, so that nothing is
## compiled or built in the middle of a fight.
func _prepare() -> void:
	await renew()
	if is_inside_tree() and is_instance_valid(_ready_for) and DisplayServer.get_name() != "headless":
		await _ready_for.warm()


## Chooses the pages anew and cuts what is missing, a leaf a frame. Until that is done he has the pages he had.
func renew() -> void:
	_renewed += 1
	var mine := _renewed
	var b := hand()
	if b == null:
		return
	var next: Array = Pages.pages(caster) if _preset.is_empty() else _preset
	var v: Node3D = b._body()
	v.reader = input.cam
	for card: Dictionary in next:
		await v.cut(card)
		if mine != _renewed or not is_instance_valid(v) or not is_inside_tree():
			return
	await v.cut_ribbons(next)
	if mine == _renewed and is_instance_valid(v) and is_inside_tree():
		_take(next)
		_ready_for = v


func _take(next: Array) -> void:
	var old := _key_of(cards[page]) if page < cards.size() else ""
	cards = next
	page = 0
	for i in cards.size():
		if _key_of(cards[i]) == old:
			page = i
	if is_open():
		_show()


func _show() -> void:
	_hand.volume.set_recipe(cards[page] if page < cards.size() else {}, cards, page)


static func _key_of(card: Dictionary) -> String:
	return "%s>%s/%s" % [card.school_a, card.school_b, card.form]


func _key(down: bool) -> void:
	if down:
		if is_open() or (hand() != null and _hand.stowed):
			showing = false
			input.book(false)
		elif hand() != null and not get_tree().paused:
			showing = true
			input.book(true)
			showing = _hand.open
	else:
		lower()


## He lets the key go, or begins to draw: the book comes down beside him, still open. A book with nothing in it is put away.
func lower() -> void:
	if not showing:
		return
	showing = false
	if is_open():
		_hand.volume.reading = false
		if cards.is_empty():
			input.book(false)


func _opened() -> void:
	if cards.is_empty():          # (before the first ones were ready)
		_take(Pages.pages(caster) if _preset.is_empty() else _preset)
	var v: Node3D = _hand.volume
	v.reader = input.cam
	v.reading = showing
	_show()


func _shut(why: String) -> void:
	showing = false
	if why not in Hand.KEPT:
		page = 0   # (the blow lost him his page)


func step_page(way: int) -> void:
	if is_open() and cards.size() > 1:
		_leaf(posmod(page + way, cards.size()), way)


## F held and 1 to 4: at the ribbon that hangs there, first to last.
func open_at(slot: int) -> void:
	if is_open() and slot != page and slot < cards.size():
		_leaf(slot, signi(slot - page))


func _leaf(to: int, way: int) -> void:
	page = to
	_hand.volume.turn_page(way)
	_show()


## A spell left his wand (a guest's: the host said so). The one on the open page: he has used it, the book goes back.
func spoke(school: String, payload: String, form: String) -> void:
	if is_open() and page < cards.size() and _key_of(cards[page]) == "%s>%s/%s" % [school, payload, form]:
		showing = false
		put_away("cast")


func put_away(why: String) -> void:
	_hand.put_away(why)
	if _hand.replica:
		input.book(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_open():
		input.book(false)

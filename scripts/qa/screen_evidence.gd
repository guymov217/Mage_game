extends RefCounted
## Semantic screen checks for the headless portable-build smoke suite.
## Read only live nodes. Never capture a language, text, appearance or input.
const Book = preload("res://scripts/ordan/book/book_view.gd")


static func _live(node: Node) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and node.is_node_ready() \
		and not node.is_queued_for_deletion()


static func _shown(control: Control) -> bool:
	return _live(control) and control.is_visible_in_tree() and control.size.x>0 and control.size.y>0 \
		and control.scale.x>0 and control.scale.y>0 and control.modulate.a>0


static func _choices(root: Control, rows: Array, ids: Array) -> bool:
	if not _shown(root) or rows.size()!=ids.size() or rows.is_empty():
		return false
	for i in ids.size():
		var row: Array = rows[i]
		if row.size()!=2 or row[0]!=ids[i] or not row[1] is Control:
			return false
		var option := row[1] as Control
		if not _shown(option) or not root.is_ancestor_of(option):
			return false
		if option is Button:
			var button := option as Button
			if button.disabled or button.pressed.get_connections().is_empty():
				return false
		elif option.gui_input.get_connections().is_empty() or option.get_child_count()==0 \
				or not _shown(option.get_child(0) as Label):
			return false
	return true


static func _title(s: AcademySession, hub: AcademyHub) -> String:
	var title := s.title
	if not _live(title) or s.overlay!=title or title.hub!=hub or hub.wizard!=null \
			or not _live(title.cam) or not title.cam.current or s.state!=title.mode \
			or not _live(title.layer) or not title.layer.visible or not _live(title.logo):
		return ""
	if title.mode=="language" and title.items.is_empty() and not title.logo.visible:
		var ids := []
		for language: Array in Loc.LANGS:
			ids.append(language[0])
		if _choices(title.root,title.langs,ids):
			return "language"
	elif title.mode=="title" and title.langs.is_empty() and title.logo.visible and title.logo.get_child_count()>0:
		if _choices(title.root,title.items,["start","settings","quit"]):
			return "title"
	return ""


static func _preview(s: AcademySession, hub: AcademyHub) -> bool:
	var m := s.maker
	return _live(m) and s.overlay==m and m.hub==hub and not m.asking \
		and _live(m.cam) and m.cam.current and _live(m.layer) and m.layer.visible \
		and _live(hub.wizard) and hub.caster==null and m.row_nodes.size()>2 \
		and _choices(m.root,m.buttons,["randomise","undo","apply","cancel"])


static func _book(ui: HubUI) -> bool:
	var book := ui.book as Book
	if not _shown(book) or not _shown(book.sheet) or not book.can_process() \
			or not book.primer or book.rows.size()!=Book.EXAMPLES.size():
		return false
	for i in Book.EXAMPLES.size():
		var row := book.sheet.get_node_or_null("Row"+str(i)) as Button
		if not _shown(row) or row.disabled or row.pressed.get_connections().is_empty():
			return false
	return true


static func observe(s: AcademySession) -> Dictionary:
	# Route and destination are separate. In fresh profiles, both the ordinary
	# boot and the forced first run should actually present the language grid.
	if not _live(s) or not s.in_hub or not _live(s.ui) or not s.ui.visible \
			or not _live(s.input) or not s.input.can_process() or s.ui.paused:
		return {}
	var hub := s.scene as AcademyHub
	if not _live(hub) or hub.ui!=s.ui:
		return {}
	var paused := s.get_tree().paused
	var screen := ""
	if not paused and s.ui.book==null:
		if s.state in ["language","title"]:
			screen = _title(s,hub)
		elif s.state=="maker" and _preview(s,hub):
			screen = "maker"
	if s.state=="hub" and s.overlay==null and _live(hub.wizard) and _live(hub.caster) \
			and _live(hub.magister) and hub.magister.current and hub.caster.cam==hub.magister \
			and hub.caster.wizard==hub.wizard and hub.caster.human:
		if paused and not hub.caster.can_process() and _book(s.ui):
			screen = "grimoire"
		elif not paused and hub.caster.can_process() and s.ui.book==null:
			screen = "hub"
	if screen.is_empty() or s.boot not in ["boot","first_run","title","maker","hub","grimoire","demo"]:
		return {}
	return {"entry":s.boot,"screen":screen}

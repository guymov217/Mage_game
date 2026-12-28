extends "res://scripts/ordan/hub/lesson_panel.gd"
## The board at the Great Hall and the last page of the journal share a
## single record. Direct chapter practice never signs previous chapters.
const STAMP := "academy_graduation_v1"
const TIERS := ["trials","easy","normal","hard"]
const LEVELS := ["Academy trials","Easy","Normal","Hard"]
var result := false
var won := false
var totals := ""
var picked := 0


static func unlocked() -> bool:
	return Course.bookmark(7) == Course.pages(7)


static func complete() -> bool:
	for i in Course.BOOK.size():
		if Course.bookmark(i) != Course.pages(i):
			return false
	return true


static func graduated() -> bool:
	var stamp: Variant = Save.get_value(STAMP,"")
	return stamp is String and stamp=="seal" and complete()


static func sign(duel: DuelMatch) -> bool:
	if not duel.rector or duel.networked or not duel.decided or duel.winner != 0 \
			or duel.last.get("cause")=="forfeit" or duel.phase != "match_over":
		return false
	if complete() and duel.opts.get("rector_tier")=="trials" and not graduated():
		Save.set_value(STAMP,"seal")
	return true


func _ready() -> void:
	super._ready()
	picked = 2 if graduated() else 0


func summary(duel: DuelMatch) -> void:
	result=true
	won=duel.winner==0 and duel.last.get("cause")!="forfeit"
	totals="%d   –   %d" % [duel.score[0],duel.score[1]]
	if graduated():
		picked=maxi(1,TIERS.find(str(duel.opts.rector_tier)))
		if duel.opts.rector_tier=="trials":
			picked=2
	queue_redraw()


func choose(id: int) -> void:
	if id==9:
		leave()
	elif unlocked() and ((id==0 and not graduated()) or (id in [1,2,3] and graduated())):
		leave("rector",id)


func handle_input(ev: InputEvent) -> bool:
	if leaving:
		return true
	if ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_A:
				key_press(KEY_ENTER)
				return true
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
				key_press(KEY_LEFT if ev.button_index == JOY_BUTTON_DPAD_LEFT else KEY_RIGHT)
				return true
	if ev is InputEventMouseMotion:
		var id := hit(ev.position)
		if id in [1,2,3] and picked != id:
			picked = id
			queue_redraw()
	return super.handle_input(ev)


func key_press(k: Key) -> void:
	if k in [KEY_ENTER,KEY_KP_ENTER,KEY_E]:
		choose(picked)
	elif k in [KEY_1,KEY_2,KEY_3]:
		choose(k-KEY_1+1)
	elif graduated() and k in [KEY_LEFT,KEY_RIGHT]:
		picked=1+posmod(picked-1+(1 if k==KEY_RIGHT else -1),3)
		queue_redraw()


func _draw() -> void:
	if not result:
		draw_rect(Rect2(Vector2.ZERO,size), Color("070b19a3"))
	begin()
	var y := 508 if result else 249
	plate(Rect2(192,y,1016,260))
	var accent := MINT if won else GOLD
	line(Loc.t("The Great Hall").to_upper()+"     /     "+Loc.t("Academy Rector"),Vector2(230,y+40),620,21,accent,true)
	if result:
		line(totals,Vector2(992,y+51),170,36,accent,true,true)
	var title := Loc.t("Duel again") if graduated() else Loc.t("Duel")
	if result:
		title = Loc.t("Academy seal") if won and graduated() else (Loc.t("Victory") if won else Loc.t("Try again"))
	line(title,Vector2(230,y+91),875,40,PAPER,true)
	var note := Loc.t("Win two rounds to earn the Academy seal.")
	if not complete():
		note = Loc.t("Practice duel. Finish all eight chapters to earn the seal.")
	elif graduated():
		note = Loc.t("The last page is yours. The Rector awaits your next challenge.")
	line(note,Vector2(230,y+134),935,23,DIM)
	if graduated():
		for i in range(1,4):
			button(i,Rect2(230+(i-1)*206,y+168,194,56),(confirm_key()+"   " if picked==i else '')+Loc.t(LEVELS[i]),picked==i)
	else:
		button(0,Rect2(230,y+168,602,56),confirm_key()+"   "+Loc.t("Try again" if result else "Duel"),true)
	button(9,Rect2(852,y+168,318,56),Loc.t("Back to the courtyard" if result else "Back"))

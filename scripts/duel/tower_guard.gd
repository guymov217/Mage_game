extends "res://scripts/duel/rector_counter.gd"
## A second visit to a tower. The student is lent one defensive glyph
## under Ward. Their regular casting vocabulary stays exactly the same.
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Ribbon := preload("res://scripts/duel/tower_guard_view.gd")
const TELL := 1.22
var lesson: Node
var answer := ""
var guide: Ribbon
var fire_at := -1.0
var incoming: SpellFx
var last_hit := -1.0
var receipt := 0.0


func train(teacher: Node, m: DuelMatch) -> void:
	lesson = teacher
	answer = str(Grammar.school(lesson.subject).counter)
	name = "TowerCounter"
	teacher.add_child(self)
	setup(m.court,m.casters)
	m.bot.caster.charged.connect(_telegraph)
	if not m.headless() and is_instance_valid(m.court.hud):
		guide = Ribbon.new()
		guide.prepare(self, m)
		m.court.hud.add_child(guide)


func _active() -> bool:
	if not is_instance_valid(lesson) or lesson.finished or lesson.answered:
		return false
	var m: DuelMatch = lesson.duel
	return is_instance_valid(m) and not m.decided and m.court==court and m.phase=="fight" \
		and not m.networked and not m.opts.school_lab and not m.opts.coop and not m.rector \
		and not m.court.rules.over and not m.is_out(0) and not m.is_out(1)


func _can(slot: int) -> bool:
	return slot==0 and _active() and super._can(slot)


func _reading(cs: Caster) -> Dictionary:
	var opts := cs.read_opts()
	var glyph: String = Grammar.school(answer).symbol
	if glyph not in cs.symbols:
		opts.symbols = cs.symbols + [glyph]
	return opts


func _telegraph(ev: CastEvent) -> void:
	if _active() and ev.spec != null and ev.spec.subject == lesson.subject:
		incoming = null
		fire_at = lesson.duel.clock + TELL


func _price(ev: CastEvent, effects: Array) -> void:
	if not _active() or ev.slot!=1 or ev!=seats[1].last_event or ev.auto_fired or ev.fired_at<0.0 \
			or ev.caster!=seats[1].wizard or ev.result==null or ev.result.echo or ev.result.glyphs.size()!=1 \
			or ev.spec==null or ev.spec.subject!=lesson.subject or ev.spec.form!="bolt" or ev.spec.copies!=1 \
			or ev.spec.backfire or ev.spec.quality!=RecognitionResult.Quality.CLEAN or ev.spec.payload!="" \
			or ev.mana_before<=ev.mana_after or effects.size()!=1 or not effects[0] is SpellFx:
		return
	incoming = effects[0]
	ledger.clear()
	super._price(ev,effects)


func contact(p: SolidPieces.Piece, defender: Fighter, at: Vector3) -> bool:
	if not _active() or not is_instance_valid(incoming) or incoming.piece!=p or p.cast!=incoming.id \
			or p.school!=lesson.subject or p.caster!=seats[1].wizard.f or defender!=seats[0].wizard.f \
			or p.has_meta(&"space_crossed") or not ledger.has(p.cast):
		return false
	var cost := float(ledger[p.cast])
	if not super.contact(p,defender,at):
		return false
	# Only after the same live piece has turned and changed owner.
	last_hit = lesson.duel.clock
	receipt = cost * Tuning.f("defense.deflect_mana_refund")
	lesson.answered = true
	if not Ink.returned(lesson.subject):
		var prev: Variant = Save.get_value(Ink.RETURNS,{})
		var log: Dictionary = prev.duplicate() if prev is Dictionary else {}
		log[lesson.subject] = true
		Save.set_value(Ink.RETURNS,log,true)
	return true

extends Node
## The server owns surfaces. Only a local two-seat lab substitutes the
## academy physics bodies for the seven-school presenter's placeholders.
const Rules := preload("res://scripts/duel/party_rules.gd")
const Slide := preload("res://scripts/duel/party_slide.gd")
const Art := preload("res://scripts/duel/school_fx.gd")

var duel: DuelMatch
var slide: Slide
var lab: Node
var pending := {}
var limit: int


static func attach(m: DuelMatch) -> Node:
	if not Rules._authority(m) or m.opts.get("teams", false) or m.opts.get("cup", false) or m.opts.get("coop", false):
		return null
	var magic := new()
	magic.duel = m
	magic.name = "PartyMagic"
	magic.limit = int(Tuning.value("party.lab").max_tracked)
	m.court.add_child(magic)
	var surf := Slide.new()
	surf.name = "PartySlide"
	surf.duel = m
	m.court.add_child(surf)
	magic.slide = surf
	preload("res://scripts/duel/party_shaving.gd").attach(m, true)
	surf.patch_started.connect(magic._patch)
	m.court.solid.contacted.connect(magic._land)
	(m.court.get_node("DuelSpells") as DuelSpells).released.connect(magic._track)
	if m.opts.school_lab:
		magic.lab = load("res://scripts/duel/school_bolt.gd").new()
		magic.lab.duel = m
		magic.add_child(magic.lab)
	return magic


func _patch(kind: String, start: Vector3, end: Vector3, radius: float, life: float) -> void:
	Art.patch(duel.court, kind, start, end, radius, life)


func experimental(ev: CastEvent) -> bool:
	return lab != null and lab.launch(ev)


func _track(ev: CastEvent, copies: Array) -> void:
	var s := ev.spec
	if s.form != "bolt" or s.backfire or s.quality != RecognitionResult.Quality.CLEAN \
			or s.polarity != RecognitionResult.Polarity.NORMAL or s.subject not in ["water", "ice"] \
			or not (s.payload.is_empty() or (s.payload != s.subject and s.payload in ["water", "ice"])):
		return
	# One entry shared by all dots. Discard misses and expired court IDs
	# in insertion order, without walking all active missiles every tick.
	var group := {"used": false, "school": s.subject, "payload": s.payload, "power": clampf(s.power, 0.0, 1.0)}
	for fx: SpellFx in copies:
		if pending.size() >= limit:
			pending.erase(pending.keys()[0])
		pending[fx.id] = group


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not pending.has(p.cast) or p.form != "bolt" or not hit.first:
		return
	var group: Dictionary = pending[p.cast]
	pending.erase(p.cast)
	if group.used or p.ward_hit or hit.get("curtain", false) or not (hit.body or hit.floor or hit.normal.y > 0.7) or p.school != group.school:
		return
	group.used = true
	slide.land(group.school, group.payload, p.caster, hit.fighter, hit.at, hit.dir, group.power)

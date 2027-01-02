extends Node
## One name, one drawing: no two spells of a full book go by the same words, in any language.
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Paint := preload("res://scripts/ordan/book/book_paint.gd")
const Held := preload("res://scripts/ordan/book/held_volume.gd")
const Endings := preload("res://scripts/ordan/book/ending_help.gd")
const FORMS := ["bolt", "beam", "wall", "burst", "nova", "rune", "raise", "imbue", "mark", "tether", "orbit"]
## The grammar gives both orders of these one name, and no words of their own are translated yet: the owner's lead decides (Magma, Thaw,
## Molten Bronze, Wildfire, Mud, Spindrift, Freezing, Drowned, Grove, Hurled Stone, Bone and Stone, Blizzard, Glaze, Splinter, Conduction,
## Galvanism, Gilding, Birdlime, Puppet, Charcoal, Corpse Bloom, Tanning, Rust, Plumb, Rubber, Fool's Gold, Timber).
const WAITING := ["earth+fire", "fire+ice", "alchemy+fire", "fire+nature", "earth+water", "air+water", "ice+water", "necromancy+water", "nature+water",
	"earth+telekinesis", "earth+necromancy", "air+ice", "alchemy+ice", "ice+sound", "lightning+metal", "lightning+necromancy", "alchemy+lightning",
	"alchemy+telekinesis", "necromancy+psychic", "alchemy+shadow", "nature+necromancy", "alchemy+life", "alchemy+time", "alchemy+gravity",
	"alchemy+size", "alchemy+illusion", "alchemy+nature"]
var t


func test_no_two_spells_of_a_full_book_have_the_same_words() -> void:
	var was: String = Loc.code()
	for lang: Variant in Loc.LANGS:
		var code: String = lang.code if lang is Dictionary else (lang[0] if lang is Array else lang)
		Loc.apply(code)
		var by := {}
		for a: String in Paint.SCHOOLS:
			for b: String in [""] + Paint.SCHOOLS.keys():
				for form: String in FORMS:
					by.get_or_add(Book.title({"state": "known", "subject": a, "payload": b, "form": form}), []).append([a, b, form])
		var bad := []
		for line: String in by:
			for r: Array in by[line].slice(1):
				var two := [r[0], r[1]]
				two.sort()
				if r[2] != by[line][0][2] or "+".join(two) not in WAITING:
					bad.append("%s: %s" % [line, by[line]])
		t.check(bad.is_empty(), "%s: %d names stand for two drawings: %s" % [code, bad.size(), bad.slice(0, 6)])
		await get_tree().process_frame
	Loc.apply(was)


func test_both_orders_of_steam_are_told_apart_in_the_hand_too() -> void:
	var was: String = Loc.code()
	for code: String in ["en", "de", "ja"]:
		Loc.apply(code)
		for form: String in ["bolt", "wall", "beam"]:
			var said := []
			for pair: Array in [["fire", "water"], ["water", "fire"]]:
				said.append(Held.short_name(Book.title({"state": "known", "subject": pair[0], "payload": pair[1], "form": form}), Endings.form_name(form)))
			t.check(said[0] != said[1] and not (said[0] + said[1]).contains("·"), "%s %s: %s" % [code, form, said])
	Loc.apply(was)
	t.eq(Book.title({"state": "known", "subject": "fire", "payload": "water", "form": "bolt", "alias": "Kettle"}), "Kettle", "his own name goes first")

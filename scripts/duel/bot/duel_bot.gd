class_name DuelBot
extends Node
## A wizard the machine plays (docs/DESIGN.md build step 8: "בוט יריב שמצייר בעצמו עם רעש"; "הבוט מצייר כמו שחקן";
## "אימון מול בוט בחמש רמות"; docs/tech/duel_core.md, package D). It plays through the same input a player has: its own
## CasterInput (human = false) and Caster, its strokes drawn sample by sample by StrokeSynth through CasterInput.look (the
## player's own path: press, look per sample, unpress),
## read by the Recognizer and composed by the Grammar like anyone's; it never builds a SpellSpec. It aims with its own
## magister camera (never the current one) with a tier's aim error and reaction time, raises the Ward, dashes, and never
## reads a foe's glyph sooner than a player could (bot.read_floor_s after the trace takes its colour). Its eyes (BotEyes)
## get plain snapshot Dictionaries, never object references; no file under scripts/duel/bot/ names RecognitionResult,
## SpellSpec, `.samples` or a foe's `charge.ev` (a source scan in test_duel_bot enforces it).
## INTERFACE STUB (committed with the plan): package D owns this file (and scripts/duel/bot/*) and fills it in. Package C
## calls attach() for the bot's slot and reads `history`.

signal acted(entry: Dictionary)     ## every decision it carried out ({t, what, ...}): the deterministic log

var wizard: Wizard
var court: Courtyard
var tier := 3                       ## 1..bot.levels (data/tuning.json bot.tiers)
var seed_value := 0
var input: CasterInput
var caster: Caster
var cam: MagisterCam
var history: Array = []


## The bot on `w` in `c`, at `tier`, seeded by `seed_`. Package D fills it in (its own MagisterCam, CasterInput with
## human = false, Caster; its casts go to DuelSpells.current.execute like the player's).
static func attach(c: Courtyard, w: Wizard, tier_: int, seed_: int) -> DuelBot:
	var b := DuelBot.new()
	b.name = "DuelBot_" + w.name
	b.court = c
	b.wizard = w
	b.tier = clampi(tier_, 1, Tuning.i("bot.levels"))
	b.seed_value = seed_
	c.add_child(b)
	return b

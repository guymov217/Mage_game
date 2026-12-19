class_name VfxSeed
extends RefCounted
## Deterministic seeds for effects (bible 1.6): every random choice in an effect draws from an RNG seeded by
## (spell id, beat, sub-emitter index), so the same cast in a replay, a kill cam or on a networked peer looks the same.
## FNV-1a over the bytes, so the seed never depends on Godot's String.hash or on the run.

const FNV_OFFSET := 2166136261
const FNV_PRIME := 16777619
const MASK := 0xffffffff


static func fnv(text: String) -> int:
	var h := FNV_OFFSET
	for b in text.to_utf8_buffer():
		h = ((h ^ b) * FNV_PRIME) & MASK
	return h


## The seed of `beat` / sub-emitter `sub` of spell `spell_id`.
static func of(spell_id: int, beat: String, sub := 0) -> int:
	return fnv("%d|%s|%d" % [spell_id, beat, sub])


## A seeded RNG for the same triple.
static func rng(spell_id: int, beat: String, sub := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = of(spell_id, beat, sub)
	return r

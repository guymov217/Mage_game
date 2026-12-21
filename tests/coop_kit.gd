extends RefCounted
## Shorten only the wait for the next gate. Exercise real spawning, cleanup,
## wave completion and replacement bodies rather than setting the score.
static func accelerate(m: DuelMatch) -> void:
	var rules: Variant = m.coop_rules
	rules.due = m.clock
	if not rules.beasts.arrival.is_empty():
		rules.beasts.arrival.due = 0.0


static func defeat(m: DuelMatch) -> void:
	for a: Creature in m.coop_rules.beasts.active:
		a.memory.stress = a.memory.capacity

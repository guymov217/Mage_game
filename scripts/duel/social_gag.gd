extends RefCounted
## Whether a physical gag of the social rooms plays where `node` stands: its switch (party.fun) is on, and the running
## match is a party of friends (PartyRules._authority: the referee, never ranked, never a guest's copy), no cup, no teams, no
## co-op: the same rooms where an aimed throw exists (PartyThrow.eligible).
const Rules := preload("res://scripts/duel/party_rules.gd")


static func on(id: String, node: Node) -> bool:
	var m := DuelMatch.current
	return is_instance_valid(m) and is_instance_valid(m.court) and Rules._authority(m) and Rules.gag(id) \
		and not (m.opts.get("cup", false) or m.opts.get("teams", false) or m.opts.get("coop", false)) \
		and is_instance_valid(node) and m.court.is_ancestor_of(node)

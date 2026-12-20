export const meta = {
  name: 'map-wrecksmith-physics-layer',
  description: 'Map the Wrecksmith physics layer (voxels, body, damage, destruction, harness, net) for porting into Ordan',
  phases: [
    { title: 'Read', detail: 'one reader per subsystem of Voxel_arena' },
    { title: 'Plan', detail: 'synthesize a porting plan for Ordan' },
  ],
}

const REPO = '/home/user/guymov217/voxel_arena'
const DOC = '/root/.claude/uploads/ba139d2d-dc60-57c8-ac78-ff84ba288c97/fd42de6b-ordan-design-doc.md'
const GODOT = '/opt/godot/Godot_v4.7.2-stable_linux.x86_64'

const CONTEXT = `
You are mapping an existing Godot 4.7 game, WRECKSMITH (repo at ${REPO}; read its CLAUDE.md and the relevant parts of README.md), so it can serve as the base of a NEW game, ORDAN.
Ordan (design doc in Hebrew at ${DOC}, ~1100 lines; the chapter "מה עובר מ-Wrecksmith" near the top and "MVP" near line 756 are the relevant parts) is a physics WIZARD DUEL game:
players draw symbols with the mouse (wand strokes) that become spells; spells are physical objects that burn/freeze/crush/knock voxel wizards.
Ordan keeps Wrecksmith's PHYSICS LAYER as-is: voxel bodies, body parts as rigid bodies on joints with a PD balance spring, falling and getting up, Jolt at 120 Hz,
per-voxel damage (cut/stab/blunt with depth from momentum, bones crack and break, limbs sever, bleeding, organs), fire (Fire.tick eats voxels, greek-fire puddles, water pot puts fire out),
stone (Medusa petrification), frost/poison/explosion/smoke arrows, Hand of Jupiter telekinesis (grab up to 12 m, 3 s, throw at 19 m/s), grappling code, armour plates that wear and fly off
(Ordan turns them into robe ward plates), Breakable props (marble, stone, wood, straw, clay) that break into pre-made chunks, the forge's voxel-weapon builder (Ordan builds wands from it),
net code (host authoritative, GodotSteam/ENet) and the 30 Hz kill-cam recording. Everything ABOVE the physics (gladiator look, melee weapons, swing attacks, coach/attributes, campaign ladder,
beasts' AI and bodies, Greek arena art, menus) is NOT carried over.
Godot binary: ${GODOT} (the project is already imported; you may run e.g. \`cd ${REPO} && timeout 300 ${GODOT} --headless --path . -- --test test_breakable\` to see how a suite runs, but do NOT modify any file in ${REPO}).
Work read-only. Be concrete: real file paths, real function names and signatures, real line numbers. Where you are unsure, say so instead of guessing.
`

const SCHEMA = {
  type: 'object',
  properties: {
    subsystem: { type: 'string' },
    summary: { type: 'string', description: 'how this subsystem works, 10-25 sentences, concrete' },
    files: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          path: { type: 'string' },
          lines: { type: 'integer' },
          role: { type: 'string' },
          port: { type: 'string', enum: ['copy-as-is', 'copy-and-strip', 'rewrite', 'skip'] },
          reason: { type: 'string' },
        },
        required: ['path', 'role', 'port', 'reason'],
      },
    },
    external_deps: { type: 'array', items: { type: 'string' }, description: 'autoloads, class_names, data files, scenes, shaders this subsystem needs from outside itself' },
    entry_points: {
      type: 'array',
      items: {
        type: 'object',
        properties: { name: { type: 'string' }, file_line: { type: 'string' }, signature: { type: 'string' }, what: { type: 'string' } },
        required: ['name', 'file_line', 'what'],
      },
      description: 'APIs Ordan code will call (spawn a body, apply a hit from a projectile, ignite, freeze, petrify, grab, break a prop, etc.)',
    },
    ordan_hooks: { type: 'array', items: { type: 'string' }, description: 'exactly where/how Ordan spells should plug in to this subsystem' },
    wrecksmith_specific: { type: 'array', items: { type: 'string' }, description: 'gladiator/melee/campaign specific parts to strip, with where they are' },
    tests_to_port: { type: 'array', items: { type: 'string' }, description: 'test suites (tests/test_*.gd) that cover the physics layer and should keep passing in Ordan' },
    risks: { type: 'array', items: { type: 'string' } },
  },
  required: ['subsystem', 'summary', 'files', 'external_deps', 'entry_points', 'ordan_hooks', 'wrecksmith_specific', 'tests_to_port', 'risks'],
}

const READERS = [
  { key: 'voxel-core', prompt: `Subsystem: the VOXEL CORE. Read scripts/voxel/*.gd (voxel_part.gd is 4.5K lines: map its sections), native/voxel_core.gdextension and an overview of extension/src (C++), shaders/voxel*.gdshader, data/materials.json, and scripts/game/voxel_art.gd. Explain: how a voxel body part is represented, meshed (greedy, chunk), carved/damaged, fractured (open_fracture), skinned (skin.gd), and what a material is. What other code (fighter, Data autoload, Match) does voxel_part.gd reach into?` },
  { key: 'body', prompt: `Subsystem: the FIGHTER BODY and its physics. scripts/fighter/fighter.gd is 12K lines: map its sections (with line ranges) and separate (a) body construction (data/body.json, data/fine_body.json, fine_body.gd, fine_head.gd, physique.gd, anatomy.gd, pd.gd, fine_smooth.gd), joints, PD balance, standing/walking/falling/rising, held items (grip, swap hands, drop/pick up with G), from (b) melee combat (combat.gd, weapon.gd, swing_trail.gd), the bot (bot.gd), and gladiator looks (armor_style.gd, monster_look.gd). Find the minimum code path to spawn ONE standing body in a scene with no weapon, no Match, no bot, and how it is driven by input (scripts/game/player_input.gd, body.gd). How would a long robe and a pointed hat be added (the armour plate system in fine_armor.gd; helmets)? How does an arm break and sever, and how do the hands hold things?` },
  { key: 'damage', prompt: `Subsystem: DAMAGE AND WOUNDS. Find how a hit is applied to a body: cut/stab/blunt, depth from momentum (mass x speed), bone cracks and breaks (test_arm_cracks), severing (test_torn_off, test_torn_ends), bleeding (test_bleed_out), organs, brain/head hits, knockdowns. Find the exact function(s) a PROJECTILE (arrows in throwables.gd / arms.gd / items.gd, thrown props) calls to damage a fighter, and the special arrows (frost slows, poison, small explosion, smoke screen 3.2 m for 8 s). Read scripts/fighter/fire.gd (Fire.tick), scripts/fighter/stone.gd (petrification), burn_fx.gd, and how armour plates wear and fly off (fine_armor.gd; test_shed_armor, test_wear). Give the API Ordan spells should call for: a fire bolt, an ice shard (stab), a stone fist (blunt), a wind blade (cut), a push/knockback, setting a body part on fire, freezing/stiffening a joint, petrifying a limb.` },
  { key: 'environment', prompt: `Subsystem: ENVIRONMENT AND DESTRUCTION. Read scripts/game/breakable.gd (Breakable: marble, stone, wood, straw, clay, pre-made chunks, the 220 loose-piece cap), arena.gd, arena_maps.gd, map_props.gd, hazards.gd (liquids, greek fire puddles), throwables.gd (2.9K lines: pots, water pot that puts out fire, smoke, explosion), jupiter_fx.gd (Hand of Jupiter telekinesis), fx.gd, atmosphere.gd, scripts/game/voxel_art.gd, tools/gen_voxel_art.py + voxlib.py (how arena art .glb is generated). Explain how to build a NEW small map (a night-time academy courtyard with a fountain in the middle, marble columns and low walls that break, 12 m between two spawn points) reusing these, and what of arena.gd is Greek-arena specific (crowd, tiers, gates, sand). How are liquids/puddles represented (for water, oil, steam)? How does the telekinesis grab/throw work and what does it call?` },
  { key: 'harness', prompt: `Subsystem: BOOT, TEST HARNESS, PROBES, CAMERA AND INPUT. Read project.godot, scenes/main.tscn and its script, how command-line args \`-- --test <suite>\` and \`-- --probe <name>\` are parsed, tests/runner.gd (each test in its own physics world, determinism, seeding), a couple of small suites (e.g. tests/test_breakable.gd, tests/test_camera.gd), how screenshot probes work (tests/artshots.gd, tests/steamshots.gd or similar: how they render and save PNGs), the autoloads (scripts/autoload/*.gd: Data, Save, Net, Sfx, Loc, Music) and which of them the physics layer cannot live without, scripts/game/camera_rig.gd and scripts/game/player_input.gd and data/controls.json. Actually run one small suite headless and report how long it took and its output format. Recommend the minimal skeleton a new Godot project needs to host the ported physics layer and its tests.` },
  { key: 'net', prompt: `Subsystem: NETWORKING AND RECORDING (for later phases; map it, do not go deep into everything). Read scripts/net/*.gd, the net parts of scripts/game/match.gd (guest_message, snapshots), scripts/game/net_sim.gd, scripts/game/input_delay.gd, scripts/game/move_predictor.gd, scripts/game/killcam.gd (30 Hz recording) and how the two-process test in run_tests.sh works (--probe net_host / net_guest, STEAM_FAKE_DIR loopback). Explain the message flow host<->guest, what is sent per tick, how a guest's input reaches the host, how destruction/props are synced, and how the kill-cam buffer is stored (Ordan wants to reuse it for replays and for a Time school "rewind 2 s"). Say what Ordan can reuse unchanged for a 1v1 host-authoritative duel where the client sends ~64 compressed stroke points per cast and the host re-runs recognition.` },
]

phase('Read')
const results = await parallel(READERS.map(r => () =>
  agent(CONTEXT + '\n' + r.prompt, { label: `read:${r.key}`, phase: 'Read', schema: SCHEMA })
    .then(res => ({ key: r.key, ...res }), e => ({ key: r.key, error: String(e) }))
))
const ok = results.filter(Boolean)
log(`${ok.filter(r => !r.error).length}/${READERS.length} readers returned`)

phase('Plan')
const PLAN_SCHEMA = {
  type: 'object',
  properties: {
    strategy: { type: 'string', description: 'copy whole project and strip top layer, OR new project that copies selected files; with justification' },
    copy_list: { type: 'array', items: { type: 'object', properties: { path: { type: 'string' }, action: { type: 'string' }, notes: { type: 'string' } }, required: ['path', 'action'] } },
    stubs_needed: { type: 'array', items: { type: 'string' } },
    spawn_body_recipe: { type: 'string', description: 'step-by-step: how Ordan code spawns a standing voxel wizard body and drives it' },
    spell_api: { type: 'array', items: { type: 'object', properties: { effect: { type: 'string' }, call: { type: 'string' } }, required: ['effect', 'call'] } },
    courtyard_recipe: { type: 'string' },
    test_harness_recipe: { type: 'string' },
    screenshot_recipe: { type: 'string' },
    first_steps: { type: 'array', items: { type: 'string' }, description: 'ordered concrete steps for Phase 0+1 (skeleton, port, wizard, courtyard, camera, trail)' },
    open_risks: { type: 'array', items: { type: 'string' } },
  },
  required: ['strategy', 'copy_list', 'stubs_needed', 'spawn_body_recipe', 'spell_api', 'courtyard_recipe', 'test_harness_recipe', 'screenshot_recipe', 'first_steps', 'open_risks'],
}
const plan = await agent(CONTEXT + `
You are the architect. Six readers mapped Wrecksmith's subsystems; their reports follow as JSON. Produce a concrete porting plan for the new Ordan project (to live at /home/user/ordan, a fresh Godot 4.7 project).
Verify any claim you rely on by opening the files yourself (the readers can be wrong). Prefer the approach that gets a voxel wizard standing in a courtyard and a breakable column falling FASTEST while keeping the physics layer's own tests passing,
and that leaves no Wrecksmith gladiator/melee/campaign content visible to the player. Weigh: copying the whole project then stripping vs. copying selected files with stubs (fighter.gd is 12K lines and coupled).
READER REPORTS:
${JSON.stringify(ok)}
`, { label: 'architect', phase: 'Plan', schema: PLAN_SCHEMA })

return { readers: ok, plan }

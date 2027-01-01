# Art credits (Ordan)

- `voxel/ac_*.glb`: the Academy courtyard kit (columns, low walls, fountain), made for Ordan by `tools/gen_ordan_art.py` (code only, no outside sources); same licence as the game.
- `voxel/party_{tea,study}*.glb` and their `_hulls.json`: the social courts' tea table and study cabinet, whole and in pieces, made for Ordan by
  `tools/gen_furniture_art.py` (code only, no outside sources). `voxel/party_{catch,casket,stall,still,pots}*`: the other social maps' fishing table,
  casket, fruit stall, still and potting bench, by `tools/gen_furniture_more.py` in the same way. The teacup's clink is synthesised in `scripts/ordan/maps/furniture_mess.gd`. Same licence as the game.
- `music/`: Ordan's music, see the two Music sections below.
- `audio/` (but `audio/sfx/`, made for Ordan: see "Sound effects" at the end) and `fonts/` come from WRECKSMITH (the physics layer Ordan is built on), with their licences below, carried over unchanged.

## Music, our own version (`music/ours/`)

Composed for Ordan as a score written in code (`tools/music/score/`: theme.py, courtyard.py, library.py, the motif
in common.py) and rendered by our own sampler, room and mastering (`tools/music/omusic/`, `tools/music/build_ours.py`).
No AI of any kind made any note or sound of these files. Built 2026-12-17 (engine 2: calibrated dynamics, legato,
releases, round-robins, seating, simulated rooms). Same licence as the game.

- `theme_own.ogg` (main theme, 53 bars, loops from bar 38 = 118.4 s), `courtyard_{a,b,prefinal,final,win,lose}_own.ogg`,
  `library_{a,b,prefinal,final,win,lose}_own.ogg`, and their stems in `music/ours/stems/` (low, pulse, motif, colour).
- Instrument samples, all **CC0 1.0** (public domain dedication; each set's LICENSE file is checked by
  `omusic/samples.py` at every build):
  - [VSCO 2 Community Edition](https://github.com/sgossner/VSCO-2-CE) by Versilian Studios, commit `440300901dfe`:
    `Strings/Cello Section/{susvib,spic,pizzT,trem}`, `Strings/Solo Contrabass/{Pizz,Spic,SusNV,Trem}`,
    `Strings/Viola Section/{susvib,spic}`, `Strings/Violin Section/susVib`, `Strings/Solo Violin/Arco Vib`,
    `Woodwinds/Bassoon/stac`, `Woodwinds/Clarinet/susLong`, `Woodwinds/Flute/susNV`,
    `Brass/F Horn/{sus,mute}`, `Brass/OldTrombone/Sustain`, `Brass/Tenor Trombone/sus`, `Brass/Tuba/sus`.
    (Its Readme asks that the samples are not sold as samples and that Versilian Studios / Sam Gossner are
    credited: we do not sell them, and this line is the credit.)
  - [Versilian Community Sample Library (VCSL)](https://github.com/sgossner/VCSL) by Versilian Studios, commit
    `c1ea7bcc3c73`: `Chordophones/Composite Chordophones/{Concert Harp,Strumstick/Finger}`,
    `Aerophones/Edge-blown Aerophones/Baroque Bass Recorder/Sustain`,
    `Membranophones/Struck Membranophones/{Frame Drum,Timpani 2/Hit}`.
  - Karoryfer Lecolds, **Meatbass** (double bass; `Samples/arco`, `Samples/pizz`), sfzinstruments git `ac9e859564bd`,
    CC0 1.0 (its LICENSE file).
  - Karoryfer Lecolds, **War Tuba** v1.002 (`Samples/*_sus_cnd.wav`, the condenser-mic sustains), release zip sha256
    `4f0b065c...91fd88d9` (full sum in tools/music/LIBRARIES.md), CC0 1.0 (its LICENSE file).
  - Karoryfer Samples, **D. Smolken's Double Bass** (1958 Otto Rubner bass, played and mapped by D. Smolken; the
    `pizz` folder only, as round-robin takes beside the VSCO contrabass pizzicato in `courtyard_a`, `courtyard_b` and
    `library_b`), sfzinstruments git `c2985eb64710`, **CC0 1.0** (its LICENSE file; readme: "Royalty-free for all
    commercial and non-commercial use. Copyright 2013 D. Smolken."). Its `arco` folder is indexed but not used.
- Instrument samples under an unrestricted-use statement (not CC0; used since the fifth round, 2026-12-17):
  - **University of Iowa Musical Instrument Samples** (MIS) by Lawrence Fritts, University of Iowa Electronic Music
    Studios (https://theremin.music.uiowa.edu/MIS.html): French horn (Jessica Wiskus, 1997; the main theme's A3
    climax horns, bars 29-36 of `theme_own.ogg`) and bassoon (Max Wharton, 1997; `theme_own.ogg`, `courtyard_a`,
    `courtyard_b`, `courtyard_lose`, `library_a`, `library_b`, `library_prefinal`, `library_win`, `library_lose`),
    pre-2012 mono sets at pp, mf and ff, zips `Horn.zip` sha256 `99c2cb78...6bc34242` and `Bassoon.zip`
    `38db67cf...4b8cfd0` (full sums in tools/music/LIBRARIES.md), cut into single notes by our
    `tools/music/iowa_mis.py`. Not a CC0 licence but an unrestricted-use statement; the MIS page, fetched 2026-12-17
    18:41 UTC (server Last-Modified 2017-12-23), says: "Since 1997, these recordings have been freely available on this
    website and may be downloaded and used for any projects, without restrictions." The page is kept as fetched
    (sha256 `231fe88b...a8a239874`) and the build refuses the set if the saved page lacks that wording. The tenor
    trombone, bass trombone and tuba sets were fetched under the same terms but are not used.
  - The samples are not in the repo: `tools/music/fetch_samples.sh` and `fetch_samples_extra.sh` fetch exactly these
    sets at these commits / checksums (tools/music/LIBRARIES.md lists every set, its licence text and what it holds).
- Our own synthesis (`omusic/synth.py`): the stone chimes (modal lithophone, tuned like a real tuned bar) and the
  bowed drone of the theme.
- Our own rooms (`omusic/space.py`): impulse responses computed for each map's room from its geometry and materials
  with pyroomacoustics (MIT licence; a simulation tool, the IRs are our own synthesis: image-source early
  reflections per stage seat + a statistical late tail), and a quiet longer "bloom" tail from `omusic/room.py`. No
  outside impulse response is used.

## Music, ElevenLabs version (`music/*_el.ogg`): not made yet

The ElevenLabs half is blocked: the Music API answered HTTP 402 `paid_plan_required` ("Music API is not available
for free users") on 2026-12-17, so nothing was generated. Shipping ElevenLabs music requires a PAID ElevenLabs plan
(commercial use, no attribution); Guy has not confirmed one. When it is made, each file's entry here records:
ElevenLabs Music, the endpoint, the model id sent, the exact composition plan (`tools/music/elevenlabs/<piece>.json`
and its commit), the song id, the date and the plan tier.

## Fonts (`fonts/`)

- `Cinzel.ttf` — [Cinzel](https://github.com/NDISCOVER/Cinzel) by Natanael Gama, SIL Open Font
  License 1.1 (`fonts/OFL-Cinzel.txt`). The menus' headings and buttons, the logo.
- `AlegreyaSans-*.ttf` — [Alegreya Sans](https://github.com/huertatipografica/Alegreya-Sans) by
  Huerta Tipográfica, SIL Open Font License 1.1 (`fonts/OFL-AlegreyaSans.txt`). The menus' text.

## Voices (`audio/voices/*.ogg`)

Every beast, monster, giant and man has a voice of its own, built by `tools/build_voices.py` from
CC0 / public-domain recordings of the real animals (pitched, layered and trimmed for the arena; the
beasts of myth are layered from the animals they are made of: a chimera from a lion, a goat and a
snake, a basilisk from a serpent and a cock, a cerberus from three hounds). All outputs are CC0.
All but the rat, the rhino, the cerberus, the tiger, the elephant and the mammoth are the `--hq`
build (Rubber Band pitch and time, a light denoise, a true limiter), each set to the loudness of the
voice it replaced by `tools/match_voices.py`.
The processed cuts come from [hoffspot/conquest](https://github.com/hoffspot/conquest)
(`client/sounds`, CC0), which made them from these recordings:

- [Cooper Creek 20160313_014852 solitary wolf howl very clear.wav](https://freesound.org/people/betchkal/sounds/500646/) — betchkal, CC0
- [Wolf (Denali), NPS Sound Gallery](https://www.nps.gov/subjects/sound/sounds-wolf.htm) — NPS, public domain
- [Dog Growling Snarling Grumbling](https://freesound.org/people/qubodup/sounds/122183/) — qubodup, CC0
- [Dog's Yelping 7](https://freesound.org/people/unfa/sounds/160478/) — unfa, CC0
- [20131202_dog whimper_ZoomH4nXY.wav](https://freesound.org/people/Soundscape_Leuphana/sounds/210440/) — Soundscape_Leuphana, CC0
- [Grizzly Bear Vocalizations (huffing, jaw popping, growling; captured bear in a culvert trap, phone recording)](https://www.nps.gov/yell/learn/photosmultimedia/grizzlysounds.htm) — NPS/Dan Bergum, public domain
- [Grizzly Bear's Roar C (grizzlies feeding on a bison carcass)](https://www.nps.gov/yell/learn/photosmultimedia/grizzlysounds.htm) — NPS (Yellowstone sound library), public domain
- [Bear Growls (bear_01)](https://opengameart.org/content/bear-growls) — AntumDeluge (from the U.S. Fish & Wildlife Service), CC0
- [Bear Growls (bear_02)](https://opengameart.org/content/bear-growls) — AntumDeluge (from the U.S. Fish & Wildlife Service), CC0
- [wild boar squeak field recording with tascam dr-70d & Rode NTG4+](https://freesound.org/people/Garuda1982/sounds/425241/) — Garuda1982, CC0
- [Wild boars](https://freesound.org/people/felix.blume/sounds/612995/) — felix.blume, CC0
- [Angry Cat (Perran)](https://freesound.org/people/Sadiquecat/sounds/750495/) — Sadiquecat, CC0
- [catHisses1.wav](https://freesound.org/people/Zabuhailo/sounds/146963/) — Zabuhailo, CC0
- [ratSqueak.wav](https://freesound.org/people/Zabuhailo/sounds/143125/) — Zabuhailo, CC0
- [Angry snake hissing. OWI.wav](https://freesound.org/people/JesterWhoo/sounds/706977/) — JesterWhoo, CC0
- [Snake hissing.mp3](https://freesound.org/people/schreibsel/sounds/540162/) — schreibsel, CC0
- [snarling Snake](https://freesound.org/people/florianreichelt/sounds/423454/) — florianreichelt, CC0
- [Reptiles - Snake; Mexican Black Kingsnake, Short Hiss and Lunge](https://freesound.org/people/TheKingOfGeeks360/sounds/846337/) — TheKingOfGeeks360, CC0
- [Alligator Growls 02.wav](https://freesound.org/people/D.jones/sounds/527844/) — D.jones, CC0
- [Crocodile scream (Amazonian Rainforest)](https://freesound.org/people/felix.blume/sounds/403373/) — felix.blume, CC0
- [Bat chirp (close-up)](https://freesound.org/people/coelhoigor/sounds/455593/) — coelhoigor, CC0
- [Pigeon, Flies Away, Flapping Wings](https://freesound.org/people/Kinoton/sounds/689998/) — Kinoton, CC0
- [pigeons_fly away_ wing flaps_CsG](https://freesound.org/people/csaszi/sounds/528250/) — csaszi, CC0
- [Grasshopper wing clicks snaps hot BADLANDS AB 190818.flac](https://freesound.org/people/TRP/sounds/573935/) — TRP, CC0
- [Gromphadorhina_portentosa_hissing.aif](https://freesound.org/people/nicotep/sounds/547898/) — nicotep, CC0
- [Lion.wav](https://freesound.org/people/GJ55GB/sounds/488348/) — GJ55GB, CC0
- [Bison rut: bulls bellowing (Mary Mountain Trail)](https://www.nps.gov/yell/learn/photosmultimedia/sounds-bison.htm) — NPS/Jennifer Jerrett, public domain
- [fire-whoosh.wav](https://freesound.org/people/hnhnh/sounds/244926/) — hnhnh, CC0
- [Bonfire Being Lit](https://freesound.org/people/samararaine/sounds/186374/) — samararaine, CC0
- [Male Aggressive Growls](https://freesound.org/people/Kodack/sounds/257358/) — Kodack, CC0
- [human grunts 3](https://freesound.org/people/Halgrimm/sounds/218895/) — Halgrimm, CC0
- [Male Grunting In Pain](https://freesound.org/people/elynch0901/sounds/464486/) — elynch0901, CC0
- [Grunt2 - Death Pain.wav](https://freesound.org/people/tonsil5/sounds/416838/) — tonsil5, CC0
- [SFX_Voice_Grunts_Male_Close_MidLength_1.wav](https://freesound.org/people/aphexx_/sounds/347337/) — aphexx_, CC0
- [Male Fight Grunts](https://freesound.org/people/ale-batec/sounds/511023/) — ale-batec, CC0
- [Voice_AdultMale_PainGrunts_09.wav](https://freesound.org/people/MrFossy/sounds/547209/) — MrFossy, CC0
- [Grunt1 - Death Pain.wav](https://freesound.org/people/tonsil5/sounds/416839/) — tonsil5, CC0
- [Quick running breathing and panting.wav](https://freesound.org/people/Lashim/sounds/609482/) — Lashim, CC0
- [vocals panting.WAV](https://freesound.org/people/myfreesoundaccount1998/sounds/543243/) — myfreesoundaccount1998, CC0
- [Herring Gull 2.wav](https://freesound.org/people/Canardo55/sounds/538015/) — Canardo55, CC0
- [owl_hooting_000102_0145S3 002-070 000-002 068-074.wav](https://freesound.org/people/Gerent/sounds/558396/) — Gerent, CC0
- [owl_hooting_000102_0145S3 002-070 000-002 037-044.wav](https://freesound.org/people/Gerent/sounds/558397/) — Gerent, CC0
- [owl_hooting_000102_0145S3 002-070 000-002 007-015.wav](https://freesound.org/people/Gerent/sounds/558398/) — Gerent, CC0
- [Mr Dog_01.wav](https://freesound.org/people/ScouseMouseJB/sounds/276267/) — ScouseMouseJB, CC0
- [Eleven Rooster Crows (2-3 Birds)](https://freesound.org/people/lonemonk/sounds/868040/) — lonemonk, CC0
- [Cow mooing in south of France (Limousin)](https://freesound.org/people/felix.blume/sounds/163727/) — felix.blume, CC0
- [cows_mooing_mono_4824.wav](https://freesound.org/people/Mystikuum/sounds/401636/) — Mystikuum, CC0
- [sheep bleat outdoors](https://freesound.org/people/Yuval/sounds/210511/) — Yuval, CC0
- [horse.mp3](https://freesound.org/people/3bagbrew/sounds/59569/) — 3bagbrew, CC0
- [horse](https://freesound.org/people/dontwanttobehere/sounds/656661/) — dontwanttobehere, CC0

The men's grunts, cries and deaths also use the Warfork player voices (`sounds/players/male`, Team
Forbidden LLC, CC0) and The Motion Monkey's Free Retro Arcade Sounds Pack (vocal pack, CC0), both by
way of [lavenderdotpet/cc0-public-domain-sounds](https://github.com/lavenderdotpet/cc0-public-domain-sounds).
Medusa's voice is a woman's: Warfork's female player voices (`sounds/players/female`, the same licence and
source), pitched down with Rubber Band keeping the throat's formants, with the conquest cuts' snake hiss under
and after her cry. The Phoenix sings: the notes of the conquest cuts' day birds (`bird-day`) an octave down and
slower, with the snaps of its `crackle` beneath them; the griffin's caw is the `crow` cut brought far down, over
the big cat's snarl.
The hyena's giggle and whoop are a hound's yelps, quickened and climbing; the elephant's and the
mammoth's trumpets and rumbles (`tools/elephant_voice.py`: the folds buzzing through a three-metre
trunk, its brass, its rattle, the roar and the rumble under it), the gorilla's chest beat and the
bull's snort are made in code.

## Pot sounds (`audio/pots/*.wav`)

The sound of each kind of pot bursting (the clay giving way, then what was in it: fire, poison, oil, honey, garum,
smoke, bees, the mystery pot's chime, nails, caltrops, chickens, the goat, confetti, the grape; the thunder pot's
has the blast in it) was synthesised for this game, one file each, with no recording and no outside source; same
licence as the game.

## Clash sounds (`audio/clash/*.ogg`)

The sounds of steel struck on steel (a blade on a blade, a shield, a helmet or a plate; a mace; the smith's hammer on the anvil), three takes each, were synthesised for this game by `tools/make_clashes.py` from a
model of the steel (the modes of a blade and of a plate, the rattle of two edges, the crack of the touch), with no recording and no outside source; same licence as the game.

## Music (`audio/music/*.ogg`)

Every piece is played by real instruments, note by note from recorded samples
(`tools/make_music.py`; the same tunes the game can also synthesise):

- [Versilian Community Sample Library](https://github.com/sgossner/VCSL) — Versilian Studios,
  CC0: frame drum, darbuka, tambourine, finger cymbals, tom, bass drum, suspended cymbal, claps,
  anvil, gong, tubular bells, folk harp, psaltery, alto recorder.
- [VSCO 2 Community Edition](https://github.com/sgossner/VSCO-2-CE) — Versilian Studios, CC0:
  violin, viola and cello sections, contrabass, harp, oboe, F horn, tenor trombone, tuba,
  trumpet, timpani.

ElevenLabs Music (the ElevenLabs version of the theme and battle music, `art/music/eleven/`): **none yet.**
On 2026-12-17 the API refused the Music endpoint with HTTP 402 `paid_plan_required` (free account), so no
ElevenLabs music exists in the repo. Every request is logged in `art/music/eleven/requests.md`. Shipping
ElevenLabs music requires a PAID ElevenLabs plan, which Guy has not confirmed.

The Cyclops' scream and his raging (`cyclops_rage_*`, `cyclops_rampage_*`) are built by
`tools/build_voices.py` from the same CC0 human and bear recordings as the other voices.

## Fonts (store art only)

- `tools/fonts/Cinzel-Black.ttf` — Cinzel by Natanael Gama, SIL Open Font License 1.1
  ([Google Fonts](https://fonts.google.com/specimen/Cinzel)). Used by `tools/make_capsules.py`
  and `tools/clip_overlays.py` for the store capsules and the clips' end card; not shipped with
  the game.

## Wizard voices (`audio/wizard_voices/*.ogg`)

The three wizards (adept, scholar, master) never speak a language: while drawing they murmur under their
breath, and they breathe, strain, hurt and die. No AI voice, no text-to-speech: every sound is built by
`tools/build_wizard_voices.py` from real recordings of men that are in the public domain or CC0. The tool
re-pitches, cuts, re-sequences and shapes them (WORLD vocoder analysis/resynthesis via `pyworld`, Rubber Band
with the formants kept, our own filters); it is deterministic (its own seeded RNG). The outputs carry no
attribution requirement; they ship under the game's licence. `manifest.json` lists every file with its
measured loudness, true peak, length, pitch and (for loops) the seam.

**The mumble** (`<id>_mumble_NN`, `<id>_mumble_charged_NN`, `<id>_release_breath_NN`) is read speech from
LibriVox (public domain), cut into syllables, shuffled across readers and languages (never two syllables
that followed each other in a reading; some played backwards) so that no word of any language survives, then
given a murmured prosody (phrases of 2-6 syllables, soft onsets, the pitch falling at the end, breathy,
dark, close):

- [rifs-is-free-speech/LibriVoxDansk](https://github.com/rifs-is-free-speech/LibriVoxDansk) @ `5d1059a6`
  — LibriVox recordings of Danish tales, public domain; the dataset is CC0 (Anders Stendevad). Readers
  (LibriVox volunteers, unnamed in the dataset): the reader of `skyggen`, `paradisets_have`,
  `den_grimme_ælling`, `det_er_ganske_vist` (the adept); of `askepot` (the adept; the scholar's breaths);
  of `hyrdinden_og_skorsteensfeieren`, `prindsessen_paa_ærten` (the master).
- [vislupus/Bulgarian-TTS-dataset](https://github.com/vislupus/Bulgarian-TTS-dataset) @ `8f321553`
  — LibriVox recordings, public domain (README): readers Euthymius (the scholar) and Georgi Stoychev (the master).
- [heitorchang/fleursdumal_librivox](https://github.com/heitorchang/fleursdumal_librivox) @ `81961cf3`
  — LibriVox "Les fleurs du mal" (LibriVox Volunteers; public domain in the USA, LibriVox page in the repo):
  readers Rémi (poems 15, 113, 121, 137-139: the adept) and Frédéric Surget (poems 4, 30, 72: the scholar, the master).
- [readbeyond/aeneas](https://github.com/readbeyond/aeneas) @ `4d200a05`, `aeneas/tests/res/example_jobs/example7/OEBPS/Resources/es.mp3`
  — adapted from LibriVox, public domain (`aeneas/tests/res/LICENSE`): a Spanish reader (the scholar).

**The breaths in** (`<id>_breath_in_NN`, and the breaths inside the strain, cold and burn sounds) are those
readers' own breaths between sentences (same recordings as above).

**The efforts** (`<id>_exhale_small|medium|large_NN`) and the **strain** loops (`<id>_strain_loop_NN`) are
vowels of the same readers, chained and re-voiced ("hh", "hm", a firm "hh-uh"; a closed-mouth pressed hum),
with their breaths.

**Pain, burn, cold, a lost limb, death** use performed takes (none of the takes Wrecksmith's men are made of),
each wizard one man's voice, re-pitched to his register with the formants kept, softened and held back:

- the adept: Warfork's male player voice (`sounds/players/male`: pain25, dash_1, dash_2, wj_1, fall_1,
  fall_2, death, falldeath), Team Forbidden LLC, CC0 (`warfork_assets_cc0.txt`);
- the scholar: The Motion Monkey's Free Retro Arcade Sounds Pack v1.0.5, `Vocal` (Hit1-4, Hit6, Hit11, Hit24,
  Death2, Death7-10), CC0 (its README);
- the master: Freesound [human grunts 3](https://freesound.org/people/Halgrimm/sounds/218895/) (Halgrimm, CC0)
  and [SFX_Voice_Grunts_Male_Close_MidLength_1.wav](https://freesound.org/people/aphexx_/sounds/347337/)
  (aphexx_, CC0), as cut by hoffspot/conquest (`client/sounds/human-rough-attack-*`, `human-rough-death-2/3`);

the first two by way of [lavenderdotpet/cc0-public-domain-sounds](https://github.com/lavenderdotpet/cc0-public-domain-sounds)
@ `f2b6264f` (its LICENSE: CC0 1.0), the last of [hoffspot/conquest](https://github.com/hoffspot/conquest) @ `2720044b`
(`scripts/sounds`: every cut CC0 or public domain, its source listed in `client/js/audio/recorded.js`).
**Exhausted panting** (`<id>_pant_loop_NN`) is Freesound
[Quick running breathing and panting.wav](https://freesound.org/people/Lashim/sounds/609482/) (Lashim, CC0;
conquest's `breath-1..3` cuts), its throat scaled per wizard.

Rebuild (the source checkouts side by side in one folder, named `lvdansk`, `bulgarian`, `fleurs`, `aeneas`,
`cc0pool`, `conquest`; the Bulgarian and French repositories are large: a partial clone with only the files
named above is enough):

    pip install numpy scipy soundfile pyworld praat-parselmouth matplotlib   # and ffmpeg with librubberband
    python3 tools/build_wizard_voices.py --src <sources>                     # -> art/audio/wizard_voices
    python3 tools/build_wizard_voices.py --src x --reel reel.mp3 reel.png    # the listening reel

## Sound effects (`audio/sfx/*.wav`): the set at L1 "game-crisp"

Every file of `audio/sfx/` (the same 84 names, take counts and loop lengths as the original set, sound/sfx @
1446ef8) and the destruction chunk bursts `audio/sfx/chunk_burst_<mat>_<size>_<take>.wav` are made by
`tools/sfx_grounded.py --src DIR --l1 --chunks` (`tools/sfx_l1.py`; `--fetch DIR` checks out every source below at
its pinned commit). Each file has its own RNG seeded by its name: every run writes the same bytes. The recipe is
`docs/style/sound_style.md` section 10 (Guy's pick from the style ladder). No ElevenLabs, no AI, no text-to-speech,
no voices. Matter is always a real CC0 recording (cut into whole pieces, varispeeded, filtered, layered); our own
synthesis is used for magic only, layered over real matter. The small-room tails are our own synthetic impulse
response. The outputs are CC0 (the synthesis is ours, same licence as the game).

**Our own synthesis (magic only):** the wand's draw loops (`cast_draw_core_loop`: the warm hum, as before;
`cast_draw_shimmer_loop`: rebuilt, partials swelling at 0.25-1.5 Hz over a thin band of air), the Ward's hum
(`cast_ward_hum_loop`), and soft detuned partial blooms layered over real recordings in `cast_perfect_bell_*`,
`cast_ward_crack_*`, `cast_placeholder_cast_*`, `cast_placeholder_impact_*` and the Ward chunk bursts (size 40 and
up). Wrecksmith's synthetic blow sounds and the old synthetic lock, cancel, misfire, spark and bell are no longer used.

Through [lavenderdotpet/cc0-public-domain-sounds](https://github.com/lavenderdotpet/cc0-public-domain-sounds)
at commit `f2b6264f9ab89fabc266914c3654685d68c5a39b` (its `LICENSE`: CC0 1.0 Universal):

- rubberduck (OpenGameArt, published as CC0; covered by the repository's CC0 `LICENSE`):
  - *75 CC0 breaking/falling/hit sfx*: `bfh1_rock_breaking_01/02/03` (the crash's and crack's breaks, rock pieces,
    the big stone bursts' mid-band break, a spark tick), `bfh1_rock_falling_01`-`09` (rock pieces; the groan's low
    grind; `_08` a spark tick), `bfh1_rock_hit_01` (the crack's knock, stone debris), `bfh1_hit_01/02/03/05/06/07/08`
    (the crash's and school impact's bodies and knocks - `_01`/`_03` the school impact's two knocks -, the Ward's low
    knock, the ice shatter's knock), `bfh1_hit_01/02/06/08/10/12` (chunk burst bodies: stone, marble, Ward),
    `bfh1_glass_hit_01/02`, `bfh1_glass_breaking_01`-`06`, `bfh1_glass_falling_01`-`04` (the Ward crack's knock,
    break and glass pieces; slowed to 0.8, the ice bursts' pieces; `bfh1_glass_breaking_03` a spark tick),
    `bfh1_wood_breaking_01`-`04`, `bfh1_wood_falling_01/02`, `bfh1_wood_hit_01/03` (wood burst pieces),
    `bfh1_wood_hit_02` (wood hit 1's low thump).
  - *100 CC0 wood and metal SFX*: `wood_hit_03/08/04` (`world_wood_hit_*`), `wood_cracking_01`-`04` (bone snaps, the
    wood break's crack), `wood_falling_01`-`06`, `wood_breaking_01/02` (splinters, wood burst pieces).
  - *80 CC0 RPG SFX*: `stones_01`-`04` (rubble, stone, marble and Ward burst pieces, the steps' grit),
    `item_stone_01`-`04` (the lock's tick, stone and marble burst pieces), `item_wood_01`-`03` (splinters, wood burst
    pieces; `item_wood_02` lock 3's knock), `wood_02/05` (locks 1/2's knock), `item_gem_01`-`04`, `item_misc_02`
    (spark ticks), `spell_fire_03/05/07` (the misfire's choked flame).
  - *100 CC0 SFX #2*: `sfx100v2_stones_01`-`03` (the groan's grains, rubble 3, stone pieces), `sfx100v2_glass_01`-`06`
    (the Ward bursts' own glass), `sfx100v2_wood_01`-`04` (wood burst pieces), `sfx100v2_hit_01/02` (marble burst
    bodies).
- Kenney, *Impact Sounds* (`kenney_impactsounds/License.txt`: CC0, kenney.nl): `impactPunch_medium_000`-`004` and
  `impactPunch_heavy_001`-`004` (the body hits' punches and bodies), `impactSoft_medium_000`-`004` (the stab's push,
  the misfire's puff), `impactMining_001/003` (the crack's knock), `impactGlass_light_000`-`004` (Ward burst pieces),
  `impactGlass_heavy_000`-`004` (the ice bursts' thunk, under the snow), `footstep_snow_000`-`004` (the ice bursts'
  body; `_000` the ladder's ice shatter), `footstep_concrete_000`-`004` (stone burst bodies),
  `impactPlate_heavy_000/001` (marble burst bodies), `impactGeneric_light_000/002/004` (Ward burst bodies),
  `impactWood_light_000`-`004`, `impactWood_medium_000`-`004` (wood burst pieces), `impactWood_heavy_000`-`004`,
  `impactPlank_medium_000` (wood burst bodies).
- Kenney, *RPG Audio* (`kenney_rpgaudio/License.txt`: CC0): `footstep00/02/04/06` (`world_step_stone_07..10`),
  `cloth2/3/4` (`world_robe_turn_*`), `dropLeather`, `cloth2` (the flesh hit's slap), `knifeSlice`, `knifeSlice2`,
  `dropLeather` (the stab's edge, its first 50 ms, high-passed).
- Benjamin Burnes, *Micro Pack - Organic Wooshes* (its `_README.txt`: "public domain (Creative Commons 0)"):
  `Classic Swish 1/2/3` (`world_robe_sudden_*`, the cut, the cancel), `Slash`, `Swish 2`-`6` (sever, cut, cancel,
  the school cast), `Twirl Smol 2` (the school cast), `Gentle Swish` (the cancel, the bell's breath of air).

Through [hoffspot/conquest](https://github.com/hoffspot/conquest) at commit
`2720044b4eb113e56b311a2500928f2be429150b`, its cuts in `client/sounds` (the recordings are CC0 per its
`client/js/audio/recorded.js` SOURCES; the repository's own code is Apache-2.0):

- [Face Punch, Body Impact, 4x](https://freesound.org/people/Kinoton/sounds/503277/) — Kinoton, CC0 (`crush-3`,
  `crush-4` → `body_flesh_hit_1/3`).
- [Hits & Fight - Punching](https://freesound.org/people/Vrymaa/sounds/753427/) — Vrymaa, CC0 (`punch-2` →
  `body_flesh_hit_2`).
- [Footsteps_Mountain_Boots_Rock_Walk_Sequence_Mono.wav](https://freesound.org/s/558472/) — Nox_Sound, CC0
  (`step-stone-1..6` → `world_step_stone_01..06`, lightly denoised).
- [Foley_Cloth_Movement_Jacket_96khz.wav](https://freesound.org/people/Nox_Sound/sounds/555307/) — Nox_Sound, CC0
  (`cloth-rustle-1..6` → `world_robe_move_*`, under `world_robe_sudden_*`).
- [Ambiance_Campfire_Loop_Stereo.wav](https://freesound.org/people/Nox_Sound/sounds/558967/) — Nox_Sound, CC0
  (`brazier-loop-1` → `world_torch_loop`).
- [Campfire (Position 1)](https://freesound.org/people/SKrafft/sounds/681366/) — SKrafft, CC0 (`crackle-1..6`, cut
  into single pops → the fire loops' crackles, the misfire's sputter, the fire impact's pops).
- [fire crackles](https://freesound.org/people/florianreichelt/sounds/563766/) — florianreichelt, CC0
  (`hearth-loop-1` → `world_wood_burn_loop`).
- [Ambiance_Stream_Calm_Loop_Stereo.wav](https://freesound.org/people/Nox_Sound/sounds/548373/) — Nox_Sound, CC0
  (`stream-loop-1` → `world_fountain_loop`).
- [Dry grass rustling in the wind, in the desert of Chile.](https://freesound.org/people/felix.blume/sounds/146436/)
  — felix.blume, CC0 (`wind-open-1` → `world_night_bed_loop`, far off; `cast_draw_air_loop`, its moving-air band).
- owl_hooting_000102_0145S3 ([558396](https://freesound.org/people/Gerent/sounds/558396/),
  [558397](https://freesound.org/people/Gerent/sounds/558397/), [558398](https://freesound.org/people/Gerent/sounds/558398/))
  — Gerent, CC0 (`owl-1..3` → `world_owl_far_*`, set far back).

[Versilian Community Sample Library](https://github.com/sgossner/VCSL) — Versilian Studios, CC0 (its `LICENSE`), at
commit `c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e`: `Hand Bells, Nepalese/HB_1`, `HB_3` (`cast_perfect_bell_1/2`),
`HB_2` (the cancel's bell); `Tubular Bells 2/TB_hit_D4_v4_2`, `TB_hit_F4_v4_1` (`world_great_bell_1/2`, the Bell Market's
bells: slowed down and damped by `tools/build_market_bell.py`); and the copper boiler of the alchemy hall (`world_boiler_*`, layered by
`tools/build_boiler_sounds.py`): `Gong 1/gong_f`, `gong_fff`; `Brake Drum/BrakeDrum1_Hammer_v1..3`, `BrakeDrum2_Hammer1_v2`, `Hammer3_v2`,
`Hammer3_v3`; `Anvil/Anvil_Hit1..3_v3`; `Cowbells/Cowbell1_Muted_v2`, `v3`; `Hand Bells, Nepalese/HB_3`; `Train Whistle, Toy/Main_TrainLow_Double-001`;
`bassdrum_hit_f`; with this game's own `world_column_crash_1`, `world_rubble_1`, `world_wood_hit_1` and `chunk_burst_wood_*`;
and the lake's hanging block of ice (`world_iceblock_*`, `tools/build_ice_block_sounds.py`): `Anvil/Anvil_Hit1..3_v3`, `Brake Drum/BrakeDrum1_Hammer_v2`,
`BrakeDrum2_Hammer3_v3`, `bassdrum_hit_f`, `Hand Bells, Nepalese/HB_3`, with this game's own ice, timber and crash; the lake's falling tones are computed.

The ladder-only L1 events (`audio/sfx_ladder/cast_fire_impact_1_L1`, `world_ice_shatter_1_L1`) also use
rubberduck's `spell_fire_02`, `bfh1_glass_breaking_05`, `bfh1_glass_hit_02` and Kenney's `footstep_snow_000`
(listed under the A/B takes below). Wrecksmith's `audio/clash` (steel) and `audio/pots` are not used by these
effects: nothing in a wizard duel strikes steel on steel.

## Grounded A/B takes (`audio/sfx_ab/*.wav`, not used by the game yet)

Takes for Guy's listening test of the grounded direction (`docs/style/sound_style.md`), made by
`tools/sfx_grounded.py` (`--fetch DIR` checks out the sources below at their pinned commits, `--src DIR --ab`
makes every file; each event has its own RNG seeded by its name, so every run makes the same bytes). No
ElevenLabs, no AI, no text-to-speech, no voices, no synthesis: every layer is a CC0 recording, cut, cleaned
(trim, EQ, light denoise), layered, given our own synthetic court-room tail (`court` in the tool) and levelled
with one limiter pass. `<event>_A` is the unchanged original take (`audio/sfx/`, made as described above;
for `cast_fire_impact_1` it is `cast_placeholder_impact_1`, the stand-in it would replace; `world_ice_shatter_1`
has no A). `_B` and `_C` are the grounded takes. The folder has a `.gdignore`: Godot does not import it. The
outputs are CC0.

Through [lavenderdotpet/cc0-public-domain-sounds](https://github.com/lavenderdotpet/cc0-public-domain-sounds)
at commit `f2b6264f9ab89fabc266914c3654685d68c5a39b` (its `LICENSE`: CC0 1.0 Universal):

- rubberduck (OpenGameArt, published as CC0; covered by the repository's CC0 `LICENSE`):
  *75 CC0 breaking/falling/hit sfx*: `bfh1_breaking_02` (the column crash's leading break), `bfh1_rock_breaking_01`
  (crash C's leading break), `bfh1_breaking_03` (the crash's crumble behind the hit), `bfh1_rock_falling_01/02/03`
  (the crash's falls), `bfh1_rock_falling_01`-`09` and `bfh1_rock_breaking_02/03` (cut into whole pieces: the
  crash C chip layer), `bfh1_hit_02` and `bfh1_hit_08` (the crash's low body; `bfh1_hit_02` also the fire impact
  C's hit), `bfh1_hit_07` (crash C's body), `bfh1_hit_01` (the fire impact's low knock), `bfh1_hit_06` (fire C's
  second knock, the Ward crack's low knock), `bfh1_hit_05` (the ice shatter's low knock), `bfh1_wood_hit_02`
  (wood hit C's low knock), `bfh1_glass_hit_01` (the Ward crack's leading knock), `bfh1_glass_hit_02` (the ice
  shatter's glass hit), `bfh1_glass_breaking_05/03` (the ice shatter's break, B/C), `bfh1_glass_breaking_02/06`
  (the Ward crack's break, B/C), `bfh1_glass_falling_01-04` and `bfh1_glass_breaking_06` (cut into whole
  pieces: glass debris), `bfh1_glass_falling_03` (the Ward crack's falling-glass run); *100 CC0 wood and metal
  SFX*: `wood_hit_08` (wood hit 2), `wood_cracking_01-04` (bone snaps); *80 CC0 RPG SFX*: `stones_01` (rubble),
  `stones_01/02/03/04` (stone debris and settle), `spell_fire_06` (the fire whoomph and flame), `spell_fire_02`
  (fire C's whoomph and flame), `wood_02` and `item_stone_02` (cast lock C's knock and stone tick); *100 CC0
  SFX #2*: `sfx100v2_stones_03` (crash settle).
- Kenney, *Impact Sounds* (`kenney_impactsounds/License.txt`: CC0, kenney.nl): `impactPunch_medium_000/001`
  (the flesh hit's body, the bone crack's punch), `impactPunch_heavy_000/001` (flesh hit C's body, bone crack C's
  punch), `footstep_snow_000` (the ice's crunch). (The `impactSoft_heavy` thumps of the first round are no longer
  used: they are close to pure low sines.)
- Kenney, *RPG Audio* (`kenney_rpgaudio/License.txt`: CC0): `footstep02` (stone step 08, the original's take),
  `dropLeather` (the flesh hit's leather slap).

Through [hoffspot/conquest](https://github.com/hoffspot/conquest) at commit
`2720044b4eb113e56b311a2500928f2be429150b`, its cuts in `client/sounds` (CC0 per `client/js/audio/recorded.js`
SOURCES):

- [Face Punch, Body Impact, 4x](https://freesound.org/people/Kinoton/sounds/503277/) — Kinoton, CC0
  (`crush-3` → the flesh hit's punch; `crush-1`, from its main hit → flesh hit C's punch).
- [Campfire (Position 1)](https://freesound.org/people/SKrafft/sounds/681366/) — SKrafft, CC0 (`crackle-1`-`6`,
  cut into single pops → the fire impact's crackle).

[Versilian Community Sample Library](https://github.com/sgossner/VCSL) — Versilian Studios, CC0 (its `LICENSE`),
at commit `c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e`: `Claves/Claves1_Hit_v2_rr1_Mid` (the cast lock's click),
`Hand Bells, Nepalese/HB_1` (the cast lock's damped bell strike). The A/B/C listening reel has no marker sound
between events (silence only).

## Style ladder (`audio/sfx_ladder/*.wav`, not used by the game)

The stylization ladder for Guy's listening test (`docs/style/sound_style.md` section 9), made by
`tools/sfx_grounded.py --src DIR --style` (deterministic: the same bytes every run). Guy picked L1; `_L1` is now
made by the set's own builders (`--l1`, the section above: it is the game file, with the ladder's open findings
fixed; the walk is the set's steps 08, 07, 09, 10), so its sources are listed there. `<event>_L0` is the panel's
pick, copied unchanged from `audio/sfx_ab/`. `<event>_L1_chosen` is the L1 take Guy chose, kept unchanged from
commit `fdf22dd` (same sources and licence) for the chosen-vs-final comparison. `world_step_stone_seq_L0` is the pick's recipe applied to four
takes. `_L1`-`_L3` are rebuilt from the same CC0 recordings as the picks (listed above) and from the CC0
recordings below. There is no synthesis, no ElevenLabs, no AI and no text-to-speech. Every layer is a real
recording that is cut, varispeeded, filtered and layered, with our own synthetic small-room tail. The folder
has a `.gdignore`. The outputs are CC0.

New sources, through [lavenderdotpet/cc0-public-domain-sounds](https://github.com/lavenderdotpet/cc0-public-domain-sounds)
at commit `f2b6264f9ab89fabc266914c3654685d68c5a39b` (CC0 1.0):

- rubberduck, *80 CC0 RPG SFX*: `item_stone_01` and `stones_01`-`03` (stone block clacks, with the column
  crash's `bfh1_rock_falling_01/04/07` and `bfh1_rock_hit_01` from *75 CC0 breaking/falling/hit sfx*);
  `item_wood_01`-`03`, `wood_01`, `wood_02`, `wood_04` and `wood_05` (the wooden-block thocks: dry real wood
  knocks over themselves at a bigger size); `item_stone_02`-`04` (small stones landing as the fire impact's
  embers).
- *75 CC0 breaking/falling/hit sfx* (same pack): `bfh1_glass_falling_01`-`04`, `bfh1_glass_breaking_01`-`04`
  and `bfh1_glass_breaking_06` (the ice pieces: noisy real glass pieces, the ones that ring left out).
- Kenney, *RPG Audio* (CC0): `footstep00`, `footstep05` and `footstep01` (the walk's other three steps).

## Ordan academy creatures

The original models in `art/creatures/models` and `art/creatures/voxels` are
generated by this project's Python sources in `art/creatures/source`. The
GLB mesh, solid VOX file, part index and palette come from the same voxel
description. Motion, light and damage surfaces are authored in
`scripts/creatures/creature_visual.gd`. Collection chimes are synthesized
by `scripts/creatures/trial_view.gd`. All 90 creature effects in
`art/creatures/trial_audio.res` are original procedural synthesis made with
`tools/build_trial_audio.py` and played by `scripts/creatures/trial_audio.gd`.
The bank uses filtered noise, continuous pitch sweeps and inharmonic decays
for the ink, folded paper, combat and boss sounds. Same license as the game.
No external models, recordings or voice samples are used for these assets.

## How the game plays them (`data/sounds.json`)

`data/sounds.json` names, for every sound event of the courtyard, which of the files above it plays (and how loud, on
which bus, where). It adds no file of its own. Slots still empty (one cast and one impact sound per school, the music)
are marked `pending` there with how they are to be made; whatever fills them is credited here first, ElevenLabs files
with their prompt and date. The courtyard's stone (two early slaps and a short tail on the Voices and SFX buses) is
Godot's own delay and reverb effects (`default_bus_layout.tres`), not a recording.

## Spell palette

`art/audio/spells/*.wav` was rendered by `tools/build_spell_sounds.py` from the Ordan recordings and original effect stems credited above. The `SOURCES` table records the path of every input. The `SCHOOL` and `FORM` tables give the source layers, timing, level and playback rate of each output. Fire uses the selected L1 campfire take from `art/audio/sfx_ladder`. Water uses the recorded fountain. Air, wood, stone, ice, cloth and bone reuse the corresponding Ordan material takes. Beasts uses the existing bear calls from `art/audio/voices`. The existing synthesized clash tails are magic accents over material hits.

Processing includes resampling, short fades, low and high frequency cleanup, transient control, and equal-length overlaps for the sustained loops. No extra music or speech is used.

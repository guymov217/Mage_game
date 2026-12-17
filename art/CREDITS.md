# Art credits (Ordan)

- `voxel/ac_*.glb`: the Academy courtyard kit (columns, low walls, fountain), made for Ordan by `tools/gen_ordan_art.py` (code only, no outside sources); same licence as the game.
- `music/`: Ordan's music, see the two Music sections below.
- `audio/` and `fonts/` come from WRECKSMITH (the physics layer Ordan is built on), with their licences below, carried over unchanged.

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

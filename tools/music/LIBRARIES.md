# Sample libraries for our own music

Which recorded instruments our own music may use, what each set really contains (measured, not taken from the file
names), where the gaps are, and what fixes the critic's open items. Checked 2026-12-17.

Rule (CLAUDE.md): only CC0, public domain or explicitly unrestricted recordings, plus our own synthesis. No AI.
Every set used in a render gets its line in art/CREDITS.md (set, author, commit or zip sha256, licence).

Measurements: `tools/music/sample_inventory.py` (every file's pitch measured with `omusic.samples.measure_pitch`; the
folder's octave convention is the majority offset; velocity layers and round-robins from the names). "Step" is the
largest distance between two neighbouring sampled pitches: a note can need up to half of it as a pitch shift. Limit
for a natural sound: shift of 2 semitones or less (the brief's rule).

Agents cannot hear. Everything below is measurement, score analysis and licence text. Whether a set sounds right in
the mix is Guy's call.

## 1. The stash

`/home/user/work/samples_cc0/` (shared; outside the repo; nothing in it may be deleted):

| Folder | What | Pinned | Size |
|---|---|---|---|
| `VSCO-2-CE/` | VSCO 2 Community Edition, now the FULL set (sparse checkout disabled) | git `440300901dfe` (master) | 3.0 GB |
| `VSCO-2-CE-sfz/` | VSCO's own SFZ maps (75 files, `SFZ` branch) + links to the samples | git `6dd651d55dde` (SFZ) | 1 MB |
| `VCSL/` | Versilian Community Sample Library, now the FULL set (4231 wav) | git `c1ea7bcc3c73` | 5.8 GB |
| `karoryfer/meatbass/` | Karoryfer Meatbass (double bass, arco + pizz) | git `ac9e859564bd` (sfzinstruments) | 284 MB |
| `karoryfer/Karoryfer_War_Tuba_v1002/` | Karoryfer War Tuba | zip sha256 `4f0b065c...91fd88d9` | 138 MB |
| `karoryfer/Karoryfer_Horse_Pulse_1000/` | Karoryfer Horse Pulse (bass tagelharpa, pizzicato) | zip sha256 `52157e83...46fa2e458` | 189 MB |
| `karoryfer/Karoryfer_Gogodze_Phu_vol_II.v1.001/` | Karoryfer Gogodze Phu II (drum kit; not for orchestral use) | zip sha256 `3ff7728f...0496f7d49` | 475 MB |
| `ganjo/` | ganjo by itsclipping (6-string banjo; CC0) | zip sha256 `94f3e91c...7b11488a1` | 26 MB |
| `karoryfer/dsmolken_double_bass/` | D. Smolken's Double Bass (1958 Otto Rubner bass; Karoryfer Samples) | git `c2985eb64710` (sfzinstruments) | 530 MB |
| `iowa_mis/` | University of Iowa Musical Instrument Samples, pre-2012 mono sets: French horn, bassoon, tenor trombone, bass trombone, tuba, all dynamics. `aiff/` the scales as published, `<Instrument>/` the notes cut by `tools/music/iowa_mis.py`, `<Instrument>.json` its per-note report, `MIS.html` + `pages/` the terms page and instrument pages as fetched | zips sha256 (below) | 275 MB |
| `_zips/` | the release zips as downloaded (`_zips/iowa_mis/` the five Iowa zips) | | 488 MB |

Reproduce: `tools/music/fetch_samples.sh <folder>` (VSCO + VCSL folders in use) and
`tools/music/fetch_samples_extra.sh <folder>` (War Tuba, Horse Pulse, Meatbass, Smolken bass: sha256 / commit pinned,
CC0 checked; Iowa MIS: zips sha256-pinned, the live terms page checked for the "without restrictions" wording before
anything is unpacked, then cut into notes; a fresh run reproduces the stash's horn WAVs bit for bit).

Iowa zips (`https://theremin.music.uiowa.edu/sound%20files/MIS/...`), sha256:
`Brass/frenchhorn/Horn.zip` 99c2cb783797c01cc7e22dc1385b0e1c6fd6432ca82a039259ecd29f6bc34242,
`Woodwinds/bassoon/Bassoon.zip` 38db67cf7a5193b81de6179123d03784beded64d543235d68ebe9d75c160b001,
`Brass/tenortrombone/TenorTrombone.zip` 175725e27f9e3a89efc5e6c4cd70ba3e07443afe47a09b89807ee8a1eb8e2020,
`Brass/basstrombone/BassTrombone.zip` 9ecc59f0bab1c9001d5f5b0436aa0a95217805a9cdb376e78e723a7684b8cfd0,
`Brass/tuba/tuba.zip` bc682e0bdc8289d833ed22e6695021e52086b76ad47ed9d8796030abd6681901.
Headless SFZ renderer: `/home/user/work/tools/bin/sfizz_render` (section 6).

## 2. Licences (verified from the files themselves)

| Set | Licence file | Quote |
|---|---|---|
| VSCO 2 CE | `LICENSE` = CC0 1.0 Universal (full legal code) | `Readme.txt`: "You are permitted to use these samples for ANY purpose. We ask that you do not sell the samples directly ... Please provide credit to Versilian Studios/Sam Gossner". The asks are requests, not conditions; the LICENSE is CC0. We credit them anyway. |
| VCSL | `LICENSE` = CC0 1.0 Universal | `README.md`: "This collection is under a Creative Commons 0 license. Essentially it's Public Domain- you can do whatever you want with these sounds (even make commercial software), no royalties, no credit, no special terms." |
| Karoryfer Meatbass | `LICENSE` = CC0 1.0 Universal | `readme.txt`: "This instrument is open source, and you can do whatever you want with it ... Royalty-free for all commercial and non-commercial use." |
| Karoryfer War Tuba | `LICENSE` (in the zip) = CC0 1.0 Universal | `readme.txt`: "Royalty-free for all commercial and non-commercial use. Copyright 2017 Karoryfer Lecolds." |
| Karoryfer Horse Pulse | `LICENSE` in the git repo `sfzinstruments/Karoryfer.HorsePulse` = CC0 1.0 Universal (the zip has none) | `readme.txt`: "Royalty-free for all commercial and non-commercial use." |
| Karoryfer Gogodze Phu II | `LICENSE` = CC0 1.0 Universal | |
| ganjo | `LICENSE.md` = CC0 1.0 Universal | |
| Karoryfer D. Smolken's Double Bass | `LICENSE` = CC0 1.0 Universal (git `c2985eb64710`) | `readme.txt`: "Royalty-free for all commercial and non-commercial use. Copyright 2013 D. Smolken." |
| University of Iowa MIS | none: the terms are a statement on the MIS home page (below) | see 2.1 |
| sfizz (tool, not content) | BSD-2-Clause | renders only; the output is ours |
| pyroomacoustics (tool) | MIT | synthesized IRs are our own synthesis |

### 2.1 University of Iowa MIS: the exact wording

`https://theremin.music.uiowa.edu/MIS.html`, fetched 2026-12-17 18:41 UTC (server `Last-Modified: Sat, 23 Dec 2017
19:17:37 GMT`; the page as fetched is kept in the stash as `iowa_mis/MIS.html`, sha256
`231fe88b1b9ea6d8999e7671c904932045bd2edddec0e11a6b6f6f7a8a239874`), paragraph "Musical Instrument Samples":

> The University of Iowa Musical Instrument Samples (MIS) are created by Lawrence Fritts, Director of the Electronic
> Music Studios and Professor of Composition at the University of Iowa. Since 1997, these recordings have been freely
> available on this website and may be downloaded and used for any projects, without restrictions.

Verdict: unrestricted ("used for any projects, without restrictions"; no attribution, non-commercial or
no-redistribution condition anywhere on the page or the instrument pages, which ask only for a donation and to be told
about projects). Accepted under the rule (explicitly unrestricted), on Guy's allowing the host. It is a statement, not a
formal licence: the build checks the saved page for the phrase (`omusic/samples.py` TERMS) and
`fetch_samples_extra.sh` re-checks the live page and stops if the wording has changed. We credit it anyway
(art/CREDITS.md). Recording data from the instrument pages: French horn, Jessica Wiskus, 27 July 1997; bassoon (Fox
601), Max Wharton, 23 July 1997 ("With Vibrato"); tenor and bass trombone 27 July 1997; tuba (Mirafone 1865U CC),
David Spies, November 2003; all in the anechoic chamber of the Wendell Johnson Speech and Hearing Center, one Neumann
KM 84 (tuba: Earthworks) at 5 feet, 16-bit 44.1 kHz mono. The post-2012 "stereo" horn (ff only) is the same 1997 take
with mid-side widening added in Pro Tools (the MIS post-2012 page says so): not taken.

Rejected or not reachable from this network (github.com git + release assets, raw.githubusercontent.com, pypi,
theremin.music.uiowa.edu and karoryfer.com work; GitHub web pages and API, shop.karoryfer.com, versilian-studios.com,
freesound, archive.org, openair do not):

| Candidate | Why not |
|---|---|
| University of Iowa MIS tenor trombone, bass trombone, tuba | In the stash (licence fine, 2.1) but NOT indexed: not better than what we use (3, "Iowa MIS"). |
| Iowa MIS post-2012 "stereo" sets | The same takes with mid-side widening added (processing, not a recording). |
| Sonatina Symphonic Orchestra | CC Sampling Plus 1.0 (not CC0; restrictions) |
| Ixox Flute | CC BY 4.0 (attribution) |
| EMT-140 plate IRs (oramics/sampled) | CC BY |
| Voxengo free IRs (oramics/sampled, `IR/Voxengo/LICENSE.txt`) | "Permission is granted to anyone to use these impulse files royalty-free for any purpose, including commercial usage", but copyright reserved and redistribution restricted; modelled, not measured. Usable to render, never to ship; not needed (section 5). |
| G-Town Church Sampling Project | CC Sampling Plus 1.0 |
| TinySOL / OrchideaSOL (chromatic horn) | CC BY 4.0, and on zenodo (blocked) |
| Ethan Winer collection (bassoon with an E3, solo cello) | Listed as public domain by sfzinstruments, but no licence text in the repo and ethanwiner.com is not reachable: unverified, not downloaded. |
| Karoryfer **Bigcat Cello** | CC0 per the sfzinstruments catalogue (`data/sfz/instruments.yml` at sfzinstruments.github.io commit `cde59004c981`), download only at `shop.karoryfer.com/pages/free-karoryfer-x-bigcat-cello`. karoryfer.com (now allowed) is the label's band page with no samples; its sample links go to shop.karoryfer.com, which the proxy refuses (403, 2026-12-17). No GitHub mirror (the catalogue lists none; git names tried under sfzinstruments do not exist). Needs shop.karoryfer.com allowed; then check its LICENSE file is CC0 before use. |
| Karoryfer String Cyborgs | CC0 (git mirror `sfzinstruments/karoryfer.string-cyborgs` exists), but a synthesizer built on bowed-string single cycles (its readme): not an orchestral string sound. Not taken. |
| Other Karoryfer CC0 sets on GitHub (Fashionbass, Growlybass, Pastabass, Swagbass, Black And Blue Basses, Black And Green Guitars, Sneakybass) | Electric basses and guitars: nothing for an orchestral score. The rest (Emilyguitar, Bear Sax, Weresax, Squidpipes, 272 Merry Orks, Scarypiano, the drum kits) only on shop.karoryfer.com (blocked) and not orchestral either. |
| Etherealwinds Harp II CE, VCSL Keys, Virtuosity Drums | CC0, only on versilian-studios.com (blocked). |
| GM soundfonts (FluidR3, MuseScore General) | MIT-style notices, and MIDI-ish: against the brief. |

## 3. Inventory (measured)

Sampled pitches are actual (scientific) pitch. VSCO's orchestral folders and VCSL name octaves one lower than
scientific; Karoryfer War Tuba names one lower; Horse Pulse one higher; Meatbass as written (checked against each
set's SFZ key map and by measurement).

### VSCO 2 CE (all stereo 44.1 kHz)

| Instrument / articulation | Files | Range | Step (st) | Vel layers | RR | Gaps > 4 st |
|---|---|---|---|---|---|---|
| F Horn sus | 29 | A1-F5 | **14** | 4 (top two notes: 1) | 1 | **C4-D5** |
| F Horn stac | 54 | A1-F5 | **14** | 3 | 2 | **C4-D5** |
| F Horn mute | 17 | Bb2-F5 | 7 | 3 | 1 | Bb2-Eb3, F3-C4, Eb4-Ab4 |
| OldTrombone Sustain | 127 | F2-G4 | **2** | **5** | 3 | none |
| OldTrombone Short | 191 | F2-F4 | 2 | 3 | 7 | none |
| OldTrombone Vibrato / Buzz / Fall | 23 / 25 / 22 | Bb2-F4 / F2-D4 / G2-B3 | 2 | 1-2 | 2-3 | none |
| Tenor Trombone sus | 31 | Bb1-F4 | 7 | 3 | 1 | F2-Bb2, F3-C4 |
| Tenor Trombone stac / vib | 56 / 12 | Bb1-F4 / F2-Eb4 | 7 / 3 | 4 / 1 | 2 | stac: every fourth/fifth |
| Trumpet sus / susvib | 20 / 22 | F3-C6 | 4 | 2 / 2 | 1 | none |
| Trumpet stac | 66 | F3-C6 | 4 | 3 | 2 | none |
| Trumpet straight / harmon mute sus | 16 / 16 | Bb3-A5 | 5 | 2 | 1 | D4-G4 / Eb4-Ab4 |
| Tuba sus | 23 | F1-D4 | 5 | 3 | 1 | every fourth |
| Tuba stac | 64 | Bb1-D4 | 5 | 2 | 4 | every fourth |
| Violin Section susVib / Trem | 22 / 21 | G3-D6 | 4 | 2 | 1 | none (susVib: ~210 ms slow onset, pre-roll needed) |
| Violin Section Spic / Pizz | 44 / 44 | G3-D6 | 4 | 2 | 2 | none |
| Viola Section susvib / spic / pizz / trem | 26 / 48 / 46 / 24 | C3-D6 | 4 | 2 | 1-2 | none |
| Cello Section susvib / spic / pizzT / trem | 27 / 52 / 52 / 25 | C2-F5 | 4 | 2 | 1-2 | none |
| Solo Contrabass SusNV / SusVib / Spic / Pizz | 28 / 26 / 42 / 40 | E1-B3 | 4 | 2 | 1-2 | none |
| Solo Contrabass Trem | 16 | E1-B3 | 8 | 2 | 1 | Ab2-E3 |
| Solo Violin Arco Vib / spic / Pizz / Trem | 30 / 60 / 44 / 27 | G3-C7 | 4-7 | 2 | 1-2 | Pizz A5-E6 |
| Harp (KSHarp) | 23 | E1-F7 | 4 | 1 per note | 1 | none |
| Bassoon sus | 25 | Bb1-Eb5 | 7 | 2 | 1 | **C3-G3**, G3-C4, Eb4-Ab4 |
| Bassoon vib / stac | 21 / 46 | G2-C5 / Bb1-C5 | 7 / 5 | 2 | 2 | vib C3-G3; stac has E3 |
| Clarinet susLong / stac | 33 / 64 | D3-F#6 | 5 | 3 | 1-2 | every fourth |
| Oboe Sus / Vib / Stacc | 18 / 18 / 51 | Bb3-F6 | 5 | 2-3 | 1-2 | every fourth |
| Flute susNV / susvib / expvib / stac | 19 / 13 / 14 / 48 | C4-C7 | 5 | 1-4 | 1-2 | every fourth |
| Piccolo Sus / Stac | 5 / 5 | G5-G7 | 7-9 | 1 | 1 | thin |
| Timpani hits / rolls | 28 / 10 | 5 drums | | 3 | 2 | |
| Glock, Xylo, Marimba (VSCO) | 6 / 8 / 10 | | 7 | 1 | 1 | every fifth: avoid; VCSL has better |
| Keys: Organ, Upright Piano, Upright Nr1 | 64 / 69 / 79 | | | 3 | 2 | |
| VSCO 1 Percussion, Miscellania | ~700 | | | | | drums, cymbals, gong, triangles, tambourines, log drum, FX |

### VCSL (CC0; mostly 44.1 or 48 kHz stereo; "pitch fidelity first, few RR" by design)

| Instrument / articulation | Files | Range | Step | Vel layers | RR | Notes |
|---|---|---|---|---|---|---|
| Folk Harp (EWHarp = Etherealwinds) | 58 | C2-Ab6 | **2** | 2 | 1 | whole-tone sampled: best harp |
| Concert Harp (KSHarp) | 45 | F1-F7 | 4 | 2 (mf, f) | 1 | |
| Psaltery LongBow / Pluck / Spiccato | 11 each | Bb4-F#6 | 2 | 1 | 1 | high only |
| Strumstick (finger) | 57 | D3-A5 | 2 | 3 | 1 | |
| Dan Tranh Normal / Vibrato / Tremolo / Gliss | 48 / 32 / 16 / 12 | B2-B5 | 3 | 3 | 1 | mono |
| Baroque recorders: bass / tenor / alto / soprano | 12-15 per art. | F3-E5 / C4-C6 / F4-E6 / C5-C7 | 2-3 | 1 | 1 | Sustain, SusVib, Staccato |
| Ocarina small / typical | 10-21 | A4-C7 | 2-3 | 1 | 1 | |
| Renaissance organ 8' / 4' / Full | 27 each | C2-E7 | 2 | 1 | 1 | |
| Pipe organ quiet / loud (+ pedal) | 21 / 21 / 11 / 11 | C1-C7 | 3 | 1 | 1 | |
| Tenor Saxophone, Saxello | 46 / 16 | Ab2-E6 | 2-6 | 2 | 1 | off style |
| Hand Chimes | 19 | C4-C7 | 3 | 1 | 1 | good "stone bell" colour |
| Tubular Bells 1 / 2 | 18 / 22 | C5-F6 | 2 | 2-5 | 1 | |
| Vibraphone soft / hard / bowed | 22 / 22 / 6 | F3-E6 | 4 (bowed 7) | 2 | 1 | |
| Glockenspiel, Xylophone, Marimba, Balafon | 16-30 | | 5-7 | 2-3 | 1 | every fourth/fifth: shifts up to 3.5 st |
| Kalimbas, mbiras, nyunga nyunga | 15-27 | | 2-5 | 1 | 2 | |
| Wine glasses | 16 | Eb5-D6 | 4 | 1 | 1 | |
| Timpani 1 (Hit 30, Roll 10) | | | | 3 | 2-4 | |
| Timpani 2 Hit | 204 | 34 drum tunings, D2-G3 | ~1 | 3 | 2 | dense: no pitch shift needed if the tuning is measured right |
| Frame Drum (large, small) | 18 | | | 2-3 | 2 | hit, muted hit, hand |
| Bass drums, toms, darbuka, conga, bongos, cajon, snares | 6-39 each | | | 2-8 | 1-2 | |
| Cymbals, gongs, triangles, bell tree, mark tree, tambourines, shakers, anvil, etc. | | | | 1-5 | | |
| Pianos (Steinway B, Kawai, Yamaha, Knight), harpsichords, TX81Z | ~1500 | | | | | not inventoried (not in the brief's palette) |

### University of Iowa MIS (unrestricted, 2.1; mono 16-bit 44.1 kHz, anechoic; converted by `iowa_mis.py`)

Each scale file was cut at its gaps (the run count must equal the note count or the whole file is left out), every
note's pitch measured against its slot (within 0.6 st or left out), trimmed (3 ms before the attack to the end of the
release at the take's noise + 3 dB), one gain per instrument so pp / mf / ff keep their recorded level relation (the
MIS recorded every dynamic at one input level). Notes held less than 30 dB over the take's noise are left out. No EQ,
no denoise, no stereo processing.

| Instrument | Notes in | Range per dynamic | Step | Takes | Length | Noise | Left out |
|---|---|---|---|---|---|---|---|
| **French horn** (`ihorn_sus`) | 96 of 96 | ff Bb1-F5; mf Bb1-B2 + C4-F5; pp Bb1-B1 + C4-F5 (not recorded: pp C2-B3, mf C3-B3) | **1 (chromatic)** | 1 | 2.2-3.1 s (median 2.7; VSCO's 9.9) | take noise -67 to -80 dBFS; every note >= 32 dB over it | none |
| **Bassoon** with vibrato (`ibassoon_sus`) | 121 of 122 | Bb1-D5 at pp, mf and ff (E3 at all three) | **1** | 1 | 1.8-2.6 s (median 2.2) | >= 32 dB | 1 (< 30 dB SNR) |
| Tenor trombone | 74 of 99 | ff + mf E2-C5, pp only F4-C5 | 1 | 1 | 1.9-3.0 s | the pp/mf takes 22-28 dB over the noise | 25 (SNR) |
| Bass trombone | 73 of 131 | ff C2-F4, mf C2-G4, pp C4-Bb4 | 1 | 1 | 1.9-3.0 s | | 3 files (runs != notes), 24 notes (SNR); one ff note clips in the source |
| Tuba | 43 of 111 | ff C1-C4, mf E3-C4 | 1 | 1 | 1.4-1.8 s | the pp and most mf takes 17-29 dB over the noise | 3 files (runs != notes), 30 notes (SNR), 2 (pitch) |

Measured details: horn tuning per note -50 to +42 cents from equal temperament (the engine plays each note from its
measured pitch); layer spacing at the same note: ff - pp median 9.5 dB (7.6-18.8; at D4 16 dB, at D5 8.7 dB: the high
pp is played loud), ff - mf 5.3 dB. 54 of the 96 horn notes hold a real recorded release (file ends > 30 dB under the
body); the other 42 end at the MIS editor's fade. Spectral balance (1 s of held tone, from 0.3 s): horn C4 ff spectral
centroid 628 Hz with the energy above 4 kHz at -29.6 dB of the total, VSCO horn C4 loudest layer 506 Hz / -62.7 dB
(D3: 576 Hz / -34.3 dB against 482 Hz / -61.8 dB): the Iowa ff is a much brassier, brighter forte (anechoic, close,
cuivre); Iowa mf C4 (454 Hz / -59.1 dB) and D5 (597 Hz / -60.8 dB) sit with VSCO's (D5 596 Hz / -54.0 dB). Mono and
dry: the room and seat come from `omusic/space.py`. Whether that ff blends with the VSCO strings, and whether the
anechoic sound is right once roomed, is Guy's ear.

Not better than what we use (not indexed): Iowa tenor trombone (one take per note, pp unusable below F4) against VSCO
OldTrombone (F2-G4, every tone, 5 layers, 3 RR); bass trombone (one take, pp only C4 up); tuba (in practice one layer,
ff) against War Tuba (chromatic, 4 layers x 3 RR staccato) and VSCO tuba (3 layers).

### Karoryfer (CC0)

| Instrument / articulation | Files | Range | Step | Vel layers | RR | Notes |
|---|---|---|---|---|---|---|
| Meatbass arco (5-layer map) | 170 | A0-A4 | 3 | **5** | 2 (up/down bow) | mono; samples end at ~-38 dB (not for long holds) |
| Meatbass arco_looped | 102 | A0-A4 | 3 | 3 | 2 | loop points in the files: infinite sustain via sfizz |
| Meatbass pizz | 264 | A0-C4 | 3 | 4 | **4** | mono; reaches below the VSCO bass (E1) |
| War Tuba sustain | 27 | F1-G3 | **1 (chromatic)** | 1 (dynamics by CC1 EQ in its SFZ) | 1 | mono, 2 mics (condenser, dynamic); folk-band tuba, close |
| War Tuba staccato / staccatissimo | 324 / 324 | F1-G3 | 1 | 4 / 3 | 3 / 4 | stac samples cut at 1.2 s (end ~-27 dB: fade them) |
| Horse Pulse (bass tagelharpa pizz) | 448 | D2-F4 | 1 (chromatic) | pluck f / mp / p, nail | 6 / 4 / 2 / 4 | plucked folk-bass ostinato colour; + flams, FX |
| Gogodze Phu II | | | | | | lo-fi drum kit: not for this score |
| ganjo (CC0, itsclipping) | 61 | | | | | banjo: off style |
| **Smolken bass arco** (`sbass_arco`) | 159 (+ noises, extras: not mapped) | C1-A4 (C1 Eb1 F1 G1 Bb1 C2 D2 F2 A2 C3 E3 G3 A3 C4 E4 A4) | 5 | **5** (pp p mf f ff; levels -21 / -16 / -11 / -7 / 0 dB) | 2 (up / down bow) | mono 44.1 kHz float, median 3.8 s; all hold a real release; names scientific (SFZ: `arco_c1` keycenter 24) |
| **Smolken bass pizz** (`sbass_pizz`) | 129 | C1-A3 (C1 Eb1 G1 Bb1 D2 F2 A2 C3 E3 G3 A3) | 4 | 3 (p m f) | **4** (a-d) | mono, median 4.3 s |

## 4. The gaps the scores hit (notes shifted more than 2 semitones)

Measured over every note of theme + tail + both battle sets (all layers and stings), against the current index:

| Instrument | Notes > 2 st | Worst | Where | Fix (measured after the fix) |
|---|---|---|---|---|
| horn_sus | 26 of 44 | 7 st (G4 from D5), A4 -5, F4 +5, E4 +4 | theme bars 29-36 (A3 climax), courtyard win (1) | see 4.1: 0 notes > 2 st |
| bassoon_sus | 17 of 232 | E3 from G3, 3 st | courtyard b (8), library a/b (8), courtyard lose (1) | the scores were re-voiced since (no bassoon E3 left). **Iowa bassoon** (`ibassoon_sus`, chromatic, E3 at pp/mf/ff): the 163 bassoon_sus notes of today's scores at max 1.13 st (an A1, below its Bb1), 1 over 1 st; on VSCO today max 2.0, 52 over 1 st |
| tbn_sus | 4 of 52 | A3, 3 st | courtyard final | **VSCO OldTrombone Sustain** (F2-G4, every tone, 5 layers, 3 RR) + Tenor Trombone sus or War Tuba below F2: **0 > 2 st, max 1** |
| horn_mute | 4 of 48 | A3, 3 st | theme bars 24-28 | open horn A3 (horn_sus has A3 in 4 layers), played p; or drop the mute for those bars |
| tuba_sus | 4 of 4 | G1 from F1, 2.4 st | library final | **War Tuba** (chromatic F1-G3): 0 st |
| bass_sus | 1 of 2 | D1 (below E1, the VSCO bass's lowest) | courtyard lose | **Meatbass arco** (C1, Eb1 samples; 5 layers): 1 st |
| violin_solo | 4 of 49 | D5, exactly 2 st | theme, tail | inside the limit; Violin Section susVib has no D5 either |
| all others | 0 | | | |

Also from the critic's list, sample-side only:
- Library final, rewrite for drive: plucked / spiccato ostinato from VSCO Violin/Viola/Cello Section spic (2 layers,
  2 RR, every 2-4 st), Meatbass pizz (4 layers x 4 RR), Horse Pulse (6 RR plucks: a folk colour no orchestra library
  has), Concert/Folk Harp; short timpani strokes from VCSL Timpani 2 (34 tunings: pick the drum whose measured
  pitch is the note, no shifting; the "murky tuning" is more likely the index's 55-200 Hz principal-partial guess
  than the recordings: check the strongest partial against the 1 : 1.5 : 2 timpani series per drum).
- Library win sting, weak mid-register G: the instruments that have a real G3/G4 sample: Violin Section (G3),
  Cello Section (G2, G4 via 4-st grid), Trumpet sus (G4), OldTrombone (G2, G3), Folk Harp (whole tones), Hand Chimes.
- Theme tail chime jump (+7 dB at bar 45) is a level problem, not a sample problem.

### 4.1 The horn gap (C4-D5): what exists and the answer

- VSCO 2 CE F Horn sus/stac has nothing between C4 and D5, and D5/F5 exist only in the softest layer. VSCO's own SFZ
  map confirms it: `MOHorn_sus_C3_v4_1.wav` (C4) is stretched up to F#4 and `MOHorn_sus_D4_v1_1.wav` (D5) down to G4.
- No CC0 / public-domain / unrestricted French horn that fills it is reachable: VCSL has no brass at all; Karoryfer
  has no horn; Iowa MIS (the real fix) is blocked here and its terms are a statement, not a licence; SSO, TinySOL,
  Philharmonia, Ixox are attribution or restricted licences.
- Muted horn has Eb4, Ab4, Bb4 but it is another timbre: mixing it into an open-horn line would be the same
  "timbre flips inside a phrase" the critic heard.
- Answer: re-voice, not pitch-shift (natural sound, no processing tricks). The theme's climax line D4-D5
  (bars 29-36), checked note by note:

  | Voicing of the climax line | Max shift | Notes > 2 st |
  |---|---|---|
  | as written on VSCO horn (now) | 7 | 20 of 34 |
  | **horns 8vb (D3-D4) on VSCO horn sus, 4 layers** | 2 | 0 |
  | **line at pitch on VSCO Trumpet sus + susvib** (F4 from susvib) | 2 | 0 |
  | line at pitch on VSCO Violin Section susVib | 2 | 0 |
  | line 8vb on VSCO OldTrombone Sustain (5 layers, 3 RR) | 1 | 0 |

  Recommended: horns in unison an octave lower (the brass "heroic tenor" register, full 4-layer horn), doubled at
  pitch by one trumpet at mp-mf (blends as the top of the horn sound) and/or violins; trombones (OldTrombone) under.
  If Guy wants the solo-horn colour at that height, the only routes are allowing theremin.music.uiowa.edu and
  accepting the Iowa wording, or a future licensed purchase.
- **Update 2026-12-17: the gap is filled.** Guy allowed theremin.music.uiowa.edu; the Iowa MIS horn (wording 2.1) is
  chromatic C4-F5 at pp, mf and ff. Measured through the real sampler (`tools/music/horn_coverage.py`: the theme's
  horns part, bars 29-36, humanized and rendered alone, every note read back from the render log):

  | Climax line (34 notes, 4 slurred phrases) | Max shift | <= 0.25 st | 0.5-1 st | > 1 st | Cap violations | Phrases with a source or layer flip |
  |---|---|---|---|---|---|---|
  | **at pitch (D4-D5, A3 pick-ups) on Iowa horn** | **1.00** | 32 | 2 | 0 | 0 | **0** (layers per phrase: pp, ff, mf, ff) |
  | 8vb as written now (D3-D4) on Iowa horn | 1.08 | 32 | 1 | 1 | 0 | 0 |
  | 8vb as written now on VSCO horn (today's render) | 2.08 | 18 | 9 | 7 | 0 | 0 |
  | at pitch on VSCO horn | 7.00 | 7 | 0 | 27 | 20 | 1 |

  The two shifted notes at pitch are the renderer's own phrase hysteresis (a slurred line stays on the recording it
  is on when the next is within a semitone): C5 played by the B4 file (+1.00) in phrase 2, the second F4 by E4 (+0.86)
  in phrase 3. One take per note, so a repeated note inside 1 s also falls back to a neighbour; no note of the climax
  needs more than 1 semitone. The 8vb variant's 1.08 is the E3 file's own tuning (-8 cents) under a one-semitone
  hysteresis step. Every note of every horns part in today's scores (112) has an Iowa recording within 0.16 st.
  So the line can go back to the horns at pitch, on one source per phrase. The layer is chosen per phrase by its
  dynamic (pp for the first phrase at the scored velocities 0.61-0.71): the composer sets the velocities for the timbre
  wanted. Horn notes are 2.2-3.1 s; anything longer is extended by the sampler's looped body.
- **Fifth round (2026-12-17): used.** The theme's first horn plays the line at pitch on `ihorn_sus` (it leaves the
  two sixteenth flicks to the violins and the second horn: Iowa recorded A3 at ff only, so a phrase holding it would
  be locked to ff); a second horn on `ihorn_sus` keeps the tenor unison with the cellos. As built
  (`horn_coverage.py`):

  | Part (bars 29-36) | Notes | Max shift | <= 0.25 st | > 1 st | Cap violations | Layer per phrase | Flips |
  |---|---|---|---|---|---|---|---|
  | first horn, at pitch D4-D5, Iowa | 30 | 1.00 | 28 | 0 | 0 | mf, ff, ff, mf | 0 |
  | second horn, D3-D4 (A2 flicks), Iowa | 34 | 1.08 | 32 | 1 | 0 | ff, ff, ff, ff (C3-B3: ff only) | 0 |
  | the fourth round's horns, D3-D4, VSCO | 34 | 2.08 | 18 | 7 | 0 | layer 2 | 0 |

  The horns' velocities were raised for the Iowa layers (mf lies 4.7 dB and pp 8.6 dB under ff; at the scored
  0.61-0.71 the opening phrase took the pp take). In the mastered theme A3 measures -12.8 LUFS (fourth round -13.1);
  its 1-4 kHz share is unchanged (-9.1 dB), 400 Hz 1.8 dB lower (the tenor line moved up), 630 Hz +0.5 dB.
  Battle finals: the Iowa horn in place of VSCO's stretto horn (max shift 2.08 -> 1.1 st) made the spell masking
  gate worse with every EQ tried (library final hidden 31.4 -> 33.0-35.6 %, ducked 21.1 -> 22.2-25.3 %; courtyard
  final 32.5 -> 34.0 %), so the finals keep the VSCO horn. The courtyard's soft low horn calls (A2-D3 at about -18 dB)
  stay on VSCO too: Iowa has only ff from C3 to B3.
- Renderer side (whatever the voicing): never pick a different source sample note-to-note inside a slur when the
  shift is small: keep one sample group per phrase segment (hysteresis), so timbre and vibrato stay continuous.

## 5. Room / convolution reverb

No measured hall, church or stone-room IR under CC0 is reachable (OpenAIR is CC BY and blocked; EMT plate is CC BY;
Voxengo is royalty-free use but proprietary and modelled; freesound is excluded). Our own synthesis is allowed, so:

- `pyroomacoustics` 0.11.0 (MIT, on PyPI, installed here): image-source + ray-tracing room simulation with
  frequency-dependent absorption, scattering and air absorption. Test: 30 x 20 x 14 m stone hall, absorption 0.12,
  stereo pair 20 cm apart, 48 kHz: RT60 3.75 s, computed in 2.4 s. A shoebox courtyard (open ceiling = absorption
  1.0 above), a library (wood + books absorption) and a hall per map can be generated in code, seeded, with real
  early reflections and pre-delay from the geometry. The IRs are our synthesis (CREDITS: "synthesized with
  pyroomacoustics, MIT").
- Keep `omusic/room.py` for the late tail if it already measures well; use the simulated early reflections for depth
  (instruments placed at stage positions: one IR per seat, which also gives the stereo image).

## 6. sfizz (SFZ renderer), headless

- Not in Ubuntu 24.04's apt, not on PyPI. Built from source: `github.com/sfztools/sfizz` commit `5cd3693` with
  `cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DSFIZZ_JACK=OFF -DSFIZZ_RENDER=ON -DSFIZZ_SHARED=OFF
  -DENABLE_LTO=OFF` (dependencies come from GitHub through CPM; ~15 min on 8 cores). Binary copied to
  `/home/user/work/tools/bin/sfizz_render` (needs only libstdc++/libc).
- Works headless: `sfizz_render --sfz X.sfz --midi in.mid --wav out.wav -s 48000 --use-eot`. Tested with War Tuba
  `2-solo-poly.sfz` and Meatbass `03_arco_5vel.sfz` (Karoryfer's backslash paths load fine) and VSCO's
  `FHornSus.sfz`: ~2 s each for a 5 s phrase.
- Use it where an instrument's behaviour lives in its SFZ: Meatbass `arco_looped` (loop points), War Tuba sustain
  (CC1-driven dynamics/EQ), legato maps, round-robin sequencing. Everything else can stay in `omusic/render.py`,
  which already does measured pitch, layers and round-robins. Mixing both needs one MIDI export per part from the
  score; stems come back as WAV into the same mix bus.

## 7. Recommendations, in order

1. Done (fifth round): the theme climax's first horn at pitch on the Iowa horn, a second Iowa horn in the tenor
   octave (4.1); A/B preview for Guy. Iowa horn not used in the battle finals (spell masking worse, 4.1).
2. Trombones: switch `tbn_sus` (and `tbn_stac` -> OldTrombone Short, 3 layers x 7 RR) to VSCO **OldTrombone**:
   5 layers, every tone, round-robins. Tenor Trombone sus stays only for Bb1-E2 (or War Tuba below F2).
3. Tuba: **War Tuba** (chromatic, 4-layer x 3-RR staccato) for the library final's low strokes; VSCO tuba for long
   held notes if War Tuba's single-layer sustain sounds too folk.
4. Low strings: **Meatbass** pizz (4 x 4 RR) under the battle ostinati, arco for anything below E1.
5. Library final drive: VSCO section spiccato + Meatbass pizz + **Horse Pulse** plucks + VCSL Timpani 2 strokes on
   the measured drum; Folk Harp (whole-tone sampled) instead of KSHarp where the harp is exposed.
6. Done (fifth round): every sustained bassoon line is `ibassoon_sus` (VSCO's staccato bassoon stays in the theme),
   and the lines the fourth round had moved for VSCO's missing E3 are back in their written octaves (library A
   countersubject and episode bass, library B both scribes, library pre-final flick D3 F3, courtyard B' motif back on
   the bassoon from the stand-in horn, courtyard lose sting an octave under the cello instead of two). Measured: the
   library A loop's spell-band share -14.2 -> -18.0 dB and spell masking hidden 7.7 -> 4.1 %; courtyard B 27.8 ->
   26.8 %; library B 18.0 -> 16.5 %; notes shifted over 1 st: courtyard 14.3 -> 12.0 %, library 22.4 -> 16.2 %, theme
   27.8 -> 22.7 %.
   Bass: Smolken's pizz joins the VSCO contrabass pizz's round-robin pool (`Part.rr_with='sbass_pizz'`) in
   courtyard A and B and library B (courtyard A: the same file on the same pitch within 2 s 10 of 17 repeats -> 0;
   courtyard B 5/27 -> 2/27; library B notes over 1 st 4 -> 2). Smolken arco is not used: sampled every 2-5 st, the
   theme's contrabass G2 would be 2 st from it (VSCO SusNV: max 1.0 st).
7. Reverb: per-map synthesized rooms with pyroomacoustics (section 5).
8. Done: theremin.music.uiowa.edu (Iowa horn, bassoon; 2026-12-17). Still open: Bigcat Cello needs shop.karoryfer.com
   allowed (karoryfer.com itself has no samples; the proxy refused shop.karoryfer.com again in the fifth round,
   2026-12-17 19:00); until then the cello lines stay on the VSCO cello section.

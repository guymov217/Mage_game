#!/usr/bin/env bash
# Fetch only the CC0 sample folders our own music uses (VSCO 2 CE and VCSL, pinned commits) into a folder of
# their own, outside the repo. Then: export ORDAN_CC0_SAMPLES=<that folder>; python3 tools/music/build_ours.py
set -euo pipefail
DEST=${1:?usage: fetch_samples.sh <empty folder outside the repo>}
mkdir -p "$DEST" && cd "$DEST"
fetch() {   # repo commit paths...
  local repo=$1 commit=$2; shift 2
  [ -d "$repo" ] || git clone --filter=blob:none --no-checkout "https://github.com/sgossner/$repo.git" "$repo"
  cd "$repo"
  git sparse-checkout init --no-cone
  printf '%s\n' /LICENSE /README.md "$@" > .git/info/sparse-checkout
  git fetch --depth 1 origin "$commit" 2>/dev/null || true
  git checkout -q "$commit"
  grep -q "CC0 1.0" LICENSE || { echo "$repo: LICENSE is not CC0 1.0" >&2; exit 1; }
  cd ..
}
fetch VSCO-2-CE 440300901dfe9275fd84e0b7763af1f8443ae62e \
  '/Strings/Cello Section/' '/Strings/Solo Contrabass/' '/Strings/Viola Section/spic/' '/Strings/Viola Section/susvib/' \
  '/Strings/Viola Section/pizz/' '/Strings/Viola Section/trem/' '/Strings/Solo Violin/Arco Vib/' '/Strings/Harp/' \
  '/Brass/F Horn/' '/Brass/Tenor Trombone/' '/Brass/Tuba/' '/Woodwinds/Bassoon/' '/Woodwinds/Clarinet/' \
  '/Woodwinds/Flute/susNV/' '/Percussion/Timpani/' '/Percussion/Marimba/'
fetch VCSL c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e \
  '/Chordophones/Zithers/Psaltery, Bowed and Plucked/' '/Chordophones/Composite Chordophones/Folk Harp/' \
  '/Chordophones/Composite Chordophones/Concert Harp/' '/Chordophones/Composite Chordophones/Strumstick/' \
  '/Chordophones/Zithers/Dan Tranh/Normal/' '/Aerophones/Edge-blown Aerophones/Baroque Bass Recorder/' \
  '/Aerophones/Edge-blown Aerophones/Baroque Tenor Recorder/' '/Aerophones/Edge-blown Aerophones/Baroque Alto Recorder/' \
  '/Membranophones/Struck Membranophones/Frame Drum/' '/Membranophones/Struck Membranophones/Timpani 2/' \
  '/Idiophones/Struck Idiophones/Marimba/' '/Idiophones/Struck Idiophones/Balafon/Soft Mallet/' \
  '/Chordophones/Zithers/Upright Piano, Yamaha/Sustains/'
echo "samples ready in $DEST"

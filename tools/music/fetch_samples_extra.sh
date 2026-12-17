#!/usr/bin/env bash
# Fetch the extra sample sets named in tools/music/LIBRARIES.md into the same folder as fetch_samples.sh, pinned by
# release zip sha256 or git commit:
# - Karoryfer Samples CC0 sets via the sfzinstruments GitHub mirror (War Tuba, Horse Pulse, Meatbass, D. Smolken's
#   Double Bass); every set's own LICENSE is checked for "CC0 1.0" after unpacking;
# - University of Iowa Musical Instrument Samples (theremin.music.uiowa.edu): French horn, bassoon, tenor and bass
#   trombone, tuba (pre-2012 mono sets, all dynamics). Their terms are a statement on the MIS page, not a licence file:
#   the live page is fetched, saved as iowa_mis/MIS.html and must still say "may be downloaded and used for any
#   projects, without restrictions", else nothing is unpacked. The scales are then cut into per-note WAVs by
#   tools/music/iowa_mis.py (iowa_mis/<Instrument>/, with a per-instrument .json report).
# Usage: tools/music/fetch_samples_extra.sh <the ORDAN_CC0_SAMPLES folder>
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
DEST=${1:?usage: fetch_samples_extra.sh <samples folder>}
mkdir -p "$DEST/_zips/iowa_mis" "$DEST/karoryfer" "$DEST/iowa_mis/aiff" && cd "$DEST"

zip_set() {   # url sha256 folder
  local url=$1 sum=$2 dir=$3 f="_zips/$(basename "$1")"
  [ -f "$f" ] || curl -sSL --retry 3 -o "$f" "$url"
  echo "$sum  $f" | sha256sum -c --quiet - || { echo "$f: sha256 mismatch" >&2; exit 1; }
  [ -d "karoryfer/$dir" ] || unzip -q "$f" -d "karoryfer/$dir"
}
git_set() {   # repo commit folder
  local repo=$1 commit=$2 dir=$3
  [ -d "karoryfer/$dir" ] || git clone -q --depth 1 "https://github.com/sfzinstruments/$repo.git" "karoryfer/$dir"
  (cd "karoryfer/$dir" && [ "$(git rev-parse HEAD)" = "$commit" ] || { echo "$repo: not at $commit" >&2; exit 1; })
}
lic() {       # folder-with-LICENSE  [repo@commit holding the licence if the zip carries none]
  local text
  if [ -f "$1/LICENSE" ]; then text=$(cat "$1/LICENSE")
  else text=$(curl -sSL "https://raw.githubusercontent.com/sfzinstruments/${2%@*}/${2#*@}/LICENSE"); fi
  grep -q "CC0 1.0" <<<"$text" || { echo "$1: licence is not CC0 1.0" >&2; exit 1; }
}

zip_set https://github.com/sfzinstruments/karoryfer.war-tuba/releases/download/v1.002/Karoryfer_War_Tuba_v1002.zip \
  4f0b065c18b89111df4281df34c5120cd2d5b9a0c6b316835ec08d7891fd88d9 Karoryfer_War_Tuba_v1002
lic karoryfer/Karoryfer_War_Tuba_v1002/War_tuba
zip_set https://github.com/sfzinstruments/Karoryfer.HorsePulse/releases/download/v1.000/Karoryfer_Horse_Pulse_1000.zip \
  52157e831b82e0b1c512abda701f9133b8cd415b42a696b4d9b133946fa2e458 Karoryfer_Horse_Pulse_1000
lic karoryfer/Karoryfer_Horse_Pulse_1000 Karoryfer.HorsePulse@6f4749d54512d762098ca726a3cbd13444562904
git_set karoryfer.meatbass ac9e859564bda286ab5ec672d00ff1aa2fef2895 meatbass
lic karoryfer/meatbass
git_set dsmolken.double-bass c2985eb647109d2a8f30a70071e3e163339d7396 dsmolken_double_bass
lic karoryfer/dsmolken_double_bass

# ---- University of Iowa MIS
IOWA=https://theremin.music.uiowa.edu
IOWA_TERMS="may be downloaded and used for any projects, without restrictions"
curl -sS --retry 5 --retry-all-errors -o iowa_mis/MIS.html "$IOWA/MIS.html"
tr -s ' \t\r\n' ' ' < iowa_mis/MIS.html | grep -qF "$IOWA_TERMS" \
  || { echo "Iowa MIS: the page no longer says \"$IOWA_TERMS\": stop, ask Guy" >&2; exit 1; }
iowa_set() {  # path-under-sound-files sha256 instrument-folder
  local f="_zips/iowa_mis/$(basename "$1")"
  [ -f "$f" ] || curl -sS --retry 5 --retry-all-errors -o "$f" "$IOWA/sound%20files/MIS/$1"
  echo "$2  $f" | sha256sum -c --quiet - || { echo "$f: sha256 mismatch" >&2; exit 1; }
  [ -d "iowa_mis/aiff/$3" ] || unzip -q "$f" -d "iowa_mis/aiff/$3"
}
iowa_set Brass/frenchhorn/Horn.zip 99c2cb783797c01cc7e22dc1385b0e1c6fd6432ca82a039259ecd29f6bc34242 Horn
iowa_set Woodwinds/bassoon/Bassoon.zip 38db67cf7a5193b81de6179123d03784beded64d543235d68ebe9d75c160b001 Bassoon
iowa_set Brass/tenortrombone/TenorTrombone.zip 175725e27f9e3a89efc5e6c4cd70ba3e07443afe47a09b89807ee8a1eb8e2020 TenorTrombone
iowa_set Brass/basstrombone/BassTrombone.zip 9ecc59f0bab1c9001d5f5b0436aa0a95217805a9cdb376e78e723a7684b8cfd0 BassTrombone
iowa_set Brass/tuba/tuba.zip bc682e0bdc8289d833ed22e6695021e52086b76ad47ed9d8796030abd6681901 tuba
for p in Horn:Horn Bassoon:Bassoon TenorTrombone:TenorTrombone BassTrombone:BassTrombone tuba:Tuba; do
  [ -d "iowa_mis/${p##*:}" ] || python3 "$HERE/iowa_mis.py" "iowa_mis/aiff/${p%%:*}" iowa_mis "${p##*:}" > "iowa_mis/${p##*:}.log"
done
echo "extra sets ready in $DEST/karoryfer and $DEST/iowa_mis"

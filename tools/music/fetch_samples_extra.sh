#!/usr/bin/env bash
# Fetch the extra CC0 sample sets named in tools/music/LIBRARIES.md (Karoryfer Samples, via the sfzinstruments
# GitHub mirror) into the same folder as fetch_samples.sh, pinned by release zip sha256 or git commit.
# Every set's own LICENSE is checked for "CC0 1.0" after unpacking.
# Usage: tools/music/fetch_samples_extra.sh <the ORDAN_CC0_SAMPLES folder>
set -euo pipefail
DEST=${1:?usage: fetch_samples_extra.sh <samples folder>}
mkdir -p "$DEST/_zips" "$DEST/karoryfer" && cd "$DEST"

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
echo "extra sets ready in $DEST/karoryfer"

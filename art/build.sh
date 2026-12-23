#!/usr/bin/env bash
# Exports the art for the game: every art/X.aseprite becomes public/art/X.png, plus X.json if it has animation tags or named slices.
# art/icon.aseprite is the app icon and becomes public/icon-*.png instead.
#   art/build.sh                  export what changed since the last time (keeps your hand edits)
#   art/build.sh street hero      export only files whose names start with these
#   art/build.sh redraw street    draw them again from art/scripts first. This OVERWRITES hand edits in those files.
set -e
cd "$(dirname "$0")/.."
export ASE="${ASEPRITE:-$LOCALAPPDATA/Programs/Aseprite/Aseprite.exe}" ROOT="$(pwd -W 2>/dev/null || pwd)" FORCE=
if [ "$1" = redraw ]; then REDRAW=1; shift; fi
names=("$@")
wanted() { local n; [ ${#names[@]} -eq 0 ] && return 0; for n in "${names[@]}"; do [[ $1 == "$n"* ]] && return 0; done; return 1; }

if [ -n "$REDRAW" ]; then
  for s in art/scripts/*.lua; do for p in $(sed -n 's/^-- pieces: //p' "$s"); do if wanted "$p"; then echo "$s $p"; fi; done; done |
    xargs -P 8 -L 1 bash -c '"$ASE" -b --script-param root="$ROOT" --script-param only="$1" --script "$0" >/dev/null'
fi

export_one() {
  local n="$1" from="art/$1.aseprite" to="public/art/$1"
  if [ "$n" = icon ]; then # the app icon: whole pixels, 8 and 3 times as big; the last one is its middle 60x60
    "$ASE" -b "$from" --scale 8 --save-as public/icon-512.png >/dev/null
    "$ASE" -b "$from" --scale 3 --save-as public/icon-192.png >/dev/null
    "$ASE" -b "$from" --scale 3 --crop 6,6,180,180 --save-as public/icon-180.png >/dev/null
  elif [ -n "$("$ASE" -b --list-tags "$from")" ]; then
    local small=""; case "$n" in chandelier|begonia*) small="--color-mode indexed";; esac # big ones that keep to the palette: less than half the size
    "$ASE" -b "$from" $small --sheet "$to.png" --data "$to.json" --format json-array --sheet-type packed --trim --border-padding 1 --shape-padding 1 --list-tags --filename-format '{frame}' >/dev/null
    node -e '
      const { frames, meta } = JSON.parse(require("fs").readFileSync(process.argv[1])); let next = 0;
      for (const t of meta.frameTags) { if (t.from !== next || t.to < t.from) throw Error(`animation tags overlap or leave gaps at ${t.name} in ${process.argv[1]}`); next = t.to + 1; }
      if (next !== frames.length) throw Error(`frames without a tag in ${process.argv[1]}`);' "$to.json"
  elif [ -n "$("$ASE" -b --list-slices "$from")" ]; then
    "$ASE" -b "$from" --sheet "$to.png" --data "$to.json" --format json-array --list-slices >/dev/null
  else "$ASE" -b "$from" --save-as "$to.png"; fi
  echo "exported $n"
}
export -f export_one
for f in art/*.aseprite; do
  n="$(basename "$f" .aseprite)"; to="public/art/$n.png"; if [ "$n" = icon ]; then to=public/icon-180.png; fi
  if wanted "$n" && { [ "$f" -nt "$to" ] || [ -n "$REDRAW" ]; }; then echo "$n"; fi
done | xargs -r -P 8 -I{} bash -c 'export_one {}'

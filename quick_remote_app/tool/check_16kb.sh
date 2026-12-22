#!/bin/sh
# Checks that every native library in an Android App Bundle (.aab) or APK
# can run on a 16 KB memory page device, which Google Play requires of new
# apps targeting Android 15+: each ELF LOAD segment aligned to 16 KB
# (0x4000) or more, and in an APK the uncompressed .so files zip-aligned to
# 16 KB too (zipalign -P 16). Only arm64-v8a and x86_64 are checked; 32-bit
# libraries run on 4 KB pages only and need no 16 KB alignment.
#
#   sh tool/check_16kb.sh build/app/outputs/bundle/release/app-release.aab
#   sh tool/check_16kb.sh build/app/outputs/flutter-apk/app-release.apk
#
# Needs unzip and readelf (binutils); for an APK also zipalign from the
# Android build tools ($ANDROID_HOME, else ~/Android/Sdk). Exits 1 when a
# library is not aligned or there is none to check.
set -eu

file=${1:?usage: check_16kb.sh <app.aab|app.apk>}
[ -f "$file" ] || { echo "no such file: $file" >&2; exit 2; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

unzip -q -o "$file" '*.so' -d "$work" 2> /dev/null || true

bad=0
count=0
for so in $(find "$work" -name '*.so' | sort); do
  case "$so" in
    */arm64-v8a/*|*/x86_64/*) ;;
    *) continue ;;
  esac
  count=$((count + 1))
  # The smallest alignment among the LOAD segments (hex, as readelf prints it).
  min=$(readelf -lW "$so" | awk '$1 == "LOAD" { print $NF }' | while read -r a; do printf '%d\n' "$a"; done | sort -n | head -n 1)
  name=${so#"$work"/}
  if [ -z "$min" ] || [ "$min" -lt 16384 ]; then
    echo "NOT ALIGNED  $name (LOAD align $min)"
    bad=1
  else
    echo "ok           $name"
  fi
done

if [ "$count" -eq 0 ]; then
  # An app without any would pass on 16 KB devices, but both of ours have
  # some: the build or the unzip went wrong.
  echo "no 64-bit native libraries in $file" >&2
  exit 1
fi

case "$file" in
  *.apk)
    sdk=${ANDROID_HOME:-$HOME/Android/Sdk}
    zipalign=$(ls "$sdk"/build-tools/*/zipalign 2> /dev/null | sort -V | tail -n 1)
    if [ -n "$zipalign" ]; then
      if "$zipalign" -c -P 16 -v 4 "$file" > "$work/zipalign.txt" 2>&1; then
        echo "ok           zip alignment (16 KB)"
      else
        grep -v '(OK' "$work/zipalign.txt" | tail -n 20
        echo "NOT ALIGNED  zip alignment (16 KB)"
        bad=1
      fi
    else
      echo "zipalign not found: zip alignment not checked" >&2
    fi
    ;;
esac

exit $bad

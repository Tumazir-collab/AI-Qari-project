#!/bin/sh
# Extract the Linux/WSL build tools into a temporary directory.
set -eu
project=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
tools=$(mktemp -d /tmp/ai-qari-tumazir.XXXXXX)
cleanup() {
  case "$tools" in /tmp/ai-qari-tumazir.*) rm -rf -- "$tools" ;; esac
}
trap cleanup EXIT
cd "$tools"
curl -fL 'https://download.kde.org/stable/glaxnimate/0.6.0/linux/glaxnimate-0.6.0-x86_64.AppImage' -o glaxnimate.AppImage
chmod +x glaxnimate.AppImage
apt-get download libopengl0 libglvnd0
for package in ./*.deb; do dpkg-deb -x "$package" "$tools/runtime"; done
./glaxnimate.AppImage --appimage-extract >/dev/null
export QT_QPA_PLATFORM=offscreen
export LD_LIBRARY_PATH="$tools/runtime/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
python3 "$project/tool/create_tumazir_mascot.py" --glaxnimate "$tools/squashfs-root/AppRun"
mkdir -p "$project/output/tumazir-mini/frames"
for state in idle happy excited celebration sad encouraging; do
  mkdir -p "$project/output/tumazir-mini/sequence/$state"
  "$tools/squashfs-root/AppRun" "$project/assets/animations/tumazir_mini/source/$state.rawr" --export "$project/assets/animations/tumazir_mini/source/$state.svg"
  "$tools/squashfs-root/AppRun" "$project/assets/animations/tumazir_mini/source/$state.rawr" --render "$project/output/tumazir-mini/frames/$state.png" --frame 36
  "$tools/squashfs-root/AppRun" "$project/assets/animations/tumazir_mini/source/$state.rawr" --render "$project/output/tumazir-mini/sequence/$state/frame.png" --frame all
done

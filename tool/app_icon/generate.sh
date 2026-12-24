#!/bin/sh
# Makes the app icons of every platform from tool/app_icon/icon.png (1024 px, no
# transparency). Run it from the repo root after a change of that file, and
# commit what it writes. Needs ffmpeg.
set -eu

source=tool/app_icon/icon.png
background=0x26092C

# icon <size> <file>: the whole picture.
icon() {
  ffmpeg -v error -y -i "$source" -vf "scale=$1:$1:flags=lanczos" \
    -frames:v 1 -update 1 -pix_fmt rgb24 "$2"
}

# padded <size> <picture size> <file>: smaller, on its background, for the
# platforms that cut a circle or another shape out of it.
padded() {
  ffmpeg -v error -y -i "$source" -vf \
    "scale=$2:$2:flags=lanczos,pad=$1:$1:(ow-iw)/2:(oh-ih)/2:color=$background" \
    -frames:v 1 -update 1 -pix_fmt rgb24 "$3"
}

ios=ios/Runner/Assets.xcassets/AppIcon.appiconset
for file in "$ios"/*.png; do
  name=$(basename "$file" .png) # Icon-App-83.5x83.5@2x
  points=${name#Icon-App-}
  points=${points%%x*}
  scale=${name##*@}
  icon "$(awk "BEGIN { print $points * ${scale%x} }")" "$file"
done

for size in 16 32 64 128 256 512 1024; do
  icon $size macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_$size.png
done

# Android 8 and later cuts its own shape out of 108 dp, of which the middle
# 66 dp always show. Android 7 shows the plain picture.
res=android/app/src/main/res
for density in mdpi:2 hdpi:3 xhdpi:4 xxhdpi:6 xxxhdpi:8; do
  halves=${density#*:} # px of 2 dp
  folder=$res/mipmap-${density%:*}
  icon $((24 * halves)) "$folder/ic_launcher.png"
  padded $((54 * halves)) $((37 * halves)) "$folder/ic_launcher_foreground.png"
done

icon 32 web/favicon.png
for size in 192 512; do
  icon $size web/icons/Icon-$size.png
  # The middle 80% always show.
  padded $size $((size * 88 / 100)) web/icons/Icon-maskable-$size.png
done

ffmpeg -v error -y -i "$source" -filter_complex \
  "split=4[a][b][c][d];[a]scale=16:16[a];[b]scale=32:32[b];[c]scale=48:48[c];[d]scale=256:256[d]" \
  -map "[a]" -map "[b]" -map "[c]" -map "[d]" -frames:v 1 \
  windows/runner/resources/app_icon.ico

#!/usr/bin/env bash
# Turns a downloaded track into the clips of the library (task 3.3).
#
#   tool/prepare_audio.sh [-s START] [-e END] [-l LUFS] INPUT OUT_DIR ID
#
# Cuts at most 29 s from START to END (seconds; default: the whole track. iOS
# AlarmKit takes sounds under 30 s), fades 0.5 s in and out, normalizes
# loudness to LUFS (default -14; the library uses -18 for a gentle clip, -16
# for a medium and -14 for a strong one, as an iPhone has no other way to ring
# gently; two passes, true peak -1.5 dBTP), and writes OUT_DIR/ID.mp3 (Android,
# desktop, web) and OUT_DIR/ios/ID.caf (iOS: 16-bit linear PCM, mono, in a CAF
# file, which an alarm sound can be). Needs ffmpeg with libmp3lame. Keep the originals out of the repo.
set -euo pipefail

MAX=29        # longest clip, in seconds
FADE=0.5      # fade in and out, in seconds
LUFS=-14      # target loudness, unless -l gives another
TP=-1.5       # true peak ceiling, dBTP
RATE=44100

usage="usage: $0 [-s START] [-e END] [-l LUFS] INPUT OUT_DIR ID"
start=0
end=
while getopts "s:e:l:" opt; do
  case "$opt" in
    s) start="$OPTARG" ;;
    e) end="$OPTARG" ;;
    l) LUFS="$OPTARG" ;;
    *) echo "$usage" >&2; exit 2 ;;
  esac
done
shift $((OPTIND - 1))
[ $# -eq 3 ] || { echo "$usage" >&2; exit 2; }
in="$1"; out_dir="$2"; id="$3"

command -v ffmpeg >/dev/null || { echo "ffmpeg is not installed" >&2; exit 1; }
command -v ffprobe >/dev/null || { echo "ffprobe is not installed" >&2; exit 1; }
[ -f "$in" ] || { echo "no such file: $in" >&2; exit 1; }
case "$id" in
  *[!a-z0-9-]*|"") echo "id must be lowercase letters, digits and dashes: $id" >&2; exit 2 ;;
esac

total=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$in")
# The length of the clip: from START to END, at most MAX.
len=$(awk -v t="$total" -v e="$end" -v s="$start" -v m="$MAX" \
  'BEGIN { if (e != "" && e + 0 < t + 0) t = e; l = t - s; if (l > m) l = m; if (l <= 1) exit 1; printf "%.3f", l }') \
  || { echo "less than 1 s of audio after $start s" >&2; exit 1; }
fade_out_at=$(awk -v l="$len" -v f="$FADE" 'BEGIN { printf "%.3f", l - f }')

shape="atrim=start=${start}:duration=${len},asetpts=PTS-STARTPTS,afade=t=in:d=${FADE},afade=t=out:st=${fade_out_at}:d=${FADE}"

# Pass 1: measure the loudness of the cut.
stats=$(ffmpeg -hide_banner -nostdin -i "$in" \
  -af "${shape},loudnorm=I=${LUFS}:TP=${TP}:LRA=11:print_format=json" \
  -f null - 2>&1)
get() { printf '%s\n' "$stats" | sed -n "s/.*\"$1\" *: *\"\\(.*\\)\".*/\\1/p" | tail -1; }
mi=$(get input_i); mtp=$(get input_tp); mlra=$(get input_lra)
mth=$(get input_thresh); moff=$(get target_offset)
[ -n "$mi" ] && [ -n "$moff" ] || { echo "could not measure loudness" >&2; exit 1; }

# Pass 2: apply it, linear gain only, then export.
norm="${shape},loudnorm=I=${LUFS}:TP=${TP}:LRA=11:measured_I=${mi}:measured_TP=${mtp}:measured_LRA=${mlra}:measured_thresh=${mth}:offset=${moff}:linear=true,aresample=${RATE}"
mkdir -p "$out_dir/ios"
ffmpeg -hide_banner -loglevel error -nostdin -y -i "$in" -af "$norm" \
  -codec:a libmp3lame -b:a 160k "$out_dir/$id.mp3"
ffmpeg -hide_banner -loglevel error -nostdin -y -i "$in" -af "$norm" \
  -ac 1 -codec:a pcm_s16le -f caf "$out_dir/ios/$id.caf"

for f in "$out_dir/$id.mp3" "$out_dir/ios/$id.caf"; do
  d=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$f")
  awk -v d="$d" -v m="$MAX" 'BEGIN { exit !(d <= m + 0.05) }' \
    || { echo "$f is $d s, longer than $MAX s" >&2; exit 1; }
  echo "$f  ${d}s"
done

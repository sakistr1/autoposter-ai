set -euo pipefail
DIR="static/generated"; shopt -s nullglob
made=0
thumb(){ in="$1"; pid="$2"; out="$DIR/${pid}.png"; [[ -f "$out" ]] && return 0
ffmpeg -y -ss 0 -i "$in" -frames:v 1 -vf "thumbnail,scale=720:-2" "$out" </dev/null >/dev/null 2>&1 && echo "PNG -> $out" && made=$((made+1)); }
for v in "$DIR"/prev_*_h264_bgm.mp4 "$DIR"/prev_*_h264.mp4 "$DIR"/prev_*.mp4 "$DIR"/prev_*_vp9.webm "$DIR"/prev_*.webm; do
  b=$(basename "$v"); pid=${b%_h264_bgm.mp4}; pid=${pid%_h264.mp4}; pid=${pid%.mp4}; pid=${pid%_vp9.webm}; pid=${pid%.webm}
  thumb "$v" "$pid"
done
echo "created=$made"

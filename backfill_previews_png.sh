set -euo pipefail
DIR="static/generated"; shopt -s nullglob
make_png(){
  in="$1"; pid="$2"; out="$DIR/${pid}.png"
  [[ -f "$out" ]] && return 0
  ffmpeg -y -ss 0 -i "$in" -frames:v 1 -vf "thumbnail,scale=720:-2" "$out" </dev/null
  echo "PNG -> $out"
}
for mp4 in "$DIR"/prev_*_h264_bgm.mp4 "$DIR"/prev_*_h264.mp4 "$DIR"/prev_*.mp4; do
  b=$(basename "$mp4")
  pid=${b%_h264_bgm.mp4}; pid=${pid%_h264.mp4}; pid=${pid%.mp4}
  make_png "$mp4" "$pid"
done
for wb in "$DIR"/prev_*_vp9.webm "$DIR"/prev_*.webm; do
  b=$(basename "$wb")
  pid=${b%_vp9.webm}; pid=${pid%.webm}
  make_png "$wb" "$pid"
done

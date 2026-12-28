#!/bin/bash
set -euo pipefail

fail() { printf 'error: %s\n' "$*" >&2; exit 1; }

ARCHIVE="${1:?Usage: $0 <ffmpeg-package.tar.gz>}"
[[ -f "$ARCHIVE" ]] || fail "Package archive not found: $ARCHIVE"

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/ffmpeg-smoke.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

PACKAGE_DIR="$WORK_DIR/package"
mkdir -p "$PACKAGE_DIR"
tar -xzf "$ARCHIVE" -C "$PACKAGE_DIR"

FFMPEG="$PACKAGE_DIR/bin/ffmpeg"
FFPROBE="$PACKAGE_DIR/bin/ffprobe"
[[ -x "$FFMPEG" && -x "$FFPROBE" ]] || fail "Missing ffmpeg or ffprobe binary in $ARCHIVE"

OS="$(uname -s)"
case "$OS" in
  Darwin)
    for binary in "$FFMPEG" "$FFPROBE"; do
      file "$binary" | grep -q 'arm64' || fail "Expected arm64 binary: $binary"
      otool -l "$binary" | grep -A 4 'LC_BUILD_VERSION' | grep -q 'minos 15.0' \
        || fail "Expected minos 15.0 in $binary"
      if otool -L "$binary" | grep -Eq '/opt/homebrew|/usr/local'; then
        otool -L "$binary" >&2
        fail "Unexpected Homebrew runtime dependency in $binary"
      fi
    done
    ;;
  Linux)
    for binary in "$FFMPEG" "$FFPROBE"; do
      file "$binary" | grep -q 'statically linked' \
        || fail "Expected statically linked binary: $binary"
      if readelf -d "$binary" 2>/dev/null | grep -q 'NEEDED'; then
        readelf -d "$binary" >&2
        fail "Unexpected shared library dependency in $binary"
      fi
    done
    ;;
  *)
    fail "Unsupported OS for smoke test: $OS"
    ;;
esac

ENCODERS="$("$FFMPEG" -hide_banner -encoders 2>&1)"
for encoder in libx264 libmp3lame libopus libx265 libvpx libvpx-vp9 libvorbis libsvtav1 libwebp libwebp_anim ' aac '; do
  printf '%s\n' "$ENCODERS" | grep -q "$encoder" || fail "Missing encoder: $encoder"
done
if [[ "$OS" == Darwin ]]; then
  printf '%s\n' "$ENCODERS" | grep -q h264_videotoolbox || fail "Missing encoder: h264_videotoolbox"
fi

FILTERS="$("$FFMPEG" -hide_banner -filters 2>&1)"
for filter in drawtext subtitles ass; do
  printf '%s\n' "$FILTERS" | grep -Eq "[[:space:]]${filter}[[:space:]]" || fail "Missing filter: $filter"
done

"$FFMPEG" -hide_banner -v error -y -f lavfi -i 'testsrc2=duration=1:size=320x240:rate=30' \
  -f lavfi -i 'sine=frequency=1000:sample_rate=48000:duration=1' \
  -c:v libx264 -preset ultrafast -b:v 500k -c:a aac -b:a 96k -shortest \
  "$WORK_DIR/smoke.mp4"
"$FFPROBE" -v error -select_streams v:0 -show_entries stream=codec_name \
  -of default=noprint_wrappers=1:nokey=1 "$WORK_DIR/smoke.mp4" | grep -qx h264

"$FFMPEG" -hide_banner -v error -y -f lavfi -i 'testsrc2=duration=1:size=320x240:rate=24' \
  -c:v libx265 -preset ultrafast -x265-params log-level=error "$WORK_DIR/hevc.mp4"
"$FFPROBE" -v error -select_streams v:0 -show_entries stream=codec_name \
  -of default=noprint_wrappers=1:nokey=1 "$WORK_DIR/hevc.mp4" | grep -qx hevc

"$FFMPEG" -hide_banner -v error -y -f lavfi -i 'testsrc2=duration=1:size=320x240:rate=24' \
  -pix_fmt yuv420p10le -c:v libx265 -preset ultrafast -x265-params log-level=error \
  "$WORK_DIR/hevc10.mp4"
"$FFPROBE" -v error -select_streams v:0 -show_entries stream=pix_fmt \
  -of default=noprint_wrappers=1:nokey=1 "$WORK_DIR/hevc10.mp4" | grep -qx yuv420p10le

"$FFMPEG" -hide_banner -v error -y -f lavfi -i 'testsrc2=duration=1:size=320x240:rate=24' \
  -pix_fmt yuv420p12le -c:v libx265 -preset ultrafast -x265-params log-level=error \
  "$WORK_DIR/hevc12.mp4"
"$FFPROBE" -v error -select_streams v:0 -show_entries stream=pix_fmt \
  -of default=noprint_wrappers=1:nokey=1 "$WORK_DIR/hevc12.mp4" | grep -qx yuv420p12le

"$FFMPEG" -hide_banner -v error -y -f lavfi -i 'testsrc2=duration=1:size=320x240:rate=24' \
  -c:v libvpx -deadline realtime -cpu-used 8 -b:v 500k "$WORK_DIR/vp8.webm"
"$FFPROBE" -v error -select_streams v:0 -show_entries stream=codec_name \
  -of default=noprint_wrappers=1:nokey=1 "$WORK_DIR/vp8.webm" | grep -qx vp8

"$FFMPEG" -hide_banner -v error -y -f lavfi -i 'testsrc2=duration=1:size=320x240:rate=24' \
  -c:v libvpx-vp9 -deadline realtime -cpu-used 8 -b:v 500k "$WORK_DIR/vp9.webm"
"$FFPROBE" -v error -select_streams v:0 -show_entries stream=codec_name \
  -of default=noprint_wrappers=1:nokey=1 "$WORK_DIR/vp9.webm" | grep -qx vp9

"$FFMPEG" -hide_banner -v error -y -f lavfi -i 'testsrc2=duration=1:size=320x240:rate=24' \
  -c:v libsvtav1 -preset 12 -crf 45 "$WORK_DIR/av1.mkv"

"$FFMPEG" -hide_banner -v error -y -f lavfi -i 'testsrc2=duration=0.2:size=320x240:rate=10' \
  -frames:v 1 -c:v libwebp "$WORK_DIR/smoke.webp"
"$FFPROBE" -v error -select_streams v:0 -show_entries stream=codec_name \
  -of default=noprint_wrappers=1:nokey=1 "$WORK_DIR/smoke.webp" | grep -qx webp

"$FFMPEG" -hide_banner -v error -i "$WORK_DIR/smoke.mp4" -vf scale=160:120 -f null -

FONT_FILE=""
for candidate in \
  /System/Library/Fonts/Helvetica.ttc \
  /System/Library/Fonts/Supplemental/Arial.ttf \
  /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf \
  /usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf \
  /usr/share/fonts/truetype/ubuntu/Ubuntu-R.ttf; do
  if [[ -f "$candidate" ]]; then
    FONT_FILE="$candidate"
    break
  fi
done
if [[ -z "$FONT_FILE" ]]; then
  FONT_FILE="$(find /System/Library/Fonts /usr/share/fonts -type f \( -name '*.ttf' -o -name '*.otf' -o -name '*.ttc' \) 2>/dev/null | head -n 1 || true)"
fi
[[ -n "$FONT_FILE" ]] || fail "Could not find a system font file for drawtext/subtitles smoke test."

"$FFMPEG" -hide_banner -v error -y -f lavfi -i 'testsrc2=duration=0.5:size=320x240:rate=10' \
  -vf "drawtext=fontfile=${FONT_FILE}:text='Smoke Test':fontsize=24:fontcolor=white:x=10:y=10" \
  -f null -

cat > "$WORK_DIR/smoke.srt" <<'EOF'
1
00:00:00,000 --> 00:00:00,500
Hello FFmpeg Subtitles
EOF
"$FFMPEG" -hide_banner -v error -y -f lavfi -i 'testsrc2=duration=0.5:size=320x240:rate=10' \
  -vf "subtitles=${WORK_DIR}/smoke.srt:fontsdir=$(dirname "$FONT_FILE")" \
  -f null -

if [[ "$OS" == Darwin ]]; then
  "$FFMPEG" -hide_banner -v error -y -f lavfi -i 'testsrc2=duration=1:size=320x240:rate=30' \
    -c:v h264_videotoolbox -b:v 500k "$WORK_DIR/videotoolbox.mp4"
  "$FFPROBE" -v error -select_streams v:0 -show_entries stream=codec_name \
    -of default=noprint_wrappers=1:nokey=1 "$WORK_DIR/videotoolbox.mp4" | grep -qx h264
fi

"$FFMPEG" -hide_banner -v error -y -f lavfi \
  -i 'sine=frequency=440:sample_rate=48000:duration=1' -ac 2 \
  -c:a libopus "$WORK_DIR/opus.ogg"
"$FFMPEG" -hide_banner -v error -y -f lavfi \
  -i 'sine=frequency=440:sample_rate=44100:duration=1' \
  -c:a libmp3lame "$WORK_DIR/mp3.mp3"
"$FFMPEG" -hide_banner -v error -y -f lavfi \
  -i 'sine=frequency=440:sample_rate=48000:duration=1' \
  -c:a libvorbis "$WORK_DIR/vorbis.ogg"
"$FFPROBE" -v error -select_streams a:0 -show_entries stream=codec_name \
  -of default=noprint_wrappers=1:nokey=1 "$WORK_DIR/opus.ogg" | grep -qx opus
"$FFPROBE" -v error -select_streams a:0 -show_entries stream=codec_name \
  -of default=noprint_wrappers=1:nokey=1 "$WORK_DIR/mp3.mp3" | grep -qx mp3
"$FFPROBE" -v error -select_streams a:0 -show_entries stream=codec_name \
  -of default=noprint_wrappers=1:nokey=1 "$WORK_DIR/vorbis.ogg" | grep -qx vorbis

printf 'Smoke tests passed for %s\n' "$ARCHIVE"

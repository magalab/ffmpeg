#!/bin/bash
set -euo pipefail

fail() { printf 'error: %s\n' "$*" >&2; exit 1; }

[[ "$(uname -s)" == Linux ]] || fail "This build must run on Linux."
[[ -n "$(compgen -G '/lib/ld-musl-*.so.1' || true)" ]] \
  || (ldd --version 2>&1 || true) | grep -qi musl \
  || fail "This build must run on a musl-based Linux environment (such as Alpine Linux)."

MACHINE="$(uname -m)"
case "$MACHINE" in
  x86_64)
    ARCH="amd64"
    FFMPEG_ARCH="x86_64"
    ;;
  aarch64)
    ARCH="arm64"
    FFMPEG_ARCH="aarch64"
    ;;
  *)
    fail "Unsupported Linux architecture: $MACHINE (expected x86_64 or aarch64)."
    ;;
esac

: "${FFMPEG_VERSION:?Set FFMPEG_VERSION to an exact official release version (for example 9.1).}"
: "${FFMPEG_SHA256:?Set FFMPEG_SHA256 to the reviewed SHA-256 of the official source archive.}"
[[ "$FFMPEG_VERSION" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]] || fail "Invalid FFmpeg version: $FFMPEG_VERSION"
[[ "$FFMPEG_SHA256" =~ ^[[:xdigit:]]{64}$ ]] || fail "FFMPEG_SHA256 must contain exactly 64 hexadecimal characters."
FFMPEG_SHA256="$(printf '%s' "$FFMPEG_SHA256" | tr '[:upper:]' '[:lower:]')"

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_ROOT="${BUILD_ROOT:-$(mktemp -d "${TMPDIR:-/tmp}/ffmpeg-build.XXXXXX")}"
DEPS_PREFIX="${DEPS_PREFIX:-$BUILD_ROOT/deps}"
SOURCE_ARCHIVE="${FFMPEG_SOURCE_ARCHIVE:-$BUILD_ROOT/ffmpeg-$FFMPEG_VERSION.tar.xz}"
SOURCE_URL="https://ffmpeg.org/releases/ffmpeg-$FFMPEG_VERSION.tar.xz"
SOURCE_SIGNATURE="${FFMPEG_SOURCE_SIGNATURE:-$SOURCE_ARCHIVE.asc}"
SOURCE_SIGNATURE_URL="$SOURCE_URL.asc"

X264_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/x264-version.txt")"
X264_COMMIT="$(tr -d '[:space:]' < "$ROOT_DIR/versions/x264-commit.txt")"
X264_REPOSITORY="https://code.videolan.org/videolan/x264.git"
X264_SOURCE_DIR="${X264_SOURCE_DIR:-$BUILD_ROOT/x264-$X264_VERSION}"
LAME_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/lame-version.txt")"
LAME_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/lame-sha256.txt")"
LAME_URL="https://downloads.sourceforge.net/project/lame/lame/$LAME_VERSION/lame-$LAME_VERSION.tar.gz"
LAME_ARCHIVE="${LAME_SOURCE_ARCHIVE:-$BUILD_ROOT/lame-$LAME_VERSION.tar.gz}"
OPUS_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/opus-version.txt")"
OPUS_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/opus-sha256.txt")"
OPUS_URL="https://ftp.osuosl.org/pub/xiph/releases/opus/opus-$OPUS_VERSION.tar.gz"
OPUS_ARCHIVE="${OPUS_SOURCE_ARCHIVE:-$BUILD_ROOT/opus-$OPUS_VERSION.tar.gz}"
X265_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/x265-version.txt")"
X265_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/x265-sha256.txt")"
X265_URL="https://github.com/Multicorewareinc/x265/releases/download/$X265_VERSION/x265_$X265_VERSION.tar.gz"
X265_ARCHIVE="${X265_SOURCE_ARCHIVE:-$BUILD_ROOT/x265-$X265_VERSION.tar.gz}"
LIBVPX_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/libvpx-version.txt")"
LIBVPX_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/libvpx-sha256.txt")"
LIBVPX_URL="https://github.com/webmproject/libvpx/archive/refs/tags/v$LIBVPX_VERSION.tar.gz"
LIBVPX_ARCHIVE="${LIBVPX_SOURCE_ARCHIVE:-$BUILD_ROOT/libvpx-$LIBVPX_VERSION.tar.gz}"
LIBOGG_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/libogg-version.txt")"
LIBOGG_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/libogg-sha256.txt")"
LIBOGG_URL="https://ftp.osuosl.org/pub/xiph/releases/ogg/libogg-$LIBOGG_VERSION.tar.gz"
LIBOGG_ARCHIVE="${LIBOGG_SOURCE_ARCHIVE:-$BUILD_ROOT/libogg-$LIBOGG_VERSION.tar.gz}"
LIBVORBIS_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/libvorbis-version.txt")"
LIBVORBIS_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/libvorbis-sha256.txt")"
LIBVORBIS_URL="https://downloads.xiph.org/releases/vorbis/libvorbis-$LIBVORBIS_VERSION.tar.xz"
LIBVORBIS_ARCHIVE="${LIBVORBIS_SOURCE_ARCHIVE:-$BUILD_ROOT/libvorbis-$LIBVORBIS_VERSION.tar.xz}"
SVT_AV1_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/svt-av1-version.txt")"
SVT_AV1_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/svt-av1-sha256.txt")"
SVT_AV1_URL="https://gitlab.com/AOMediaCodec/SVT-AV1/-/archive/v$SVT_AV1_VERSION/SVT-AV1-v$SVT_AV1_VERSION.tar.bz2"
SVT_AV1_ARCHIVE="${SVT_AV1_SOURCE_ARCHIVE:-$BUILD_ROOT/SVT-AV1-v$SVT_AV1_VERSION.tar.bz2}"
LIBWEBP_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/libwebp-version.txt")"
LIBWEBP_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/libwebp-sha256.txt")"
LIBWEBP_URL="https://storage.googleapis.com/downloads.webmproject.org/releases/webp/libwebp-$LIBWEBP_VERSION.tar.gz"
LIBWEBP_ARCHIVE="${LIBWEBP_SOURCE_ARCHIVE:-$BUILD_ROOT/libwebp-$LIBWEBP_VERSION.tar.gz}"
FREETYPE_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/freetype-version.txt")"
FREETYPE_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/freetype-sha256.txt")"
FREETYPE_URL="https://download.savannah.gnu.org/releases/freetype/freetype-$FREETYPE_VERSION.tar.xz"
FREETYPE_ARCHIVE="${FREETYPE_SOURCE_ARCHIVE:-$BUILD_ROOT/freetype-$FREETYPE_VERSION.tar.xz}"
FRIBIDI_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/fribidi-version.txt")"
FRIBIDI_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/fribidi-sha256.txt")"
FRIBIDI_URL="https://github.com/fribidi/fribidi/releases/download/v$FRIBIDI_VERSION/fribidi-$FRIBIDI_VERSION.tar.xz"
FRIBIDI_ARCHIVE="${FRIBIDI_SOURCE_ARCHIVE:-$BUILD_ROOT/fribidi-$FRIBIDI_VERSION.tar.xz}"
HARFBUZZ_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/harfbuzz-version.txt")"
HARFBUZZ_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/harfbuzz-sha256.txt")"
HARFBUZZ_URL="https://github.com/harfbuzz/harfbuzz/releases/download/$HARFBUZZ_VERSION/harfbuzz-$HARFBUZZ_VERSION.tar.xz"
HARFBUZZ_ARCHIVE="${HARFBUZZ_SOURCE_ARCHIVE:-$BUILD_ROOT/harfbuzz-$HARFBUZZ_VERSION.tar.xz}"
EXPAT_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/expat-version.txt")"
EXPAT_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/expat-sha256.txt")"
EXPAT_TAG="R_$(printf '%s' "$EXPAT_VERSION" | tr '.' '_')"
EXPAT_URL="https://github.com/libexpat/libexpat/releases/download/$EXPAT_TAG/expat-$EXPAT_VERSION.tar.xz"
EXPAT_ARCHIVE="${EXPAT_SOURCE_ARCHIVE:-$BUILD_ROOT/expat-$EXPAT_VERSION.tar.xz}"
FONTCONFIG_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/fontconfig-version.txt")"
FONTCONFIG_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/fontconfig-sha256.txt")"
FONTCONFIG_URL="https://www.freedesktop.org/software/fontconfig/release/fontconfig-$FONTCONFIG_VERSION.tar.xz"
FONTCONFIG_ARCHIVE="${FONTCONFIG_SOURCE_ARCHIVE:-$BUILD_ROOT/fontconfig-$FONTCONFIG_VERSION.tar.xz}"
LIBASS_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/versions/libass-version.txt")"
LIBASS_SHA256="$(tr -d '[:space:]' < "$ROOT_DIR/versions/libass-sha256.txt")"
LIBASS_URL="https://github.com/libass/libass/releases/download/$LIBASS_VERSION/libass-$LIBASS_VERSION.tar.xz"
LIBASS_ARCHIVE="${LIBASS_SOURCE_ARCHIVE:-$BUILD_ROOT/libass-$LIBASS_VERSION.tar.xz}"

JOBS="${JOBS:-$(nproc)}"
INCLUDE_SOURCES="${INCLUDE_SOURCES:-1}"
INSTALL_ROOT="$BUILD_ROOT/stage"
PACKAGE_ROOT="$BUILD_ROOT/package"

mkdir -p "$BUILD_ROOT" "$DEPS_PREFIX" "$INSTALL_ROOT" "$PACKAGE_ROOT" "$ROOT_DIR/dist"

verify_source_archive() {
  local source_archive="$1"
  local source_url="$2"
  local source_sha="$3"
  if [[ ! -f "$source_archive" ]]; then
    curl --fail --location --retry 3 --output "$source_archive" "$source_url"
  fi
  printf '%s  %s\n' "$source_sha" "$source_archive" | sha256sum -c - >/dev/null \
    || fail "Source archive SHA-256 mismatch: $source_archive"
}

printf 'Downloading FFmpeg %s from the official release host\n' "$FFMPEG_VERSION"
if [[ ! -f "$SOURCE_ARCHIVE" ]]; then
  curl --fail --location --retry 3 --output "$SOURCE_ARCHIVE" "$SOURCE_URL"
fi
if [[ ! -f "$SOURCE_SIGNATURE" ]]; then
  curl --fail --location --retry 3 --output "$SOURCE_SIGNATURE" "$SOURCE_SIGNATURE_URL"
fi
printf '%s  %s\n' "$FFMPEG_SHA256" "$SOURCE_ARCHIVE" | sha256sum -c - >/dev/null \
  || fail "FFmpeg source archive SHA-256 mismatch."

tar -xJf "$SOURCE_ARCHIVE" -C "$BUILD_ROOT"
SOURCE_DIR="$BUILD_ROOT/ffmpeg-$FFMPEG_VERSION"
[[ -f "$SOURCE_DIR/configure" ]] || fail "Expected FFmpeg source directory was not found."

export CFLAGS="${CFLAGS:-} -O2"
export CXXFLAGS="${CXXFLAGS:-} -O2"
export PKG_CONFIG_PATH="$DEPS_PREFIX/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"

NEED_DEPS_BUILD=1
if [[ -f "$DEPS_PREFIX/.deps-complete" ]]; then
  printf 'Reusing cached static dependencies in %s\n' "$DEPS_PREFIX"
  NEED_DEPS_BUILD=0
fi

X264_SOURCE_ARCHIVE="$BUILD_ROOT/x264-$X264_VERSION-$X264_COMMIT.tar.gz"
prepare_x264_source() {
  if [[ ! -d "$X264_SOURCE_DIR/.git" ]]; then
    [[ ! -e "$X264_SOURCE_DIR" ]] || fail "X264_SOURCE_DIR exists but is not a Git checkout: $X264_SOURCE_DIR"
    git init "$X264_SOURCE_DIR"
    git -C "$X264_SOURCE_DIR" remote add origin "$X264_REPOSITORY"
    git -C "$X264_SOURCE_DIR" fetch --depth 1 origin "$X264_COMMIT"
    git -C "$X264_SOURCE_DIR" checkout --detach FETCH_HEAD
  fi
  ACTUAL_X264_COMMIT="$(git -C "$X264_SOURCE_DIR" rev-parse HEAD)"
  [[ "$ACTUAL_X264_COMMIT" == "$X264_COMMIT" ]] \
    || fail "x264 checkout is at $ACTUAL_X264_COMMIT, expected pinned commit $X264_COMMIT."
  if [[ ! -f "$X264_SOURCE_ARCHIVE" ]]; then
    git -C "$X264_SOURCE_DIR" archive --format=tar --prefix="x264-$X264_VERSION/" "$X264_COMMIT" \
      | gzip -n > "$X264_SOURCE_ARCHIVE"
  fi
}

if [[ "$NEED_DEPS_BUILD" == "1" ]]; then
  mkdir -p "$DEPS_PREFIX/share/licenses"
  prepare_x264_source

  cd "$X264_SOURCE_DIR"
  ./configure \
    --prefix="$DEPS_PREFIX" \
    --enable-static \
    --enable-pic \
    --disable-cli \
    --disable-opencl \
    --bit-depth=all \
    2>&1 | tee "$BUILD_ROOT/x264-configure.log"
  make -j"$JOBS" 2>&1 | tee "$BUILD_ROOT/x264-build.log"
  make install-lib-static 2>&1 | tee "$BUILD_ROOT/x264-install.log"
  cp "$X264_SOURCE_DIR/COPYING" "$DEPS_PREFIX/share/licenses/x264-COPYING"

  verify_source_archive "$LAME_ARCHIVE" "$LAME_URL" "$LAME_SHA256"
  verify_source_archive "$OPUS_ARCHIVE" "$OPUS_URL" "$OPUS_SHA256"
  verify_source_archive "$X265_ARCHIVE" "$X265_URL" "$X265_SHA256"
  verify_source_archive "$LIBVPX_ARCHIVE" "$LIBVPX_URL" "$LIBVPX_SHA256"
  verify_source_archive "$LIBOGG_ARCHIVE" "$LIBOGG_URL" "$LIBOGG_SHA256"
  verify_source_archive "$LIBVORBIS_ARCHIVE" "$LIBVORBIS_URL" "$LIBVORBIS_SHA256"
  verify_source_archive "$SVT_AV1_ARCHIVE" "$SVT_AV1_URL" "$SVT_AV1_SHA256"
  verify_source_archive "$LIBWEBP_ARCHIVE" "$LIBWEBP_URL" "$LIBWEBP_SHA256"
  verify_source_archive "$FREETYPE_ARCHIVE" "$FREETYPE_URL" "$FREETYPE_SHA256"
  verify_source_archive "$FRIBIDI_ARCHIVE" "$FRIBIDI_URL" "$FRIBIDI_SHA256"
  verify_source_archive "$HARFBUZZ_ARCHIVE" "$HARFBUZZ_URL" "$HARFBUZZ_SHA256"
  verify_source_archive "$EXPAT_ARCHIVE" "$EXPAT_URL" "$EXPAT_SHA256"
  verify_source_archive "$FONTCONFIG_ARCHIVE" "$FONTCONFIG_URL" "$FONTCONFIG_SHA256"
  verify_source_archive "$LIBASS_ARCHIVE" "$LIBASS_URL" "$LIBASS_SHA256"

  tar -xzf "$LAME_ARCHIVE" -C "$BUILD_ROOT"
  LAME_SOURCE_DIR="$BUILD_ROOT/lame-$LAME_VERSION"
  cd "$LAME_SOURCE_DIR"
  ./configure \
    --prefix="$DEPS_PREFIX" \
    --enable-static --disable-shared \
    --disable-frontend --disable-decoder --with-pic \
    2>&1 | tee "$BUILD_ROOT/lame-configure.log"
  make -j"$JOBS" 2>&1 | tee "$BUILD_ROOT/lame-build.log"
  make install 2>&1 | tee "$BUILD_ROOT/lame-install.log"
  cp "$LAME_SOURCE_DIR/COPYING" "$DEPS_PREFIX/share/licenses/lame-COPYING"

  tar -xzf "$OPUS_ARCHIVE" -C "$BUILD_ROOT"
  OPUS_SOURCE_DIR="$BUILD_ROOT/opus-$OPUS_VERSION"
  cd "$OPUS_SOURCE_DIR"
  ./configure \
    --prefix="$DEPS_PREFIX" \
    --enable-static --disable-shared --with-pic \
    --disable-doc --disable-extra-programs \
    2>&1 | tee "$BUILD_ROOT/opus-configure.log"
  make -j"$JOBS" 2>&1 | tee "$BUILD_ROOT/opus-build.log"
  make install 2>&1 | tee "$BUILD_ROOT/opus-install.log"
  cp "$OPUS_SOURCE_DIR/COPYING" "$DEPS_PREFIX/share/licenses/opus-COPYING"

  tar -xzf "$LIBOGG_ARCHIVE" -C "$BUILD_ROOT"
  LIBOGG_SOURCE_DIR="$BUILD_ROOT/libogg-$LIBOGG_VERSION"
  cd "$LIBOGG_SOURCE_DIR"
  ./configure --prefix="$DEPS_PREFIX" --enable-static --disable-shared --with-pic \
    2>&1 | tee "$BUILD_ROOT/libogg-configure.log"
  make -j"$JOBS" 2>&1 | tee "$BUILD_ROOT/libogg-build.log"
  make install 2>&1 | tee "$BUILD_ROOT/libogg-install.log"
  cp "$LIBOGG_SOURCE_DIR/COPYING" "$DEPS_PREFIX/share/licenses/libogg-COPYING"

  tar -xJf "$LIBVORBIS_ARCHIVE" -C "$BUILD_ROOT"
  LIBVORBIS_SOURCE_DIR="$BUILD_ROOT/libvorbis-$LIBVORBIS_VERSION"
  cd "$LIBVORBIS_SOURCE_DIR"
  ./configure --prefix="$DEPS_PREFIX" --enable-static --disable-shared --with-pic \
    2>&1 | tee "$BUILD_ROOT/libvorbis-configure.log"
  make -j"$JOBS" 2>&1 | tee "$BUILD_ROOT/libvorbis-build.log"
  make install 2>&1 | tee "$BUILD_ROOT/libvorbis-install.log"
  cp "$LIBVORBIS_SOURCE_DIR/COPYING" "$DEPS_PREFIX/share/licenses/libvorbis-COPYING"

  tar -xzf "$LIBVPX_ARCHIVE" -C "$BUILD_ROOT"
  LIBVPX_SOURCE_DIR="$BUILD_ROOT/libvpx-$LIBVPX_VERSION"
  cd "$LIBVPX_SOURCE_DIR"
  ./configure \
    --prefix="$DEPS_PREFIX" \
    --enable-static --disable-shared --enable-pic \
    --enable-vp8 --enable-vp9 --enable-vp9-highbitdepth \
    --disable-examples --disable-tools --disable-docs --disable-unit-tests \
    2>&1 | tee "$BUILD_ROOT/libvpx-configure.log"
  make -j"$JOBS" 2>&1 | tee "$BUILD_ROOT/libvpx-build.log"
  make install 2>&1 | tee "$BUILD_ROOT/libvpx-install.log"
  cp "$LIBVPX_SOURCE_DIR/LICENSE" "$DEPS_PREFIX/share/licenses/libvpx-LICENSE"

  tar -xzf "$X265_ARCHIVE" -C "$BUILD_ROOT"
  X265_SOURCE_DIR="$BUILD_ROOT/x265_$X265_VERSION/source"
  X265_BUILD_DIR="$BUILD_ROOT/x265-build"
  mkdir -p "$X265_BUILD_DIR/8bit"
  cmake -S "$X265_SOURCE_DIR" -B "$X265_BUILD_DIR/10bit" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DHIGH_BIT_DEPTH=ON -DEXPORT_C_API=OFF -DENABLE_SHARED=OFF -DENABLE_CLI=OFF \
    -DENABLE_PIC=ON -DENABLE_HDR10_PLUS=ON \
    2>&1 | tee "$BUILD_ROOT/x265-10bit-configure.log"
  cmake --build "$X265_BUILD_DIR/10bit" --parallel "$JOBS" \
    2>&1 | tee "$BUILD_ROOT/x265-10bit-build.log"
  mv "$X265_BUILD_DIR/10bit/libx265.a" "$X265_BUILD_DIR/8bit/libx265_main10.a"
  cmake -S "$X265_SOURCE_DIR" -B "$X265_BUILD_DIR/12bit" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DMAIN12=ON -DHIGH_BIT_DEPTH=ON -DEXPORT_C_API=OFF \
    -DENABLE_SHARED=OFF -DENABLE_CLI=OFF -DENABLE_PIC=ON \
    2>&1 | tee "$BUILD_ROOT/x265-12bit-configure.log"
  cmake --build "$X265_BUILD_DIR/12bit" --parallel "$JOBS" \
    2>&1 | tee "$BUILD_ROOT/x265-12bit-build.log"
  mv "$X265_BUILD_DIR/12bit/libx265.a" "$X265_BUILD_DIR/8bit/libx265_main12.a"
  cmake -S "$X265_SOURCE_DIR" -B "$X265_BUILD_DIR/8bit" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$DEPS_PREFIX" \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DLINKED_10BIT=ON -DLINKED_12BIT=ON \
    '-DEXTRA_LINK_FLAGS=-L.' '-DEXTRA_LIB=x265_main10.a;x265_main12.a' \
    -DENABLE_SHARED=OFF -DENABLE_CLI=OFF -DENABLE_PIC=ON -DENABLE_HDR10_PLUS=ON \
    2>&1 | tee "$BUILD_ROOT/x265-configure.log"
  cmake --build "$X265_BUILD_DIR/8bit" --parallel "$JOBS" \
    2>&1 | tee "$BUILD_ROOT/x265-build.log"
  mv "$X265_BUILD_DIR/8bit/libx265.a" "$X265_BUILD_DIR/8bit/libx265_main.a"
  ar -M <<EOF
CREATE $X265_BUILD_DIR/8bit/libx265.a
ADDLIB $X265_BUILD_DIR/8bit/libx265_main.a
ADDLIB $X265_BUILD_DIR/8bit/libx265_main10.a
ADDLIB $X265_BUILD_DIR/8bit/libx265_main12.a
SAVE
END
EOF
  ranlib "$X265_BUILD_DIR/8bit/libx265.a"
  cmake --install "$X265_BUILD_DIR/8bit" 2>&1 | tee "$BUILD_ROOT/x265-install.log"
  # Fully static musl linking does not use libgcc_s.so; strip -lgcc_s from x265.pc if present.
  sed -i 's/ -lgcc_s//g' "$DEPS_PREFIX/lib/pkgconfig/x265.pc"
  cp "$BUILD_ROOT/x265_$X265_VERSION/COPYING" "$DEPS_PREFIX/share/licenses/x265-COPYING"

  tar -xjf "$SVT_AV1_ARCHIVE" -C "$BUILD_ROOT"
  SVT_AV1_SOURCE_DIR="$BUILD_ROOT/SVT-AV1-v$SVT_AV1_VERSION"
  SVT_AV1_BUILD_DIR="$BUILD_ROOT/svt-av1-build"
  cmake -S "$SVT_AV1_SOURCE_DIR" -B "$SVT_AV1_BUILD_DIR" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$DEPS_PREFIX" \
    -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DBUILD_SHARED_LIBS=OFF -DBUILD_TESTING=OFF -DBUILD_APPS=OFF \
    2>&1 | tee "$BUILD_ROOT/svt-av1-configure.log"
  cmake --build "$SVT_AV1_BUILD_DIR" --parallel "$JOBS" \
    2>&1 | tee "$BUILD_ROOT/svt-av1-build.log"
  cmake --install "$SVT_AV1_BUILD_DIR" 2>&1 | tee "$BUILD_ROOT/svt-av1-install.log"
  cp "$SVT_AV1_SOURCE_DIR/LICENSE.md" "$DEPS_PREFIX/share/licenses/svt-av1-LICENSE.md"
  cp "$SVT_AV1_SOURCE_DIR/PATENTS.md" "$DEPS_PREFIX/share/licenses/svt-av1-PATENTS.md"

  tar -xzf "$LIBWEBP_ARCHIVE" -C "$BUILD_ROOT"
  LIBWEBP_SOURCE_DIR="$BUILD_ROOT/libwebp-$LIBWEBP_VERSION"
  cd "$LIBWEBP_SOURCE_DIR"
  ./configure \
    --prefix="$DEPS_PREFIX" \
    --enable-static --disable-shared --with-pic \
    --enable-libwebpmux --enable-libwebpdemux \
    --disable-gl --disable-sdl --disable-png --disable-jpeg --disable-tiff --disable-gif --disable-wic \
    2>&1 | tee "$BUILD_ROOT/libwebp-configure.log"
  make -j"$JOBS" 2>&1 | tee "$BUILD_ROOT/libwebp-build.log"
  make install 2>&1 | tee "$BUILD_ROOT/libwebp-install.log"
  cp "$LIBWEBP_SOURCE_DIR/COPYING" "$DEPS_PREFIX/share/licenses/libwebp-COPYING"

  tar -xJf "$FREETYPE_ARCHIVE" -C "$BUILD_ROOT"
  FREETYPE_SOURCE_DIR="$BUILD_ROOT/freetype-$FREETYPE_VERSION"
  cd "$FREETYPE_SOURCE_DIR"
  ./configure \
    --prefix="$DEPS_PREFIX" \
    --enable-static --disable-shared --with-pic \
    --with-zlib=yes --with-bzip2=yes \
    --with-png=no --with-harfbuzz=no --with-brotli=no \
    2>&1 | tee "$BUILD_ROOT/freetype-configure.log"
  make -j"$JOBS" 2>&1 | tee "$BUILD_ROOT/freetype-build.log"
  make install 2>&1 | tee "$BUILD_ROOT/freetype-install.log"
  cp "$FREETYPE_SOURCE_DIR/docs/FTL.TXT" "$DEPS_PREFIX/share/licenses/freetype-FTL.TXT"

  tar -xJf "$FRIBIDI_ARCHIVE" -C "$BUILD_ROOT"
  FRIBIDI_SOURCE_DIR="$BUILD_ROOT/fribidi-$FRIBIDI_VERSION"
  cd "$FRIBIDI_SOURCE_DIR"
  ./configure \
    --prefix="$DEPS_PREFIX" \
    --enable-static --disable-shared --with-pic \
    --disable-docs --disable-debug \
    2>&1 | tee "$BUILD_ROOT/fribidi-configure.log"
  make -j"$JOBS" SUBDIRS="gen.tab lib" 2>&1 | tee "$BUILD_ROOT/fribidi-build.log"
  make install SUBDIRS="gen.tab lib" 2>&1 | tee "$BUILD_ROOT/fribidi-install.log"
  cp "$FRIBIDI_SOURCE_DIR/COPYING" "$DEPS_PREFIX/share/licenses/fribidi-COPYING"

  tar -xJf "$HARFBUZZ_ARCHIVE" -C "$BUILD_ROOT"
  HARFBUZZ_SOURCE_DIR="$BUILD_ROOT/harfbuzz-$HARFBUZZ_VERSION"
  HARFBUZZ_BUILD_DIR="$BUILD_ROOT/harfbuzz-build"
  cmake -S "$HARFBUZZ_SOURCE_DIR" -B "$HARFBUZZ_BUILD_DIR" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$DEPS_PREFIX" \
    -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_PREFIX_PATH="$DEPS_PREFIX" \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DBUILD_SHARED_LIBS=OFF \
    -DHB_HAVE_FREETYPE=ON \
    -DHB_HAVE_GLIB=OFF -DHB_HAVE_GOBJECT=OFF -DHB_HAVE_ICU=OFF \
    -DHB_HAVE_GRAPHITE2=OFF -DHB_HAVE_CAIRO=OFF \
    -DHB_BUILD_UTILS=OFF -DHB_BUILD_SUBSET=OFF -DHB_BUILD_TESTS=OFF \
    2>&1 | tee "$BUILD_ROOT/harfbuzz-configure.log"
  cmake --build "$HARFBUZZ_BUILD_DIR" --parallel "$JOBS" \
    2>&1 | tee "$BUILD_ROOT/harfbuzz-build.log"
  cmake --install "$HARFBUZZ_BUILD_DIR" 2>&1 | tee "$BUILD_ROOT/harfbuzz-install.log"
  cp "$HARFBUZZ_SOURCE_DIR/COPYING" "$DEPS_PREFIX/share/licenses/harfbuzz-COPYING"

  tar -xJf "$EXPAT_ARCHIVE" -C "$BUILD_ROOT"
  EXPAT_SOURCE_DIR="$BUILD_ROOT/expat-$EXPAT_VERSION"
  cd "$EXPAT_SOURCE_DIR"
  ./configure \
    --prefix="$DEPS_PREFIX" \
    --enable-static --disable-shared --with-pic \
    --without-docbook --without-examples --without-tests --without-xmlwf \
    2>&1 | tee "$BUILD_ROOT/expat-configure.log"
  make -j"$JOBS" 2>&1 | tee "$BUILD_ROOT/expat-build.log"
  make install 2>&1 | tee "$BUILD_ROOT/expat-install.log"
  cp "$EXPAT_SOURCE_DIR/COPYING" "$DEPS_PREFIX/share/licenses/expat-COPYING"

  tar -xJf "$FONTCONFIG_ARCHIVE" -C "$BUILD_ROOT"
  FONTCONFIG_SOURCE_DIR="$BUILD_ROOT/fontconfig-$FONTCONFIG_VERSION"
  cd "$FONTCONFIG_SOURCE_DIR"
  ./configure \
    --prefix="$DEPS_PREFIX" \
    --enable-static --disable-shared --with-pic \
    --enable-libxml2=no --disable-docs --disable-nls \
    --sysconfdir=/etc --localstatedir=/var \
    2>&1 | tee "$BUILD_ROOT/fontconfig-configure.log"
  make -j"$JOBS" 2>&1 | tee "$BUILD_ROOT/fontconfig-build.log"
  make install 2>&1 | tee "$BUILD_ROOT/fontconfig-install.log"
  cp "$FONTCONFIG_SOURCE_DIR/COPYING" "$DEPS_PREFIX/share/licenses/fontconfig-COPYING"

  tar -xJf "$LIBASS_ARCHIVE" -C "$BUILD_ROOT"
  LIBASS_SOURCE_DIR="$BUILD_ROOT/libass-$LIBASS_VERSION"
  cd "$LIBASS_SOURCE_DIR"
  ./configure \
    --prefix="$DEPS_PREFIX" \
    --enable-static --disable-shared --with-pic \
    --enable-fontconfig --disable-libunibreak \
    2>&1 | tee "$BUILD_ROOT/libass-configure.log"
  make -j"$JOBS" 2>&1 | tee "$BUILD_ROOT/libass-build.log"
  make install 2>&1 | tee "$BUILD_ROOT/libass-install.log"
  cp "$LIBASS_SOURCE_DIR/COPYING" "$DEPS_PREFIX/share/licenses/libass-COPYING"

  touch "$DEPS_PREFIX/.deps-complete"
fi

pkg-config --exists x264 lame opus ogg vorbis vorbisenc vpx x265 SvtAv1Enc libwebp libwebpmux freetype2 fribidi harfbuzz expat fontconfig libass \
  || fail "FFmpeg cannot find all pinned static libraries through pkg-config."
for archive in libx264.a libmp3lame.a libopus.a libogg.a libvorbis.a libvpx.a libx265.a libSvtAv1Enc.a libwebp.a libwebpmux.a libfreetype.a libfribidi.a libharfbuzz.a libexpat.a libfontconfig.a libass.a; do
  [[ -f "$DEPS_PREFIX/lib/$archive" ]] || fail "Expected static dependency archive is missing: $archive"
done

cd "$SOURCE_DIR"
./configure \
  --prefix="$INSTALL_ROOT" \
  --arch="$FFMPEG_ARCH" \
  --enable-static \
  --disable-shared \
  --disable-autodetect \
  --enable-gpl \
  --disable-version3 \
  --disable-nonfree \
  --enable-libx264 \
  --enable-libmp3lame \
  --enable-libopus \
  --enable-libx265 \
  --enable-libvpx \
  --enable-libvorbis \
  --enable-libsvtav1 \
  --enable-libwebp \
  --enable-libfreetype \
  --enable-libfribidi \
  --enable-libharfbuzz \
  --enable-fontconfig \
  --enable-libass \
  --enable-zlib \
  --enable-bzlib \
  --disable-ffplay \
  --disable-doc \
  --disable-debug \
  --pkg-config-flags=--static \
  --extra-cflags="-I$DEPS_PREFIX/include" \
  --extra-ldflags="-L$DEPS_PREFIX/lib -static -Wl,-z,stack-size=8388608" \
  --extra-libs="-lstdc++ -lpthread -lm" \
  2>&1 | tee "$BUILD_ROOT/configure.log"

make -j"$JOBS" 2>&1 | tee "$BUILD_ROOT/build.log"
make install 2>&1 | tee "$BUILD_ROOT/install.log"

for binary in ffmpeg ffprobe; do
  [[ -x "$INSTALL_ROOT/bin/$binary" ]] || fail "Build did not produce $binary."
done

mkdir -p "$PACKAGE_ROOT/bin" "$PACKAGE_ROOT/share/ffmpeg-build"
install -m 755 "$INSTALL_ROOT/bin/ffmpeg" "$PACKAGE_ROOT/bin/ffmpeg"
install -m 755 "$INSTALL_ROOT/bin/ffprobe" "$PACKAGE_ROOT/bin/ffprobe"
strip --strip-unneeded "$PACKAGE_ROOT/bin/ffmpeg" "$PACKAGE_ROOT/bin/ffprobe"

cp "$SOURCE_DIR/COPYING.LGPLv2.1" "$PACKAGE_ROOT/share/ffmpeg-build/" \
  || fail "FFmpeg LGPL license text is missing from the source archive."
cp "$SOURCE_DIR/COPYING.GPLv2" "$PACKAGE_ROOT/share/ffmpeg-build/" \
  || fail "FFmpeg GPL license text is missing from the source archive."
cp "$DEPS_PREFIX/share/licenses/"* "$PACKAGE_ROOT/share/ffmpeg-build/"
cp "$ROOT_DIR/README.md" "$PACKAGE_ROOT/share/ffmpeg-build/README.md"
cp "$ROOT_DIR/scripts/build-ffmpeg-linux-musl.sh" "$PACKAGE_ROOT/share/ffmpeg-build/build-script.sh"
"$PACKAGE_ROOT/bin/ffmpeg" -version > "$PACKAGE_ROOT/share/ffmpeg-build/ffmpeg-version.txt"
"$PACKAGE_ROOT/bin/ffprobe" -version > "$PACKAGE_ROOT/share/ffmpeg-build/ffprobe-version.txt"
"$PACKAGE_ROOT/bin/ffmpeg" -buildconf > "$PACKAGE_ROOT/share/ffmpeg-build/buildconf.txt" 2>&1

{
  printf 'ffmpeg_version=%s\n' "$FFMPEG_VERSION"
  printf 'source_url=%s\n' "$SOURCE_URL"
  printf 'source_signature_url=%s\n' "$SOURCE_SIGNATURE_URL"
  printf 'source_sha256=%s\n' "$FFMPEG_SHA256"
  printf 'os=linux\n'
  printf 'libc=musl\n'
  printf 'linking=static\n'
  printf 'architecture=%s\n' "$ARCH"
  printf 'license=GPL-2.0-or-later\n'
  printf 'x264_version=%s\n' "$X264_VERSION"
  printf 'x264_commit=%s\n' "$X264_COMMIT"
  printf 'lame_version=%s\n' "$LAME_VERSION"
  printf 'opus_version=%s\n' "$OPUS_VERSION"
  printf 'x265_version=%s\n' "$X265_VERSION"
  printf 'libvpx_version=%s\n' "$LIBVPX_VERSION"
  printf 'libogg_version=%s\n' "$LIBOGG_VERSION"
  printf 'libvorbis_version=%s\n' "$LIBVORBIS_VERSION"
  printf 'svt_av1_version=%s\n' "$SVT_AV1_VERSION"
  printf 'libwebp_version=%s\n' "$LIBWEBP_VERSION"
  printf 'freetype_version=%s\n' "$FREETYPE_VERSION"
  printf 'fribidi_version=%s\n' "$FRIBIDI_VERSION"
  printf 'harfbuzz_version=%s\n' "$HARFBUZZ_VERSION"
  printf 'expat_version=%s\n' "$EXPAT_VERSION"
  printf 'fontconfig_version=%s\n' "$FONTCONFIG_VERSION"
  printf 'libass_version=%s\n' "$LIBASS_VERSION"
  printf 'alpine_version=%s\n' "$(cat /etc/alpine-release 2>/dev/null || printf 'unknown')"
  printf 'gcc=%s\n' "$(gcc --version | head -n 1)"
} > "$PACKAGE_ROOT/share/ffmpeg-build/build-metadata.txt"

PACKAGE_NAME="ffmpeg-$FFMPEG_VERSION-linux-$ARCH"
if [[ "$INCLUDE_SOURCES" == "1" ]]; then
  prepare_x264_source
  verify_source_archive "$LAME_ARCHIVE" "$LAME_URL" "$LAME_SHA256"
  verify_source_archive "$OPUS_ARCHIVE" "$OPUS_URL" "$OPUS_SHA256"
  verify_source_archive "$X265_ARCHIVE" "$X265_URL" "$X265_SHA256"
  verify_source_archive "$LIBVPX_ARCHIVE" "$LIBVPX_URL" "$LIBVPX_SHA256"
  verify_source_archive "$LIBOGG_ARCHIVE" "$LIBOGG_URL" "$LIBOGG_SHA256"
  verify_source_archive "$LIBVORBIS_ARCHIVE" "$LIBVORBIS_URL" "$LIBVORBIS_SHA256"
  verify_source_archive "$SVT_AV1_ARCHIVE" "$SVT_AV1_URL" "$SVT_AV1_SHA256"
  verify_source_archive "$LIBWEBP_ARCHIVE" "$LIBWEBP_URL" "$LIBWEBP_SHA256"
  verify_source_archive "$FREETYPE_ARCHIVE" "$FREETYPE_URL" "$FREETYPE_SHA256"
  verify_source_archive "$FRIBIDI_ARCHIVE" "$FRIBIDI_URL" "$FRIBIDI_SHA256"
  verify_source_archive "$HARFBUZZ_ARCHIVE" "$HARFBUZZ_URL" "$HARFBUZZ_SHA256"
  verify_source_archive "$EXPAT_ARCHIVE" "$EXPAT_URL" "$EXPAT_SHA256"
  verify_source_archive "$FONTCONFIG_ARCHIVE" "$FONTCONFIG_URL" "$FONTCONFIG_SHA256"
  verify_source_archive "$LIBASS_ARCHIVE" "$LIBASS_URL" "$LIBASS_SHA256"

  SOURCES_STAGE="$BUILD_ROOT/sources-bundle"
  mkdir -p "$SOURCES_STAGE"
  cp "$SOURCE_ARCHIVE" "$SOURCES_STAGE/ffmpeg-$FFMPEG_VERSION.tar.xz"
  cp "$SOURCE_SIGNATURE" "$SOURCES_STAGE/ffmpeg-$FFMPEG_VERSION.tar.xz.asc"
  cp "$X264_SOURCE_ARCHIVE" "$SOURCES_STAGE/x264-$X264_VERSION-$X264_COMMIT.tar.gz"
  cp "$LAME_ARCHIVE" "$SOURCES_STAGE/lame-$LAME_VERSION.tar.gz"
  cp "$OPUS_ARCHIVE" "$SOURCES_STAGE/opus-$OPUS_VERSION.tar.gz"
  cp "$X265_ARCHIVE" "$SOURCES_STAGE/x265-$X265_VERSION.tar.gz"
  cp "$LIBVPX_ARCHIVE" "$SOURCES_STAGE/libvpx-$LIBVPX_VERSION.tar.gz"
  cp "$LIBOGG_ARCHIVE" "$SOURCES_STAGE/libogg-$LIBOGG_VERSION.tar.gz"
  cp "$LIBVORBIS_ARCHIVE" "$SOURCES_STAGE/libvorbis-$LIBVORBIS_VERSION.tar.xz"
  cp "$SVT_AV1_ARCHIVE" "$SOURCES_STAGE/SVT-AV1-v$SVT_AV1_VERSION.tar.bz2"
  cp "$LIBWEBP_ARCHIVE" "$SOURCES_STAGE/libwebp-$LIBWEBP_VERSION.tar.gz"
  cp "$FREETYPE_ARCHIVE" "$SOURCES_STAGE/freetype-$FREETYPE_VERSION.tar.xz"
  cp "$FRIBIDI_ARCHIVE" "$SOURCES_STAGE/fribidi-$FRIBIDI_VERSION.tar.xz"
  cp "$HARFBUZZ_ARCHIVE" "$SOURCES_STAGE/harfbuzz-$HARFBUZZ_VERSION.tar.xz"
  cp "$EXPAT_ARCHIVE" "$SOURCES_STAGE/expat-$EXPAT_VERSION.tar.xz"
  cp "$FONTCONFIG_ARCHIVE" "$SOURCES_STAGE/fontconfig-$FONTCONFIG_VERSION.tar.xz"
  cp "$LIBASS_ARCHIVE" "$SOURCES_STAGE/libass-$LIBASS_VERSION.tar.xz"
  (cd "$SOURCES_STAGE" && sha256sum -- *.tar.* > SHA256SUMS.txt)
  tar -cf "$ROOT_DIR/dist/ffmpeg-$FFMPEG_VERSION-sources.tar" -C "$SOURCES_STAGE" .
  sha256sum "$ROOT_DIR/dist/ffmpeg-$FFMPEG_VERSION-sources.tar" > "$ROOT_DIR/dist/ffmpeg-$FFMPEG_VERSION-sources.tar.sha256"
fi

tar -czf "$ROOT_DIR/dist/$PACKAGE_NAME.tar.gz" -C "$PACKAGE_ROOT" .
sha256sum "$ROOT_DIR/dist/$PACKAGE_NAME.tar.gz" > "$ROOT_DIR/dist/$PACKAGE_NAME.tar.gz.sha256"
cp "$PACKAGE_ROOT/share/ffmpeg-build/build-metadata.txt" "$ROOT_DIR/dist/$PACKAGE_NAME-build-metadata.txt"
printf 'Package created: %s/dist/%s.tar.gz\n' "$ROOT_DIR" "$PACKAGE_NAME"

# FFmpeg Static Builds

Self-contained `ffmpeg` and `ffprobe` releases built from GPG-verified official sources.

## Platforms

| Platform | Linking | Hardware / System |
| --- | --- | --- |
| macOS 15+ (`arm64`) | Static deps, no Homebrew runtime paths | VideoToolbox, AudioToolbox, CoreText |
| Linux (`amd64` / `arm64`) | Fully static musl (`-static`), zero shared deps | Works across Linux distros |

## Install

### mise (macOS & Linux)

```sh
mise use -g github:magalab/ffmpeg@latest
```

### Homebrew (macOS arm64)

```sh
brew install magalab/homebrew-tap/ffmpeg
```

## Included Codecs & Filters

- **Video**: `libx264` (H.264), `libx265` (HEVC 8/10/12-bit), `libvpx` (VP8/VP9), `libsvtav1` (AV1), `libwebp` (WebP)
- **Audio**: `aac` (native), `libmp3lame` (MP3), `libopus` (Opus), `libvorbis` (Vorbis)
- **Subtitles & Text**: `libass` (`subtitles`/`ass`), `freetype` + `harfbuzz` + `fribidi` (`drawtext`)

## Local Build

Verify the official tarball first, then run the target build script:

```sh
# macOS arm64
FFMPEG_VERSION=9.1 FFMPEG_SHA256=<sha256> ./scripts/build-ffmpeg-macos-arm64.sh

# Linux amd64/arm64 (inside alpine:3.21)
docker run --rm -v "$PWD:/work" -w /work \
  -e FFMPEG_VERSION=9.1 -e FFMPEG_SHA256=<sha256> \
  alpine:3.21 sh -eu -c '
    apk add --no-cache bash build-base cmake curl git gperf perl pkgconfig \
      tar xz bzip2 gzip diffutils coreutils linux-headers \
      nasm zlib-dev zlib-static bzip2-dev bzip2-static
    ./scripts/build-ffmpeg-linux-musl.sh
  '

# Smoke test
./scripts/smoke-test.sh dist/ffmpeg-9.1-<platform>.tar.gz
```

## Releases & License

- Automated weekly check (Monday 08:17 UTC) publishes new official FFmpeg versions as `v*` GitHub Releases, updates `magalab/homebrew-tap`, and verifies both Homebrew and `mise`.
- Distributed under **GPL-2.0-or-later** (links `x264` and `x265`). Each release includes the complete source bundle (`ffmpeg-<version>-sources.tar`) and license texts.

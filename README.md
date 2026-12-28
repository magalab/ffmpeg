# FFmpeg

[![Release](https://img.shields.io/github/v/release/magalab/ffmpeg)](https://github.com/magalab/ffmpeg/releases/latest)
[![Build](https://github.com/magalab/ffmpeg/actions/workflows/build-and-release.yml/badge.svg)](https://github.com/magalab/ffmpeg/actions/workflows/build-and-release.yml)
[![License](https://img.shields.io/badge/license-GPL--2.0--or--later-blue.svg)](#license)

Self-contained static `ffmpeg` and `ffprobe` builds for **macOS 15+ (`arm64`)** and **Linux (`amd64` / `arm64`, musl static)**, built from GPG-verified official FFmpeg releases.

## Install

```sh
# mise (macOS arm64 & Linux amd64/arm64)
mise use -g github:magalab/ffmpeg@latest

# Homebrew (macOS arm64)
brew install magalab/homebrew-tap/ffmpeg
```

## Features

| Category | Included |
| --- | --- |
| **Video** | `libx264` (H.264), `libx265` (HEVC 8/10/12-bit), `libvpx` (VP8/VP9), `libsvtav1` (AV1), `libwebp` (WebP) |
| **Audio** | `aac`, `libmp3lame` (MP3), `libopus` (Opus), `libvorbis` (Vorbis) |
| **Subtitles & Text** | `libass` (`subtitles` / `ass`), `freetype` + `harfbuzz` + `fribidi` (`drawtext`) |
| **Platform** | macOS VideoToolbox / AudioToolbox / CoreText; Linux zero-dependency musl static |

## License

**GPL-2.0-or-later** (statically links `x264` and `x265`). Every release attaches the complete source bundle (`ffmpeg-<version>-sources.tar`) and license texts.

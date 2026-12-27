# FFmpeg for macOS arm64 & Linux (musl static)

Build and distribute `ffmpeg` and `ffprobe` for:
- **macOS 15+ (Apple Silicon `arm64`)** — native arm64 binaries with VideoToolbox/AudioToolbox hardware integration and no Homebrew runtime dependencies.
- **Linux (`amd64` / `arm64`)** — fully static musl binaries (built in Alpine Linux) with zero shared library dependencies, runnable across Linux distributions.

The release workflow takes an exact official FFmpeg version, verifies its official source signature, and calculates the archive SHA-256 automatically.

## Install

### mise (macOS arm64 & Linux amd64/arm64)

```sh
mise use -g 'github:magalab/ffmpeg[version_prefix=ffmpeg-v]@latest'
```

Or in `mise.toml`:

```toml
[tools."github:magalab/ffmpeg"]
version = "latest"
version_prefix = "ffmpeg-v"
```

### Homebrew (macOS arm64)

```sh
brew install magalab/homebrew-tap/ffmpeg
```

On Homebrew versions that require explicit trust for third-party taps, trust only this formula with `brew trust --formula magalab/tap/ffmpeg` before installing it. Homebrew may show the canonical tap name `magalab/tap` in its trust prompt.

## Build profile

- **Targets**:
  - `macos15-arm64`: Apple Silicon (`arm64`) only, deployment target macOS 15.0, with Apple VideoToolbox and AudioToolbox enabled.
  - `linux-amd64` / `linux-arm64`: fully static musl binaries (`-static`) with no runtime shared library dependencies.
- FFmpeg's built-in codecs and filters, plus statically linked external encoders:
  - Video: `libx264` (H.264), `libx265` (HEVC 8-/10-/12-bit), `libvpx` (VP8/VP9), `libsvtav1` (SVT-AV1).
  - Audio: `libmp3lame` (MP3), `libopus` (Opus), `libvorbis` (Vorbis), plus built-in `aac`.
- The build enables GPL because x264 and x265 are GPL-2.0-or-later. Each release includes the exact FFmpeg and all linked library sources, checksums, build script, license texts, and build metadata.
- External libraries are disabled from auto-detection. All pinned codec dependencies are built as static libraries.
- On macOS, the build removes libvorbis 1.3.7's obsolete `-force_cpusubtype_ALL` Darwin flag because current Apple linkers reject it; the applied adjustment is recorded in build metadata.

Consult `ffmpeg -encoders`, `ffmpeg -decoders`, and `ffmpeg -filters` for the exact compiled lists.

## Local build

### macOS arm64

Use an Apple Silicon Mac running natively, with Xcode Command Line Tools, CMake, `pkg-config`, `curl`, `shasum`, `tar`, `make`, and GnuPG installed. Verify the official FFmpeg release archive signature before calculating the SHA-256:

```sh
VERSION=9.1
curl -fLO "https://ffmpeg.org/releases/ffmpeg-$VERSION.tar.xz"
curl -fLO "https://ffmpeg.org/releases/ffmpeg-$VERSION.tar.xz.asc"
curl -fLo ffmpeg-devel.asc https://ffmpeg.org/ffmpeg-devel.asc
gpg --import ffmpeg-devel.asc
gpg --fingerprint FCF986EA15E6E293A5644F10B4322F04D67658D8
gpg --verify "ffmpeg-$VERSION.tar.xz.asc" "ffmpeg-$VERSION.tar.xz"
shasum -a 256 "ffmpeg-$VERSION.tar.xz"
```

Confirm the displayed key fingerprint matches the official FFmpeg release key before trusting the signature. Then build with the resulting 64-character hash:

```sh
FFMPEG_VERSION="$VERSION" \
FFMPEG_SHA256='<verified 64-character SHA-256>' \
./scripts/build-ffmpeg-macos-arm64.sh
```

### Linux amd64 / arm64 (musl static)

Run in an Alpine Linux (`alpine:3.21`) container on the target architecture:

```sh
docker run --rm -v "$PWD:/work" -w /work \
  -e FFMPEG_VERSION="$VERSION" \
  -e FFMPEG_SHA256='<verified 64-character SHA-256>' \
  alpine:3.21 sh -eu -c '
    apk add --no-cache bash build-base cmake curl git perl pkgconfig \
      tar xz bzip2 gzip diffutils coreutils linux-headers \
      nasm zlib-dev zlib-static bzip2-dev bzip2-static
    ./scripts/build-ffmpeg-linux-musl.sh
  '
```

Both build scripts build in an isolated temporary directory and write packages under `dist/`.

## Releases

The `Build and release` workflow checks the official FFmpeg archive every Monday at 08:17 UTC. When the archive lists a stable version newer than the repository's latest `ffmpeg-v*` tag, the workflow verifies the official source signature, builds and smoke-tests on macOS 15 arm64, Linux amd64 (musl static), and Linux arm64 (musl static), and publishes a GitHub Release. It then updates and tests the Homebrew Formula in `magalab/homebrew-tap` and tests installation via `mise` on all three platforms. Configure the `HOMEBREW_TAP_TOKEN` repository secret with write access to the tap.

Run the workflow manually with a blank version to check upstream immediately. An explicit version selects an official release. Specifying the latest already-tagged version with `rebuild=false` retries the Homebrew and mise verification steps using the existing Release; setting `rebuild=true` rebuilds all platforms and updates the existing Release assets.

## License

This FFmpeg build is distributed under GPL version 2 or later because it links x264 and x265, which are GPL-2.0-or-later. The release carries exact corresponding FFmpeg and linked library source materials, build script, configuration, and license notices, including SVT-AV1's patent license. Review the generated materials and the effect of GPL distribution on any application that bundles these binaries before each release.

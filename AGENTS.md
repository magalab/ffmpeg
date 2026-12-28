# AGENTS.md

Guidelines for agents working on `magalab/ffmpeg` — static `ffmpeg` and `ffprobe` releases for macOS 15+ (`arm64`) and Linux (`amd64` / `arm64`, musl static).

## Repository Layout

- `versions/` — Pinned upstream versions and SHA-256 checksums (or commit hash for `x264`). Any change here invalidates the CI `.deps-cache` key automatically.
- `scripts/build-ffmpeg-macos-arm64.sh` — Native Apple Silicon build (deployment target macOS 15.0, VideoToolbox/AudioToolbox/CoreText, no Homebrew runtime dependencies).
- `scripts/build-ffmpeg-linux-musl.sh` — Alpine/musl fully static build (`-static`, zero shared library dependencies).
- `scripts/smoke-test.sh` — Shared binary, dynamic-link, encoder, and filter (`drawtext`, `subtitles`, `libwebp`, etc.) verification for both macOS and Linux packages.
- `scripts/publish-tap-formula.sh` — Generates and pushes `Formula/ffmpeg.rb` to `magalab/homebrew-tap`.
- `.github/workflows/build-and-release.yml` — Main CI/release pipeline (`resolve` → `build-macos` + `build-linux` → `release` → `homebrew` / `test-homebrew` + `test-mise`).

## Release & Packaging Rules

- **Tag format**: Always use standard `v<version>` tags (e.g., `v9.1`) so `mise use -g github:magalab/ffmpeg@<version>` and `@latest` work without `version_prefix`.
- **No log assets**: Keep build logs in temporary `$BUILD_ROOT` only; never copy or upload `*.log` to `dist/` or GitHub Releases.
- **GPL compliance**: Because `x264` and `x265` are GPL-2.0-or-later, every release must attach the single source bundle `ffmpeg-<version>-sources.tar` + `.sha256` (produced by `build-macos` with `INCLUDE_SOURCES=1`) and license texts inside `share/ffmpeg-build/`.
- **Asset naming**: Keep package names as `ffmpeg-<version>-macos15-arm64.tar.gz`, `ffmpeg-<version>-linux-amd64.tar.gz`, and `ffmpeg-<version>-linux-arm64.tar.gz`. Do not put platform names in source archive filenames (otherwise `mise` may mis-select a source archive).
- **Binary stripping**: Strip `ffmpeg` and `ffprobe` before packaging (`strip -x` on macOS, `strip --strip-unneeded` on Linux).

## Platform-Specific Gotchas

- **Linux musl thread stack**: Keep `-Wl,-z,stack-size=8388608` in FFmpeg `--extra-ldflags`. Musl's default 128 KB thread stack causes `x265` 10-bit encoding to segfault on `amd64`.
- **Linux musl detection**: Check `/lib/ld-musl-*.so.1` first; musl's `ldd --version` exits with status `1`, which breaks `set -euo pipefail`.
- **x265 static linking on Linux**: Merge 8/10/12-bit archives with `ar -M` + `ranlib` and strip `-lgcc_s` from `x265.pc`.
- **fribidi**: Build/install with `SUBDIRS="gen.tab lib"` to skip `bin/` (which invokes `help2man`).
- **fontconfig on Alpine**: Requires `gperf` and `python3` in the build container.
- **libvorbis on macOS**: Strip the obsolete `-force_cpusubtype_ALL` flag from `configure` / `configure.ac`.
- **CI `test-mise`**: Set `MISE_USE_VERSIONS_HOST=0` so freshly created or updated releases are fetched directly from GitHub instead of stale versions-host cache.

## Validation Before Pushing

Run syntax checks for all modified scripts and workflows:

```sh
bash -n scripts/*.sh
ruby -ryaml -e 'YAML.load_file(".github/workflows/build-and-release.yml"); puts "YAML OK"'
```

To rebuild and verify an existing release in CI:

```sh
gh workflow run build-and-release.yml -f version=<version> -f rebuild=true
```

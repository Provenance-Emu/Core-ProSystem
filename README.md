# Core-ProSystem

Static ProSystem engine for Apple
platforms, built for [Provenance](https://provenance-emu.com), the multi-system
emulator for iPhone, iPad and Apple TV
([App Store](https://apps.apple.com/us/app/provenance-app/id1596862805),
[source](https://github.com/Provenance-Emu/Provenance)). It plays Atari 7800
games.

Provenance's Swift and Objective-C++ wrappers live in the Provenance repository.
This repository builds only the emulator engine.

## Use

Add `https://github.com/Provenance-Emu/Core-ProSystem.git` at an exact version
and depend on the `libprosystem` product. Headers install under
`libprosystem/`, so `#include <libprosystem/ProSystem.h>` works, and the
bundled minizip headers are under `libprosystem/lib/`. The module
(`libprosystem`) is C++ only, for Objective-C++ (`@import libprosystem;` with
`-fcxx-modules`) and Swift with C++ interoperability. Link `c++` and `z`: the
module map does this for code that imports it, but code that includes the
headers must link them itself.

| Platform | Minimum OS | Architectures |
| --- | --- | --- |
| iOS | 17 | arm64 device, arm64 and x86_64 simulator |
| tvOS | 17 | arm64 device, arm64 and x86_64 simulator |
| macOS | 14 | arm64 and x86_64 |
| Mac Catalyst | 17 | arm64 and x86_64 |
| visionOS | 1 | arm64 device and simulator |
| watchOS | 9 | arm64_32 device, arm64 and x86_64 simulator |

## Layout

- `ProSystem/`: the engine, Provenance's own fork of Greg Stanton's ProSystem
  with OpenEmu's changes, kept in this repository. There is no upstream repository
  to pin, so this repository's commit is the engine revision.
- `engine.json`: source allowlist, compiler flags, exported headers.
- `smoke/main.mm`: test program. It boots a generated 7800 cartridge, checks
  the picture, the TIA tone and that a loaded save state replays the same
  frames.

## Build and release

The build and release tooling is shared by every `Core-*` repository and lives
in [Provenance-Emu/.github](https://github.com/Provenance-Emu/.github/tree/main/scripts/core), at the commit
pinned in `.github/workflows/package.yml`.

1. Change the engine and `engine.json` together.
2. Merge to `master`. **Package XCFramework** builds every slice, links the
   test program for every architecture, runs it on macOS and again as a SwiftPM
   consumer, then releases that exact ZIP as the next patch version.

The release waits five minutes after the merge; a second merge in that time
cancels it and releases both together. A merge that changes only CI, docs or
`smoke/` releases nothing. For a minor or major version, run **Package
XCFramework** by hand on `master` with the tag (`vMAJOR.MINOR.PATCH`); later
merges count up from it. The first release, v0.1.0, needs this once.

The release commit points `Package.swift` at the new archive and carries the
tag. It sits on no branch, so `Package.swift` on `master` keeps naming an older
release; depend on a version tag, not on the branch.

## License

ProSystem is distributed under the GNU GPL version 2 or later; see
`ProSystem/COPYING`, which also ships inside the XCFramework. The bundled
minizip code (`ProSystem/core/lib/`) is under the zlib license.

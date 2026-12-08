# FloppyBridge plugin for FS-UAE

This repository builds the FloppyBridge plugin, which lets FS-UAE use real floppy drives through a DrawBridge (Arduino), Greaseweazle or SuperCard Pro, and packages it in FS-UAE's plugin layout.

It holds no code of the library. FloppyBridge is by Robert Smith ([RobSmithDev/FloppyDriveBridge](https://github.com/RobSmithDev/FloppyDriveBridge)), whose own Windows build needs Visual Studio. The plugin is built from the copy of its sources in Amiberry, `external/floppybridge`, which has changes of its own so that it builds with MinGW on Windows and on more systems; it is fetched from FrodeSolheim's fork, [FrodeSolheim/amiberry](https://github.com/FrodeSolheim/amiberry), so that builds do not depend on another repository staying available. `build.sh` fetches only that folder, at the commit `plugin.env` pins (`FLOPPYBRIDGE_COMMIT`), and builds it.

## Building

On Linux, install a C++ compiler (on Debian and Ubuntu: `build-essential`). On macOS, install the Xcode command line tools. On Windows, use an MSYS2 CLANG64 or CLANGARM64 shell with the packages the workflow installs (`CI_MSYS2_PACKAGES` and `CI_MSYS2_PACBOY` in `plugin.env`). Then run:

```sh
make
```

(`make` runs `./build.sh`; `make JOBS=8` limits the build jobs, which default to all CPUs, and `make clean` removes `build/`, `dist/` and `archives/`.)

This fetches `external/floppybridge` of Amiberry at the pinned commit into `build/amiberry` (a partial clone with a sparse checkout, less than a megabyte), compiles the library's files as Amiberry's `external/floppybridge/CMakeLists.txt` does, and writes the plugin to `dist/FloppyBridge/`:

```
FloppyBridge/Plugin.ini
FloppyBridge/ReadMe.txt
FloppyBridge/Licences/FloppyBridge.txt
FloppyBridge/Libs/x86_64-linux-gnu/FloppyBridge.so
```

The plugin goes in `Libs/<triplet>/`, named by the triplet FS-UAE's dists use for the platform, as their own libraries do. Building on several systems into the same `dist` directory adds a folder per platform: `Libs/aarch64-linux-gnu/FloppyBridge.so`, `Libs/x86_64-w64-mingw32/FloppyBridge.dll`, `Libs/arm64-apple-darwin/FloppyBridge.so` and so on. The library is named `FloppyBridge`, as FS-UAE (and WinUAE) loads it. `./build.sh --help` lists the options; `--source-dir` builds with a local Amiberry checkout as it is, and arguments after `--` go to the compiler.

The library is C++. On Linux it uses the system's C++ runtime (`libstdc++`), as FS-UAE's Linux dist does; on Windows the C++ runtime and the rest are linked statically. The macOS plugin is for macOS 10.13 (11.0 on ARM64), as FS-UAE (`MACOS_DEPLOYMENT_TARGET` in `plugin.env`). The FTDI driver, which the DrawBridge can use, is not linked: FloppyBridge loads it (`FTD2XX.DLL`, `libftd2xx.so`) when it is there.

`./check.sh dist/FloppyBridge/Libs/<triplet>/FloppyBridge.so` (`.dll` on Windows) checks that the plugin runs on other systems than the one it was built on: that it only links libraries every system of its kind has, and on macOS that it is for the deployment target.

`./package.sh archive OUT_DIR` puts `dist/FloppyBridge` in a zip archive, and `./package.sh bundle OUT_DIR ARCHIVE...` merges archives of several platforms into one (`./package.sh --help`).

## Shared with the other plugins

[fs-uae-plugin-qemu-uae](https://github.com/FrodeSolheim/fs-uae-plugin-qemu-uae) and [fs-uae-plugin-capsimg](https://github.com/FrodeSolheim/fs-uae-plugin-capsimg) build the QEMU-UAE and CAPSImg plugins the same way, and these files are the same in all three repositories: `build.sh`, `check.sh`, `package.sh`, `macos-sign.sh`, `.github/workflows/build.yml`, `Makefile`, `.gitattributes` and `.gitignore`. What differs is in `plugin.env` (the plugin's name, what it is built from, and the packages the workflow installs) and `build-plugin.sh` (how it is built, its version and its readme text), which `build.sh` sources; `Licence.txt` is only here. Change the shared files in every repository, and check that they are still the same with `diff -r`, or:

```sh
for f in build.sh check.sh package.sh macos-sign.sh .github/workflows/build.yml Makefile .gitattributes .gitignore; do
    cmp "$f" ../fs-uae-plugin-qemu-uae/"$f"
    cmp "$f" ../fs-uae-plugin-capsimg/"$f"
done
```

## Workflow

`.github/workflows/build.yml` builds the plugin for Linux, Windows and macOS, each on x86-64 and ARM64, for pushes and pull requests to `main` and by hand. Each build job checks its plugin and keeps its archive, `FloppyBridge_<version>_<triplet>.zip` (underscores between the parts, since the triplet has hyphens), as an artifact; the bundle job then merges them into `FloppyBridge_<version>.zip`, with every platform, kept as an artifact too. Linux is built on Ubuntu 24.04, as FS-UAE's Linux dists, and Windows natively with MSYS2 (CLANG64 and CLANGARM64).

For a tag `v<version>` (such as `v1.6.4fs1`), the workflow also puts the bundle, the archives and `SHA256SUMS` in the tag's GitHub Release. Either push the tag, and the workflow makes a draft release, with the bundle's `ReadMe.txt` as its notes, to be checked and published by hand; or make the release on GitHub's release page, which makes the tag, and the workflow adds the files to it (and the notes, when it has none). The workflow replaces the files of a draft when it runs again, but never those of a published release.

### Signing the macOS plugin

The signed FS-UAE app for macOS runs with the hardened runtime and library validation, and loads only libraries signed with its own Team ID. `macos-sign.sh` signs the macOS plugin with FrodeSolheim's Developer ID and notarizes it, with the secrets FS-UAE's workflow uses (`MACOS_CERTIFICATE_P12`, `MACOS_CERTIFICATE_PASSWORD`, `NOTARYTOOL_APPLE_ID`, `NOTARYTOOL_PASSWORD` and `NOTARYTOOL_TEAM_ID`; see `./macos-sign.sh --help`). The workflow signs tag builds, which fail without the secrets, and other pushes and manual runs when the secrets are there (`MACOS_SIGNING`); pull requests are never signed.

## Installing

Copy the `FloppyBridge` folder into the `Plugins` folder of FS-UAE's data directory.

## Versions

A package version such as `1.6.4fs1` has two parts: FloppyBridge's version (`1.6.4`, the project version in Amiberry's `external/floppybridge/CMakeLists.txt`) and the package revision (`PACKAGE_REVISION` in `plugin.env`, which counts packages made from the same FloppyBridge version).

## Updating FloppyBridge

First bring the fork's `master` up to date with Amiberry (GitHub's "Sync fork", or `git pull upstream master` and a push in a clone of the fork), since `build.sh` fetches the pinned commit from the fork. Then change `FLOPPYBRIDGE_COMMIT` in `plugin.env` and build. When FloppyBridge's version changes, set `PACKAGE_REVISION` back to 1; otherwise count it up when the package changes. Check that `Licence.txt` still matches the notices in the sources.

## Licence

FloppyBridge's files are licensed under the Mozilla Public License 2.0 or the GNU General Public License, version 2 or later, except its DrawBridge interface (`ArduinoInterface.cpp`), which is under the GNU Lesser General Public License, version 3 or later, and its interface files, which are in the public domain (the Unlicense). `Licence.txt` has the details and the texts, and is the plugin's `Licences/FloppyBridge.txt`. The scripts in this repository are licensed under the GNU General Public License, version 2 or later, as in fs-uae-plugin-qemu-uae.

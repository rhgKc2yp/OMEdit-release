# OMEdit release bundle

Community packaging of the official stable OpenModelica Linux binaries for
`org.kde.Sdk//6.12`. This repository does not compile or patch OpenModelica or Qt.
It assembles a relocatable archive of OpenModelica and the Debian dependencies
needed by the FlatPark package.

The archive runs **inside KDE SDK 6.12**, which supplies Qt, Qt WebEngine and
the base C/C++ toolchain. The default simulation compilers are Clang and Clang++ from the
Freedesktop LLVM 22 SDK extension for branch 26.08. It does not promise
compatibility with an arbitrary host distribution. x86_64 is supported initially.

## Inputs and traceability

`scripts/resolve.py` selects only OpenModelica's official release channel, then
reads the versioned Trixie package archive and Debian Trixie's package index.
Every `.deb` is checked against the index's SHA-256 and size before extraction.
No Debian maintainer scripts run.

For older releases whose OMSens library still uses Qt 5, the bundle includes
its required Qt 5 libraries, double-conversion and md4c.

Only the STL and OBJ readers from Debian's OpenSceneGraph plugin collection are
included. The launcher sets their search path relative to the bundle.

The stable `libomccpp` package supplies the C++ simulation target, with matching
Debian Boost headers/libraries and the CPU OpenMP runtime. Its generated make
configuration uses relocatable bundle paths and Clang OpenMP flags, with the
CPU OpenMP header and linker name for the bundled runtime. Boost development
tools and archives, LLVM and OpenMP offloading tools are excluded.

FMI/SSP schemas come from the same stable release's `libomsimulator` package
or, for older releases, its `omsimulator` package.
A relative link beside the embeddable library exposes its schema directory.
The standalone simulator executable and Python tools are not included.

Each archive and release includes `SOURCES` and `SOURCES.lock.json`, identifying
the original URLs, package versions/hashes, package-index hashes, SDK and
verification LLVM extension commits, and recipe hash.
OpenModelica and Debian package copyright files are preserved in `usr/share/doc`.

OpenModelica source and licensing: https://github.com/OpenModelica/OpenModelica

## Local build

Requires Python 3, `dpkg-deb`, `readelf`, GNU tar/gzip, Flatpak, and system-wide
Flathub. Install KDE SDK 6.12 and LLVM 22 SDK extension
(`org.freedesktop.Sdk.Extension.llvm22//26.08`). The installed commits must match
the generated lock (use `flatpak update --commit=...` if they differ).

```sh
flatpak install --system flathub org.kde.Sdk//6.12 \
  org.freedesktop.Sdk.Extension.llvm22//26.08
mkdir -p build
python3 scripts/resolve.py > build/inputs.lock.json
python3 scripts/assemble.py build/inputs.lock.json build/omedit
flatpak run --unshare=network --filesystem="$PWD" --command=bash \
  org.kde.Sdk//6.12 "$PWD/scripts/verify.sh" "$PWD/build/omedit"
bash scripts/package.sh
```

The verifier checks every ELF executable/shared library for unresolved imports,
checks `omc --version`, and generates, compiles and runs a headless simulation
using the default Clang compiler settings. It also checks the selected compiler
paths and CPU OpenMP compilation. The workflow repeats the checks after
extracting the finished archive at a different path.
It also checks C++ decay and event/reinitialization simulations numerically.
Valid and invalid FMI/SSP XML fixtures exercise the bundled schemas offline.

Within the runtime, run `omedit/bin/omedit` or `omedit/bin/omc`. The launchers set
resource/library paths relative to their own directory. The default Debian
compiler command names `clang` and `clang++` resolve to the LLVM SDK extension;
they are no longer redirected to GCC. When using the bundle directly, first run
`source /usr/lib/sdk/llvm22/enable.sh` in the SDK shell.
Qt WebEngine uses the helper, sandbox integration and resources from the SDK.

For the FlatPark app, install the extension in the same Flatpak installation
as OpenModelica and enable it before running simulations:

```sh
flatpak install --user flathub org.freedesktop.Sdk.Extension.llvm22//26.08
flatpak run --env=FLATPAK_ENABLE_SDK_EXT=llvm22 org.openmodelica.OpenModelica
```

For a system-wide OpenModelica installation, use `--system` instead of `--user`
when installing the extension. To enable it for desktop launches, run:

```sh
flatpak override --user --env=FLATPAK_ENABLE_SDK_EXT=llvm22 org.openmodelica.OpenModelica
```

Use `clang` and `clang++` in OMEdit's Tools > Options > Simulation if you have
previously changed the compiler settings. The FlatPark launcher does not install
extensions automatically. Without the extension enabled, the default simulation
compilers are unavailable.

## Releases and dependency updates

Pushes and pull requests build and validate but do not publish. Run the release
workflow manually with `publish` enabled for the first public release. The daily
schedule then checks for upstream releases, changed Debian package hashes, new
SDK and LLVM extension commits and recipe changes.

The version is `<upstream>-r<input-fingerprint>`. This includes rebuilds where
OpenModelica's version stays unchanged. Unrelated package-index changes do not
trigger rebuilds. Existing releases/assets are never overwritten. Scheduled
releases use the same validation gate as manual releases. The FlatPark resolver
reads this repository's latest release.

Before contributing a second architecture, resolve its own package indexes,
SDK and LLVM extension commits and perform the same native validation. Do not reuse
x86_64 hashes or claim aarch64 support without that validation.

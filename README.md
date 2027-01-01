# OMEdit for FlatPark

Community packaging of stable OpenModelica releases for FlatPark.

## Install

[Install OpenModelica from FlatPark](https://flatpark.org/apps/org.openmodelica.OpenModelica).

To run simulations, install the LLVM 22 SDK extension and enable it for OpenModelica:

```sh
flatpak install --user flathub org.freedesktop.Sdk.Extension.llvm22//26.08
flatpak override --user --env=FLATPAK_ENABLE_SDK_EXT=llvm22 org.openmodelica.OpenModelica
```

If OpenModelica is installed system-wide, install the extension with `--system` instead of `--user` in the first command.

If simulations fail to compile, check **Tools → Options → Simulation** in OMEdit. Set the C compiler to `clang` and the C++ compiler to `clang++`.

## Bundle contents

The bundle uses official prebuilt OpenModelica binaries; no OpenModelica or Qt binaries are modified.

- **OpenModelica’s official stable Debian packages (Trixie):** OMEdit, OMC, Modelica libraries, plotting, C/C++ simulation runtimes, OMSens and the embedded OMSimulator library with FMI/SSP schemas.
- **Debian Trixie:** ICU, BLAS/LAPACK, omniORB, OpenSceneGraph (STL/OBJ readers only), Boost and CPU OpenMP, plus HDF5 and Qt 5 compatibility libraries where required.
- **Flathub:** KDE SDK 6.12 supplies Qt, Qt WebEngine and the base toolchain. The LLVM 22 SDK extension (26.08) supplies Clang and Clang++. Neither SDK is bundled.

Each downloaded `.deb` is checked against its package index for SHA-256 and size before extraction. No Debian maintainer scripts are executed. Each release includes `SOURCES` and `SOURCES.lock.json` with package versions, URLs, SHA-256 hashes of packages and indexes, and exact Flathub SDK commits. The archive has its own SHA-256 checksum.

See [scripts/](scripts/) for the full package list, assembly and verification.

## Limitations

- Linux x86_64 only; requires KDE SDK 6.12.
- Other OpenSceneGraph mesh readers, standalone OMSimulator and its Python tools, and OpenMP GPU offloading tools are not included.

## Help

- FlatPark packaging issues: [GitHub Issues](https://github.com/rhgKc2yp/OMEdit-release/issues)
- OpenModelica usage: [User's Guide](https://openmodelica.org/doc/OpenModelicaUsersGuide/latest/)
- Upstream source code: [OpenModelica](https://github.com/OpenModelica/OpenModelica)

This is a community packaging project, not an official OpenModelica distribution. Bundled components retain their original licenses.

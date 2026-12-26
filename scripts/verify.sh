#!/usr/bin/env bash
# Run inside org.kde.Sdk//6.12 with the LLVM 22 SDK extension installed.
set -euo pipefail
bundle_dir="$(realpath "${1:?usage: verify.sh /path/to/omedit}")"
. /usr/lib/sdk/llvm22/enable.sh
. "$bundle_dir/libexec/environment"
# Reject any compiler shim or accidental use of the SDK GCC toolchain.
for compiler in clang clang++; do
    test "$(command -v "$compiler")" = "/usr/lib/sdk/llvm22/bin/$compiler"
    "$compiler" --version
done
failed=0
checked=0
while IFS= read -r -d '' path; do
    type="$(readelf -h "$path" | awk '/Type:/{print $2}')"
    case "$type" in EXEC|DYN) ;; *) continue ;; esac
    checked=$((checked + 1))
    output="$(ldd "$path" 2>&1)" || {
        if ! grep -Eq 'not a dynamic executable|statically linked' <<<"$output"; then
            printf '%s\n%s\n' "$path" "$output" >&2
            failed=1
        fi
    }
    if grep -q 'not found' <<<"$output"; then
        printf '%s\n%s\n' "$path" "$output" >&2
        failed=1
    fi
done < <(python3 - "$bundle_dir" <<'PYTHON'
import os
import sys
from pathlib import Path

for path in Path(sys.argv[1]).rglob("*"):
    if not path.is_file() or path.is_symlink():
        continue
    with path.open("rb") as stream:
        if stream.read(4) == b"\x7fELF":
            sys.stdout.buffer.write(os.fsencode(path) + b"\0")
PYTHON
)
[ "$checked" -gt 0 ] && [ "$failed" -eq 0 ]
echo "All $checked ELF binaries/shared libraries have their dependencies."
version="$(omc --version)"
expected="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["upstream_version"])' "$bundle_dir/SOURCES.lock.json")"
case "$version" in
    "OpenModelica $expected"|"OpenModelica $expected "*|"v$expected"|"v$expected+"*) ;;
    *) printf 'Expected OpenModelica %s, got %s\n' "$expected" "$version" >&2; exit 1 ;;
esac
test -x "$(qtpaths --query QT_INSTALL_LIBEXECS)/QtWebEngineProcess"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
schema_dir="$OPENMODELICAHOME/lib/x86_64-linux-gnu/omc/schema"
cat > fmi.xml <<'EOF'
<fmiModelDescription fmiVersion="2.0" modelName="Check" guid="check" numberOfEventIndicators="0">
  <ModelExchange modelIdentifier="Check"/>
  <ModelVariables><ScalarVariable name="x" valueReference="0"><Real start="1"/></ScalarVariable></ModelVariables>
  <ModelStructure/>
</fmiModelDescription>
EOF
cat > ssp.xml <<'EOF'
<SystemStructureDescription xmlns="http://ssp-standard.org/SSP1/SystemStructureDescription" name="Check" version="1.0">
  <System name="root"/>
</SystemStructureDescription>
EOF
python3 - <<'PY'
import xml.etree.ElementTree as ET
for kind in ["fmi", "ssp"]:
    tree = ET.parse(f"{kind}.xml")
    tree.getroot().set("flatparkUnexpectedAttribute", "invalid")
    tree.write(f"invalid-{kind}.xml")
PY
for kind in fmi ssp; do
    schema="$schema_dir/fmi2/fmi2ModelDescription.xsd"
    [ "$kind" != ssp ] || schema="$schema_dir/ssp/SystemStructureDescription.xsd"
    xmllint --nonet --noout --schema "$schema" "$kind.xml"
    if xmllint --nonet --noout --schema "$schema" "invalid-$kind.xml" > "$kind-schema.log" 2>&1; then
        echo "Invalid $kind metadata unexpectedly passed schema validation" >&2
        exit 1
    else
        test "$?" -eq 3
    fi
    grep -F 'flatparkUnexpectedAttribute' "$kind-schema.log"
done
echo 'FMI/SSP schema validation checks passed.'

cat > compilers.mos <<'EOF'
getCompiler();
getCXXCompiler();
EOF
omc compilers.mos | tee compilers.log
grep -Fx '"clang"' compilers.log
grep -Ex '"clang\+\+( -std=c\+\+17)?"' compilers.log

# Check that the CPU OpenMP development files work with the real Clang.
cat > openmp.cpp <<'EOF'
#include <omp.h>
int main() {
    int threads = 0;
    #pragma omp parallel reduction(+:threads)
    { threads += 1; }
    return threads == omp_get_max_threads() ? 0 : 1;
}
EOF
clang++ -fopenmp=libomp -I"$OPENMODELICAHOME/include/omp" \
    -L"$OPENMODELICAHOME/lib/x86_64-linux-gnu" openmp.cpp -o openmp
OMP_NUM_THREADS=2 OMP_DYNAMIC=FALSE ./openmp

cat > smoke.mos <<'EOF'
loadString("model Decay Real x(start=1, fixed=true); equation der(x)=-x; end Decay;");
simulate(Decay, stopTime=1.0, numberOfIntervals=100);
getErrorString();
EOF
omc smoke.mos | tee simulation.log
grep -F 'The simulation finished successfully.' simulation.log
test -s Decay_res.mat
echo 'Headless simulation passed using the bundle defaults.'

cat > cpp.mos <<'EOF'
setCommandLineOptions("--simCodeTarget=Cpp");
loadString("model CppDecay Real x(start=1,fixed=true); equation der(x)=-x; end CppDecay;");
simulate(CppDecay,stopTime=1,numberOfIntervals=100,outputFormat="csv");
getErrorString();
loadString("model CppEvent Real x(start=1,fixed=true); equation der(x)=-1; when x < 0 then reinit(x,1); end when; end CppEvent;");
simulate(CppEvent,stopTime=2.5,numberOfIntervals=250,outputFormat="csv");
getErrorString();
EOF
omc cpp.mos | tee cpp.log
python3 - <<'PY'
import csv
import math
for model, expected in [("CppDecay", math.exp(-1)), ("CppEvent", 0.5)]:
    with open(f"{model}_res.csv") as stream:
        rows = list(csv.DictReader(stream))
    value = float(rows[-1]["x"])
    # The C++ target prints CSV values with limited decimal precision.
    assert abs(value - expected) < 2e-5, (model, value, expected)
    print(f"{model}: x(final)={value}, expected={expected}")
PY
echo 'C++ simulation and event/reinitialization checks passed.'

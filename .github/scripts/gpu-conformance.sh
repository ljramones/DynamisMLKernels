#!/usr/bin/env bash
# Kernel conformance on one GPU backend: called by DynamisGPU's reusable hardware workflow (metal, moltenvk, lavapipe).
set -euo pipefail
backend=$1
mode=$2
case "$backend" in
  metal) loader=(); suite=MetalAttentionTest; property=compute.metal.required; fixed_backend=METAL ;;
  moltenvk|lavapipe) loader=("-Ddynamisgpu.vk.loader=${VK_LOADER:?}"); suite=VulkanAttentionTest; property=compute.vulkan.required; fixed_backend=VULKAN ;;
  *) echo "Unknown GPU backend $backend" >&2; exit 2 ;;
esac

if [[ "$backend" == lavapipe ]]; then
  dpkg-query -W mesa-vulkan-drivers
  vulkaninfo --summary | grep -E 'deviceName|driverInfo'
fi

primitive_args=(-B -ntp -pl dynamis-ml-kernels-gpu -am "${loader[@]}" "-D$property=true")
# A filtered run (-Dtest=... -Dsurefire.failIfNoSpecifiedTests=false) that matches nothing passes Maven with 0 tests and
# leaves the previous run's reports in place: each run touches a marker first, and tools/check_surefire_run.py counts
# only the reports written after it (executed tests > 0, no failures or errors).
marker=$(mktemp)
trap 'rm -f "$marker"' EXIT
fresh_mvn() { touch "$marker"; mvn "$@"; }
routing=()
if [[ "$mode" == fidelity ]]; then
  routing=("-Ddynamisgpu.routingTable=$backend")
fi
fresh_mvn "${primitive_args[@]}" "${routing[@]}" "-Dnn.gpu.backend=$fixed_backend" test
python3 tools/check_surefire_run.py "$marker" --all
python3 tools/check_fixed_conformance.py "$backend"
python3 tools/check_primitive_reports.py "$backend" "$mode"

for variant in compact staged; do
  fresh_mvn "${primitive_args[@]}" "-Dtest=$suite" -Dsurefire.failIfNoSpecifiedTests=false \
    "-Ddynamisgpu.test.attention.$variant=true" test
  python3 tools/check_surefire_run.py "$marker" "$suite"
done
# Which staged attention variants this job actually ran (MetalAttentionTest.listsTheStagedVariantsThisRunCompiles): under
# shader validation the ones over half the threadgroup limit are replaced by their compact kernels, and this says so.
if [[ "$backend" == metal ]]; then
  echo "Staged attention variants compiled in this $mode job:"
  grep -h "^STAGING-VARIANTS" dynamis-ml-kernels-gpu/target/surefire-reports/TEST-*.MetalAttentionTest.xml || echo "  (none listed)"
fi

if [[ "$backend" == moltenvk ]]; then
  fresh_mvn "${primitive_args[@]}" -Dcompute.metal.required=true \
    -Dtest=CrossBackendPrimitivesTest -Dsurefire.failIfNoSpecifiedTests=false test
  python3 tools/check_surefire_run.py "$marker" CrossBackendPrimitivesTest
fi

if [[ "$backend" == metal && "$mode" == fidelity ]]; then
  python3 tools/build_gpu_shaders.py --check
fi

# The reusable workflow holds the shared host benchmark lock for this invocation.
if [[ "$mode" == fidelity && "$backend" != lavapipe ]]; then
  python3 "$DYNAMISGPU_TOOLS/benchmark-host-state.py"
  fresh_mvn "${primitive_args[@]}" "-Dtest=${suite}#benchmark+m4MaxPreferredAttentionPipelines" -Dsurefire.failIfNoSpecifiedTests=false \
    -Dgemm.benchmark=true -Ddynamisgpu.attention.fidelityGate=true test
  python3 tools/check_surefire_run.py "$marker" "$suite"
  python3 - "$suite" <<'PYTHON'
from pathlib import Path
import sys
from xml.etree import ElementTree as ET

reports = Path("dynamis-ml-kernels-gpu/target/surefire-reports")
report, = reports.glob("TEST-*." + sys.argv[1] + ".xml")
cases = list(ET.parse(report).iter("testcase"))
required = {"benchmark", "m4MaxPreferredAttentionPipelines"}
if {c.get("name") for c in cases} != required or any(
        c.find(tag) is not None for c in cases for tag in ("error", "failure", "skipped")):
    raise SystemExit(f"Missing or unsuccessful attention gates in {report}")
print(f"{sys.argv[1]} passed the 2048-token timing and preferred-pipeline dispatch checks")
PYTHON
fi

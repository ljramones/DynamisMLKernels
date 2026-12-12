#!/usr/bin/env python3
"""Package the staged file Maven repository as a reproducible GitHub release bundle."""
import datetime
import hashlib
from pathlib import Path
import re
import shutil
import sys
import xml.etree.ElementTree as ET
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import check_notices  # noqa: E402

version, repository_arg = sys.argv[1:]
repository = Path(repository_arg).resolve()
out = repository.parent
root = Path(__file__).resolve().parents[1]
stamp = ET.parse(root / "pom.xml").getroot().find("{*}properties/{*}project.build.outputTimestamp").text
dynamisgpu = ET.parse(root / "pom.xml").getroot().find("{*}properties/{*}dynamisgpu.version").text
release_time = datetime.datetime.fromisoformat(stamp)
entry_time = release_time.utctimetuple()[:6]
artifacts = ["dynamis-ml-kernels-parent", "dynamis-ml-kernels-cpu", "dynamis-ml-kernels-gpu"]
modules = {"dynamis-ml-kernels-cpu": "org.dynamisengine.nn.cpu", "dynamis-ml-kernels-gpu": "org.dynamisengine.nn.gpu.primitives"}
for artifact in artifacts:
    folder = repository / "org/dynamisengine" / artifact / version
    required = [folder / f"{artifact}-{version}.pom"]
    if artifact in modules:
        required += [folder / f"{artifact}-{version}{suffix}.jar" for suffix in ("", "-sources")]
    for file in required:
        if not file.is_file():
            raise SystemExit(f"Missing release artifact: {file}")
    pom = ET.parse(required[0]).getroot()
    own = pom.find("{*}version") if pom.find("{*}version") is not None else pom.find("{*}parent/{*}version")
    if own is None or own.text != version:
        raise SystemExit(f"Mismatched version in {required[0]}")
    if artifact in modules:
        with zipfile.ZipFile(required[1]) as jar:
            if "module-info.class" not in jar.namelist():
                raise SystemExit(f"{artifact} has no module descriptor ({modules[artifact]})")
        # MIT and Apache notices travel with every jar (llama.cpp-derived Metal kernels: THIRD-PARTY-NOTICES)
        problems = check_notices.check_jars([str(f) for f in required[1:]])
        if problems:
            raise SystemExit("Licence notices:\n  " + "\n  ".join(problems))

readme = f"""DynamisMLKernels {version}

CPU and GPU kernels for neural network training and LLM inference, shared by NNJava and ExpressoInference.
This Maven repository bundle is distributed through GitHub, not Maven Central. Requires JDK 25.

  org.dynamisengine:dynamis-ml-kernels-cpu:{version}  (JPMS org.dynamisengine.nn.cpu)
  org.dynamisengine:dynamis-ml-kernels-gpu:{version}  (JPMS org.dynamisengine.nn.gpu.primitives)

Install with `sh install.sh`, or use this directory's repository/ folder as a Maven file repository.
Licence: Apache 2.0 (LICENSE). Third-party notices, including the MIT licences of llama.cpp (the Metal decode-attention
kernels) and MLX (the Metal prefill-attention kernel): THIRD-PARTY-NOTICES (also META-INF/ in every jar).
Install first: dynamis-parent 1.0.1, Vectrix 5.0.0 and DynamisGPU {dynamisgpu} from their GitHub releases
(https://github.com/ljramones/dynamis-parent, .../vectrix, .../DynamisGPU).
"""
install = f"""#!/bin/sh
set -eu
bundle=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
for artifact in {' '.join(artifacts)}; do
  base="$bundle/repository/org/dynamisengine/$artifact/{version}/$artifact-{version}"
  if [ "$artifact" = dynamis-ml-kernels-parent ]; then
    mvn org.apache.maven.plugins:maven-install-plugin:3.1.4:install-file "-Dfile=$base.pom" "-DpomFile=$base.pom" "$@"
  else
    mvn org.apache.maven.plugins:maven-install-plugin:3.1.4:install-file "-Dfile=$base.jar" "-DpomFile=$base.pom" \\
      "-Dsources=$base-sources.jar" "$@"
  fi
done
"""
archive = out / f"dynamis-ml-kernels-{version}-maven.zip"
with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as bundle:
    prefix = f"dynamis-ml-kernels-{version}/"

    def entry(name, data, mode=0o644):
        info = zipfile.ZipInfo(prefix + name, entry_time)
        info.create_system = 3
        info.external_attr = (0o100000 | mode) << 16
        bundle.writestr(info, data, zipfile.ZIP_DEFLATED)

    entry("README.txt", readme)
    entry("LICENSE", (root / "LICENSE").read_bytes())
    entry("THIRD-PARTY-NOTICES", (root / "THIRD-PARTY-NOTICES").read_bytes())
    entry("install.sh", install, 0o755)
    for file in sorted(repository.rglob("*")):
        if not file.is_file():
            continue
        name = "repository/" + file.relative_to(repository).as_posix()
        if file.name == "maven-metadata.xml":
            # Maven writes the local deployment time here, even for an immutable version.
            data = re.sub(rb"<lastUpdated>\d+</lastUpdated>",
                          release_time.strftime("<lastUpdated>%Y%m%d%H%M%S</lastUpdated>").encode(), file.read_bytes())
            entry(name, data)
            for digest in ("md5", "sha1", "sha256", "sha512"):
                if file.with_suffix(".xml." + digest).exists():
                    entry(name + "." + digest, hashlib.new(digest, data).hexdigest())
        elif not file.name.startswith("maven-metadata.xml."):
            entry(name, file.read_bytes())

assets = [archive]
for artifact in modules:
    source = repository / "org/dynamisengine" / artifact / version / f"{artifact}-{version}.jar"
    shutil.copy2(source, out / source.name)
    assets.append(out / source.name)
(out / "SHA256SUMS").write_text("".join(f"{hashlib.sha256(a.read_bytes()).hexdigest()}  {a.name}\n" for a in assets))
print((out / "SHA256SUMS").read_text(), end="")

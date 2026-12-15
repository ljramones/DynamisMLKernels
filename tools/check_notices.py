"""Check that third-party licence notices travel with DynamisMLKernels' sources and artifacts.

Without arguments it checks the source tree:
  - THIRD-PARTY-NOTICES carries llama.cpp's and MLX's MIT copyright and permission notices;
  - every derived file (src/main/metal and the generated kernels-metal/) carries its source's notice: attn_decode_* is
    derived from llama.cpp (C2.4), attn_prefill_* from MLX (C2.5);
  - the build copies LICENSE and THIRD-PARTY-NOTICES into every jar's META-INF.
With --jar JAR..., it checks built jars (scripts/package-release.py runs it on the release):
  - each has META-INF/LICENSE and META-INF/THIRD-PARTY-NOTICES equal to the repository's files;
  - every kernels-metal/*.metal entry carries its source's notice.
"""
import argparse
from pathlib import Path
import sys
import zipfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
COPYRIGHT = "Copyright (c) 2023-2026 The ggml authors"
MLX_COPYRIGHT = "Copyright © 2023 Apple Inc."
PERMISSION = ("The above copyright notice and this permission notice shall be included in all\n"
              "copies or substantial portions of the Software.")
METAL_SOURCES = ROOT / "dynamis-ml-kernels-gpu/src/main/metal"
METAL_KERNELS = ROOT / "dynamis-ml-kernels-gpu/src/main/resources/org/dynamisengine/nn/gpu/primitives/kernels-metal"
# Derived files by name prefix: the project and copyright line whose notice each carries.
SOURCES = {"attn_decode": ("llama.cpp", COPYRIGHT), "attn_prefill": ("MLX", MLX_COPYRIGHT)}


def carries_notice(text, copyright=COPYRIGHT):
    # source comments prefix each line with "//   "; compare the words only
    words = " ".join(line.lstrip("/ ").strip() for line in text.splitlines())
    return " ".join(copyright.split()) in words and " ".join(PERMISSION.split()) in words


def source_of(name):
    """(project, copyright) of a derived Metal file, by its name."""
    for prefix, source in SOURCES.items():
        if name.startswith(prefix):
            return source
    raise SystemExit(f"{name}: not a known derived kernel (expected a prefix in {sorted(SOURCES)})")


def check_sources():
    problems = []
    notices = ROOT / "THIRD-PARTY-NOTICES"
    text = notices.read_text(encoding="utf-8") if notices.is_file() else ""
    problems += [f"THIRD-PARTY-NOTICES is missing {project}'s MIT notice"
                 for project, copyright in SOURCES.values() if not carries_notice(text, copyright)]
    derived = sorted(METAL_SOURCES.glob("*.metal")) + sorted(METAL_KERNELS.glob("*.metal"))
    if not derived:
        problems.append("no derived Metal files found")
    for f in derived:
        project, copyright = source_of(f.name)
        if not carries_notice(f.read_text(encoding="utf-8"), copyright):
            problems.append(f"{f.relative_to(ROOT)} does not carry {project}'s MIT notice")
    pom = ET.parse(ROOT / "pom.xml").getroot()
    shipped = {i.text for r in pom.findall(".//{*}resource") if (r.findtext("{*}targetPath") or "") == "META-INF"
               for i in r.findall(".//{*}include")}
    problems += [f"pom.xml does not copy {name} into META-INF" for name in ("LICENSE", "THIRD-PARTY-NOTICES") if name not in shipped]
    return problems


def check_jars(jars):
    problems = [] if jars else ["no jars given"]
    expected = {name: (ROOT / name).read_bytes() for name in ("LICENSE", "THIRD-PARTY-NOTICES")}
    for jar in jars:
        with zipfile.ZipFile(jar) as z:
            names = set(z.namelist())
            for name, data in expected.items():
                entry = "META-INF/" + name
                if entry not in names:
                    problems.append(f"{Path(jar).name} has no {entry}")
                elif z.read(entry) != data:
                    problems.append(f"{Path(jar).name}: {entry} differs from the repository's {name}")
            metal = sorted(n for n in names if "/kernels-metal/" in n and n.endswith(".metal"))
            # the GPU jars (classes and sources) carry the derived kernels; none found is a failure, not a pass
            if Path(jar).name.startswith("dynamis-ml-kernels-gpu-") and not metal:
                problems.append(f"{Path(jar).name} has no kernels-metal/*.metal entries")
            for entry in metal:
                project, copyright = source_of(entry.rsplit("/", 1)[-1])
                if not carries_notice(z.read(entry).decode("utf-8"), copyright):
                    problems.append(f"{Path(jar).name}: {entry} does not carry {project}'s MIT notice")
    return problems


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--jar", nargs="+", help="check built jars instead of the source tree")
    args = parser.parse_args()
    found = check_jars(args.jar) if args.jar else check_sources()
    if found:
        sys.exit("Licence notices:\n  " + "\n  ".join(found))
    print("Licence notices: " + (f"{len(args.jar)} jars" if args.jar else "sources") + " carry LICENSE and THIRD-PARTY-NOTICES")

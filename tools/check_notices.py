"""Check that third-party licence notices travel with DynamisMLKernels' sources and artifacts.

Without arguments it checks the source tree:
  - THIRD-PARTY-NOTICES carries llama.cpp's MIT copyright and permission notice;
  - every file derived from llama.cpp (src/main/metal and the generated kernels-metal/) carries it too;
  - the build copies LICENSE and THIRD-PARTY-NOTICES into every jar's META-INF.
With --jar JAR..., it checks built jars (scripts/package-release.py runs it on the release):
  - each has META-INF/LICENSE and META-INF/THIRD-PARTY-NOTICES equal to the repository's files;
  - every kernels-metal/*.metal entry carries the notice.
"""
import argparse
from pathlib import Path
import sys
import zipfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
COPYRIGHT = "Copyright (c) 2023-2026 The ggml authors"
PERMISSION = ("The above copyright notice and this permission notice shall be included in all\n"
              "copies or substantial portions of the Software.")
METAL_SOURCES = ROOT / "dynamis-ml-kernels-gpu/src/main/metal"
METAL_KERNELS = ROOT / "dynamis-ml-kernels-gpu/src/main/resources/org/dynamisengine/nn/gpu/primitives/kernels-metal"


def carries_notice(text):
    # source comments prefix each line with "//   "; compare the words only
    words = " ".join(line.lstrip("/ ").strip() for line in text.splitlines())
    return " ".join(COPYRIGHT.split()) in words and " ".join(PERMISSION.split()) in words


def check_sources():
    problems = []
    notices = ROOT / "THIRD-PARTY-NOTICES"
    if not notices.is_file() or not carries_notice(notices.read_text(encoding="utf-8")):
        problems.append("THIRD-PARTY-NOTICES is missing llama.cpp's MIT notice")
    derived = sorted(METAL_SOURCES.glob("*.metal")) + sorted(METAL_KERNELS.glob("*.metal"))
    if not derived:
        problems.append("no llama.cpp-derived Metal files found")
    problems += [f"{f.relative_to(ROOT)} does not carry llama.cpp's MIT notice"
                 for f in derived if not carries_notice(f.read_text(encoding="utf-8"))]
    pom = ET.parse(ROOT / "pom.xml").getroot()
    shipped = {i.text for r in pom.findall(".//{*}resource") if (r.findtext("{*}targetPath") or "") == "META-INF"
               for i in r.findall(".//{*}include")}
    problems += [f"pom.xml does not copy {name} into META-INF" for name in ("LICENSE", "THIRD-PARTY-NOTICES") if name not in shipped]
    return problems


def check_jars(jars):
    problems = []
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
            for entry in sorted(n for n in names if "/kernels-metal/" in n and n.endswith(".metal")):
                if not carries_notice(z.read(entry).decode("utf-8")):
                    problems.append(f"{Path(jar).name}: {entry} does not carry llama.cpp's MIT notice")
    return problems


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--jar", nargs="+", help="check built jars instead of the source tree")
    args = parser.parse_args()
    found = check_jars(args.jar) if args.jar else check_sources()
    if found:
        sys.exit("Licence notices:\n  " + "\n  ".join(found))
    print("Licence notices: " + (f"{len(args.jar)} jars" if args.jar else "sources") + " carry LICENSE and THIRD-PARTY-NOTICES")

"""Check the surefire reports that one Maven run wrote (CI conformance; guards fail closed).

A filtered run (-Dtest=... -Dsurefire.failIfNoSpecifiedTests=false) that matches nothing passes Maven with 0 tests, and
the reports of an earlier run stay in place. So a report counts only if it is newer than MARKER, a file the caller
touches just before the run; anything missing, stale or unparsable is a failure.

usage: check_surefire_run.py MARKER SUITE [SUITE ...]   every named suite (simple class name) has a fresh report with
                                                          executed tests (tests - skipped) > 0 and no failures or errors
       check_surefire_run.py MARKER --all               the fresh reports together: at least one, executed tests > 0,
                                                          no failures or errors
"""
import sys
from pathlib import Path
from xml.etree import ElementTree as ET

REPORTS = Path("dynamis-ml-kernels-gpu/target/surefire-reports")


def counts(report):
    """(tests, skipped, failures, errors) of one surefire report."""
    suite = ET.parse(report).getroot()
    if suite.tag != "testsuite":
        raise ValueError(f"root element is <{suite.tag}>, not <testsuite>")
    return tuple(int(suite.get(key, "")) for key in ("tests", "skipped", "failures", "errors"))


def main(argv):
    if len(argv) < 2:
        sys.exit(__doc__)
    marker, wanted = Path(argv[0]), argv[1:]
    if not marker.is_file():
        sys.exit(f"surefire check: marker {marker} is missing")
    since = marker.stat().st_mtime_ns
    fresh = sorted(p for p in REPORTS.glob("TEST-*.xml") if p.stat().st_mtime_ns > since)
    problems, lines = [], []
    if wanted == ["--all"]:
        total = [0, 0, 0, 0]
        for report in fresh:
            try:
                total = [a + b for a, b in zip(total, counts(report))]
            except (ET.ParseError, ValueError) as e:
                problems.append(f"{report.name}: unparsable ({e})")
        tests, skipped, failures, errors = total
        lines.append(f"{len(fresh)} fresh reports: {tests} tests, {skipped} skipped, {failures} failures, {errors} errors")
        if not fresh:
            problems.append(f"no report in {REPORTS} was written by this run")
        elif tests - skipped <= 0 or failures or errors:
            problems.append(lines[-1])
    else:
        for name in (w.split("#", 1)[0] for w in wanted):
            matches = [p for p in fresh if p.name.endswith(f".{name}.xml")]
            if len(matches) != 1:
                problems.append(f"{name}: {len(matches)} reports written by this run (expected 1)")
                continue
            try:
                tests, skipped, failures, errors = counts(matches[0])
            except (ET.ParseError, ValueError) as e:
                problems.append(f"{name}: unparsable report {matches[0].name} ({e})")
                continue
            lines.append(f"{name}: {tests} tests, {skipped} skipped, {failures} failures, {errors} errors")
            if tests - skipped <= 0 or failures or errors:
                problems.append(lines[-1])
    for line in lines:
        print("surefire check: " + line)
    if problems:
        sys.exit("surefire check failed:\n  " + "\n  ".join(problems))


if __name__ == "__main__":
    main(sys.argv[1:])

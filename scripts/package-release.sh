#!/bin/sh
# Build and test DynamisMLKernels, then stage its artifacts as a downloadable Maven repository for a GitHub release
# (target/release). Pass -Dmaven.repo.local=... to build against an isolated repository with the verified bundles.
set -eu
repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$repo"
version=$(python3 -c 'import xml.etree.ElementTree as E; print(E.parse("pom.xml").getroot().find("{*}version").text)')
rm -rf "$repo/target/release"
mvn clean deploy -DdeployAtEnd=true "-DaltDeploymentRepository=github-release::file://$repo/target/release/repository" "$@"
python3 scripts/package-release.py "$version" "$repo/target/release/repository"

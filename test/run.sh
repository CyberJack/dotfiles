#!/usr/bin/env bash
#
# Test install.sh in clean containers for every supported Linux distribution.
#
#   test/run.sh                 test all distributions
#   test/run.sh fedora:latest   test only the given image(s)
#
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

images=("$@")
[[ ${#images[@]} -gt 0 ]] || images=(archlinux:latest debian:stable fedora:latest)

failed=()
for image in "${images[@]}"; do
    echo "==> ${image}"
    platform=()
    # The official Arch image is only published for x86-64; emulate it on ARM hosts.
    [[ "${image}" == archlinux* ]] && platform=(--platform linux/amd64)
    if ! docker build --no-cache --progress=plain ${platform[@]+"${platform[@]}"} --build-arg "BASE=${image}" -f test/Dockerfile .; then
        failed+=("${image}")
    fi
done

if [[ ${#failed[@]} -gt 0 ]]; then
    echo "Failed: ${failed[*]}" >&2
    exit 1
fi
echo "All distributions passed."

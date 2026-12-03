#!/usr/bin/env bash
#
# Test install.sh in clean containers for every supported Linux distribution.
#
#   test/run.sh                 test all distributions
#   test/run.sh fedora:latest   test only the given image(s)
#
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

# The official Arch image is x86-64 only; on ARM hosts use an Arch Linux ARM
# image (rebuilt monthly). lsiobase/arch:arm64v8-latest also works and, as it
# lacks /etc/os-release, tests the installer's package manager fallback.
case "$(uname -m)" in
    arm64|aarch64) arch_image=ogarcia/archlinux:devel ;;
    *)             arch_image=archlinux:latest ;;
esac

images=("$@")
[[ ${#images[@]} -gt 0 ]] || images=("${arch_image}" debian:stable fedora:latest)

failed=()
for image in "${images[@]}"; do
    echo "==> ${image}"
    if ! docker build --no-cache --progress=plain --build-arg "BASE=${image}" -f test/Dockerfile .; then
        failed+=("${image}")
    fi
done

if [[ ${#failed[@]} -gt 0 ]]; then
    echo "Failed: ${failed[*]}" >&2
    exit 1
fi
echo "All distributions passed."

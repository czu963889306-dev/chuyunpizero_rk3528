# Shared by the standalone build targets. Never reuse an old output directory.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
export LC_ALL=C
release=6.1.172-rk3528-69
out=$(realpath -m -- "${1:?supply a new output directory}")
if [[ -e "$out" || -L "$out" || "$out" =~ [[:space:]] ]]; then
    echo "Choose a new output directory without spaces: $out" >&2
    exit 1
fi
mkdir -p -- "$(dirname -- "$out")"
scratch=$(mktemp -d /tmp/rk3528.XXXXXXXX)
trap 'rm -rf -- "$scratch"' EXIT
mkdir "$scratch/result"

#!/bin/bash
# Resolve a new offline package set using isolated, signed Jammy APT indexes.
source "$(dirname -- "$0")/common.sh"
[[ $(uname -m) == aarch64 ]] || { echo 'Use an ARM64 Ubuntu build host.' >&2; exit 1; }
cd "$root/rootfs"
sha256sum --quiet -c inputs.sha256
mkdir -p "$scratch"/{empty,lists/partial,archives/partial}
# Let the APT download worker traverse its private package directory.
chmod 711 "$scratch"
tar -xOf inputs/ubuntu-base-22.04.5-base-arm64.tar.gz var/lib/dpkg/status > "$scratch/status"
tar xf inputs/jammy-arm64-debs.tar -C "$scratch"
cp sources.list packages "$scratch/"
cd "$scratch"
export APT_CONFIG=$scratch/apt.conf
cat > "$APT_CONFIG" <<CONF
Dir::Etc::parts "$scratch/empty";
Dir::Etc::main "/dev/null";
Dir::Etc::sourcelist "$scratch/sources.list";
Dir::Etc::sourceparts "$scratch/empty";
Dir::State::lists "$scratch/lists";
Dir::State::status "$scratch/status";
Dir::State::extended_states "$scratch/extended_states";
Dir::Cache "$scratch";
Dir::Cache::archives "$scratch/archives";
Acquire::Languages "none";
Acquire::Retries "2";
Acquire::ForceHash "sha256";
CONF
apt-get -o APT::Update::Error-Mode=any update
apt-get --print-uris --no-install-recommends -y install $(cat packages) '?upgradable' > uris
python3 - <<'PY'
import concurrent.futures, hashlib, re, shlex, subprocess
from pathlib import Path
from urllib.parse import urlsplit

def fetch(line):
    url, _, size, field = shlex.split(line)
    name = Path(urlsplit(url).path).name
    if not (url.startswith("https://") and re.fullmatch(r"SHA256:[0-9a-f]{64}", field)
            and name.endswith(".deb")):
        raise ValueError(line)
    digest = field[7:]
    path = Path("debs") / name
    def valid():
        return (path.is_file() and path.stat().st_size == int(size)
                and hashlib.sha256(path.read_bytes()).hexdigest() == digest)
    if not valid():
        subprocess.run(["curl", "-fsSL", "--proto", "=https", "--retry", "3",
                        "--max-time", "180", url, "-o", str(path)], check=True)
    if not valid():
        raise ValueError(name)
    return url, digest, path

rows = [x for x in Path("uris").read_text().splitlines() if x.startswith("'")]
if not rows:
    raise SystemExit("Empty APT plan")
with concurrent.futures.ThreadPoolExecutor(6) as pool:
    packages = sorted(pool.map(fetch, rows))
with open("result/packages.lock", "w") as lock, open("selected", "w") as files:
    for url, digest, path in packages:
        print(digest, url, file=lock)
        print(path, file=files)
PY
tar --owner=0 --group=0 --mtime=@0 -cf result/jammy-arm64-debs.tar -T selected
cp packages sources.list result/
(cd result && sha256sum packages sources.list packages.lock jammy-arm64-debs.tar > SHA256SUMS)
mv -T result "$out"
echo "New package set: $out"

#!/usr/bin/env bash
# Checks the pins in tools.lock against what upstream publishes for them, on
# every CI run, so that a pin is never trusted only because it was typed in:
#   trivy   Sigstore signature of the pinned archive, signer restricted to
#           the trivy repository's own workflows at that release's tag (the
#           March 2026 compromise is why; see README)
#   helm    the SHA-256 that get.helm.sh publishes next to the archive
#   cosign  the SHA-256 in the release's cosign_checksums.txt
# The other tools are checked when their pin changes (README), not here.
# Needs network access to GitHub, get.helm.sh and the Sigstore trust root.
#   bash verify-upstream.sh [LOCK]
set -uo pipefail
cd "$(dirname "$0")"
lock=${1:-tools.lock}
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fail=0
. ./lib.sh
field() { awk -v n="$1" -v f="$2" '$1 == n { print $f }' "$lock"; }

# cosign first: it checks trivy. Its own chain of trust starts at the
# release's checksum file, downloaded over TLS from GitHub.
url=$(field cosign 2) sha=$(field cosign 3)
want=$(curl -fsSL --retry 3 "$(dirname "$url")/cosign_checksums.txt" | awk -v f="$(basename "$url")" '$2 == f { print $1 }')
same cosign-checksum-file "$sha" "$want"
bash install.sh "$W/bin" "$lock" cosign >/dev/null || { echo "FAIL cosign install"; exit 1; }

url=$(field helm 2) sha=$(field helm 3)
want=$(curl -fsSL --retry 3 "$url.sha256sum" | awk '{ print $1 }')
same helm-get-helm-sh "$sha" "$want"

url=$(field trivy 2) sha=$(field trivy 3)
tag=$(basename "$(dirname "$url")")
curl -fsSL --retry 3 -o "$W/trivy.tgz" "$url" && curl -fsSL --retry 3 -o "$W/trivy.tgz.sigstore.json" "$url.sigstore.json"
same trivy-archive-is-the-pin "$(sha256sum "$W/trivy.tgz" | cut -d' ' -f1)" "$sha"
check trivy-sigstore-signature "$W/bin/cosign" verify-blob \
  --certificate-identity-regexp "^https://github\\.com/aquasecurity/trivy/\\.github/workflows/[^@]+@refs/tags/${tag//./\\.}\$" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --bundle "$W/trivy.tgz.sigstore.json" "$W/trivy.tgz"

if [ "$fail" = 0 ]; then echo "UPSTREAM PINS VERIFIED"; else echo "FAILED"; exit 1; fi

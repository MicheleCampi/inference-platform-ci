# inference-platform-ci

[![ci](https://github.com/MicheleCampi/inference-platform-ci/actions/workflows/ci.yml/badge.svg)](https://github.com/MicheleCampi/inference-platform-ci/actions/workflows/ci.yml) [![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/MicheleCampi/inference-platform-ci/badge)](https://scorecard.dev/viewer/?uri=github.com/MicheleCampi/inference-platform-ci)

Pinned tools and shared verification helpers for the CI of six repositories: [aws-ecs-delivery-platform](https://github.com/MicheleCampi/aws-ecs-delivery-platform), [eks-llm-inference-platform](https://github.com/MicheleCampi/eks-llm-inference-platform), [gke-llm-inference-platform](https://github.com/MicheleCampi/gke-llm-inference-platform), [llm-inference-platform](https://github.com/MicheleCampi/llm-inference-platform), [model-promotion-bridge](https://github.com/MicheleCampi/model-promotion-bridge) and [vllm-coldstart-operator](https://github.com/MicheleCampi/vllm-coldstart-operator). Each consumer pins a tag of this repository together with the commit that tag must resolve to, and its run fails if the tag resolves anywhere else: gke checks with `tag_is` from `lib.sh`, the others with the same comparison in their install or validate script.

| File | What it is |
|---|---|
| `tools.lock` | name, URL and SHA-256 of every tool the platform's CI downloads |
| `versions.env` | versions shared by more than one repository: the Kubernetes JSON schemas |
| `requirements.in` | direct Python dependencies: PyYAML, jsonschema |
| `requirements.lock` | generated from `requirements.in` by pip-compile, every hash pinned |
| `install.sh DEST LOCK [NAME...]` | downloads the named entries of a lock, verifies each SHA-256, installs them in DEST |
| `install-python.sh DEST REQS` | a venv in DEST with REQS installed, every hash checked |
| `lib.sh` | `pass`, `check`, `expect_reject`, `same`, `exit_code` and `tag_is`, sourced by the validate scripts |
| `verify-upstream.sh [LOCK]` | checks the trivy, Helm and cosign pins against what upstream publishes: trivy's Sigstore signature, signer restricted to its own release workflow at the pinned tag; Helm's and cosign's published checksum files. CI runs it on every push and pull request |
| `selftest.sh` | each helper and installer must accept what it should accept and reject what it should reject, for the reason named |

Run the self-test with `bash selftest.sh` (bash, curl, git, python3 and network access; Linux amd64). CI runs it on every push and pull request, then lints the workflow with the pinned actionlint.

## Updating a pin

Change the URL and the hash together, after checking the hash against the upstream release's own checksum file; tag a new version; then move each consumer to the new tag and commit, one pull request each.

Python dependencies: edit `requirements.in`, then regenerate the lock with pip-tools 7.6.2 and Python 3.12 (the Python of the `ubuntu-24.04` runner):

    pip-compile --generate-hashes --allow-unsafe --no-strip-extras --output-file requirements.lock requirements.in

## Versions on 12 December 2026 (v0.7.0)

trivy 0.77.0 (signature verified, below), Helm 4.3.3, and cosign 3.1.6 as a
pinned tool. Each pin is now checked against upstream on every CI run, not
only once by hand when it changes: `verify-upstream.sh`, job `upstream`. That
job also has to reject a lock with an altered Helm pin. The Helm 4.3.3 hash
was read from `get.helm.sh`'s own `.sha256sum` file by that job, on the pull
request that pinned it.

## Versions on 6 December 2026 (v0.6.0)

Moved to the current releases, each hash checked against the release's own
checksum file before pinning: terraform 1.17.3 (`SHA256SUMS`), Helm 4.3.2 (the
pin the operator's CI already verified), yq 4.54.3, kustomize 5.8.3, mimirtool
3.2.7. Kubernetes JSON schemas 1.37.3 (the clusters run 1.37 since 5 December).
Not moved: trivy stays at 0.76.2 until 0.77.0's Sigstore signature is checked as
below (from a machine where the Sigstore trust root is reachable);
kubeconform 0.8.0, gitleaks 8.30.1 and actionlint 1.7.12 are current.

## trivy: signature verified before pinning

Since v0.7.0 the check below runs in CI on every push and pull request
(`verify-upstream.sh`), with the cosign pinned in `tools.lock`: first run for
0.77.0 on 2026-12-12, `PASS trivy-sigstore-signature`, archive SHA-256
`c9504e6ff8184b91e8e7266c84ad8538f76347f1e5488e07cb083855883cd9a6`, equal to the
release's `trivy_0.77.0_checksums.txt`. The text below is the original manual
check of 0.76.2.

The Trivy ecosystem was compromised in March 2026 (advisory "Trivy ecosystem
supply chain temporarily compromised": malicious binary v0.69.4, hijacked tags
of `trivy-action` and `setup-trivy`). So trivy is installed here as the release
binary, never through those actions, and its pin was set only after checking
the Sigstore signature, with the signer restricted to the trivy repository and
the release tag (the advisory accepts any `aquasecurity/` workflow):

    T=https://github.com/aquasecurity/trivy/releases/download/v0.76.2
    for f in trivy_0.76.2_Linux-64bit.tar.gz trivy_0.76.2_checksums.txt; do
      curl -fsSLO "$T/$f" && curl -fsSLO "$T/$f.sigstore.json"
      cosign verify-blob \
        --certificate-identity-regexp '^https://github\.com/aquasecurity/trivy/\.github/workflows/[^@]+@refs/tags/v0\.76\.2$' \
        --certificate-oidc-issuer https://token.actions.githubusercontent.com \
        --bundle "$f.sigstore.json" "$f"
    done
    grep ' trivy_0.76.2_Linux-64bit.tar.gz$' trivy_0.76.2_checksums.txt

Result on 14/11/2026: both `Verified OK`; signer
`https://github.com/aquasecurity/trivy/.github/workflows/reusable-release.yaml@refs/tags/v0.76.2`;
signed 2026-11-05 12:47:20 UTC; SHA-256
`bc0fc726e017b8927a62b2d3531d7a84ee01769daf5c99ed866dced54089fdbf`, equal to the
signed checksum file and to `tools.lock`. v0.76.2 is outside every range in the
trivy security advisories (the latest fixes are in v0.72.0).

Limit: cosign v3.1.4 itself was checked only against the SHA-256 in its own
release (`cosign_checksums.txt`), downloaded over TLS from GitHub; that is
where this chain of trust starts.

## kustomize: checksum verified before pinning

kustomize v5.8.3 (current release, 6 December 2026) builds the overlays a
platform keeps over a vendored upstream manifest, so CI can scan exactly what
is applied. The release publishes no signature: the SHA-256 in `tools.lock`
was checked against the release's `checksums.txt` and against an independent
download of `kustomize_v5.8.3_linux_amd64.tar.gz`.

## mimirtool: checksum verified before pinning

mimirtool 3.2.7 (release `mimir-3.2.7`) loads the platform's Prometheus-format
alert rules into Grafana Cloud as Grafana-managed rules, through Grafana's
`/api/convert/` endpoint with `rules sync --concurrency 1`, as the Grafana
documentation "Import data source-managed rules to Grafana-managed rules"
describes. The SHA-256 in `tools.lock` was checked against the release's own
`mimirtool-linux-amd64-sha-256` file before pinning.

Only the `version` command calls the GitHub API to look for a newer release
(`version.CheckLatest` in `cmd/mimirtool/main.go`); the self-test therefore
checks the binary with `rules lint`, which runs offline, on a valid file and on
an invalid one that must be rejected.

# Security policy

## Reporting a vulnerability

Please report security issues privately, through GitHub's
[private vulnerability reporting](https://github.com/MicheleCampi/inference-platform-ci/security/advisories/new)
for this repository, not in a public issue or pull request.

Include what is affected (a pin in `tools.lock`, the installers or the helpers), the version or commit, how to reproduce
it, and the impact you see. One maintainer reads these reports:

- acknowledgement within 3 working days (CET);
- a first assessment, with severity and next steps, within 10 working days;
- a fix or mitigation released as soon as it is ready, with a GitHub
  security advisory that credits the reporter unless they prefer otherwise.

Please allow up to 90 days before public disclosure, or less once a fix is
released.

## Supported versions

The latest tag (v0.7.0 on 2026-12-12). Consumers pin a tag together with the commit it must resolve to.

## How this repository is kept

- Every third-party action and image is pinned by commit SHA or digest;
  tool pins are checked against upstream on every CI run (`verify-upstream.sh`: trivy's Sigstore signature, Helm's and cosign's checksum files).
- The [OpenSSF Scorecard](https://scorecard.dev/viewer/?uri=github.com/MicheleCampi/inference-platform-ci)
  of this repository is published on every push to `main` and weekly.


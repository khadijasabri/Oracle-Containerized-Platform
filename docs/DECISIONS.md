# Decision and Problem Log

| ID | Date | Type | Description | Rationale / Action |
|----|------|------|-------------|--------------------|
| D-01 | 2026-12-02 | Decision | Project carried out individually | Confirmed by the supervising professor |
| D-02 | 2026-12-02 | Decision | Image: Oracle AI Database 26ai Free, Full variant, tag 23.26.3.0 pinned | Official registry image; Lite rejected because it lacks RMAN and Data Pump; pinned tag for reproducibility |
| D-03 | 2026-12-02 | Decision | Host port 1522 instead of 1521 | 1521 is used by the existing oracle19c container, which is left untouched |
| D-04 | 2026-12-02 | Decision | Existing Oracle 19c SE2 not reused | Project requires Oracle Free; the 19c image was built locally from manually downloaded binaries, so it is not reproducible |
| D-05 | 2026-12-02 | Finding | Registry documentation: setup scripts do not run when the prebuilt database is reused | Use idempotent scripts in the startup directory; to be verified by a real test |
| P-01 | 2026-12-02 | Observation | Measure-Command hides docker pull progress | Run docker pull without Measure-Command to see progress |

## Measured indicators (real values)

| Indicator | Value | Date |
|-----------|-------|------|
| First image pull duration (network dependent) | 39 min 27 s | 2026-12-02 |
| Image size on disk (unpacked) | 13.8 GB | 2026-12-02 |
| Image digest (pinned reference) | sha256:f988b0c04c4c386cd306a2a914c0d7a9702d83acc31b064a28ad8eb6278a8fba | 2026-12-02 |

## Docker cleanup (2026-12-02)

Command: docker builder prune -a (build cache only; no image, container or volume removed).
Result: build cache 6.155 GB -> 0; images 49.37 GB -> 29.24 GB; oracle19c still Up (healthy); image free:23.26.3.0 still present.
Note: this explains the difference with the baseline screenshot 01-environment-check.png, taken before the cleanup.

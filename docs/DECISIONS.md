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

## Baseline before Project 20 deployment (2026-12-02, evidence: docs/screenshots/01-environment-check.png)

Values below were measured before the Docker cleanup described above.

| Resource | Value |
|----------|-------|
| Docker Engine / Compose | 28.5.1 / v2.40.3-desktop.1 |
| Git | 2.49.0.windows.1 |
| CPUs / memory available to Docker | 8 / 8,245,645,312 bytes (about 7.7 GiB) |
| Free disk space C: / D: | 49.6 GB / 457.6 GB |
| Docker images (4) | 49.37 GB |
| Docker volumes (1, oracle19c-data) | 4.251 GB |
| Docker build cache | 6.155 GB |
| Existing container oracle19c | Up, healthy, port 1521, left untouched |

## Findings from the first deployment (2026-12-03)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-05 (verified) | Finding | With a new named volume, the startup canary ran after "DATABASE IS READY TO USE!"; the setup canary did not run | docs/screenshots/07-init-scripts-test.png |
| D-06 | Decision | Admin password supplied as a Compose secret (file /run/secrets/oracle_pwd) built from the ORACLE_PWD variable of .env | docker-compose.yml |
| D-07 | Finding | Archived redo logs are written under dbs, a symbolic link into the volume (/opt/oracle/oradata/dbconfig/FREE/dbs) | docs/screenshots/08b-archivelog-and-secret.png |
| A5 check | Verified | Password value absent from docker inspect; ORACLE_PWD value length is 0 in both container and image configuration | docs/screenshots/08b-archivelog-and-secret.png |
| P-02 | Observation | One ORA-01017 on a first login attempt, then successful logins with the same command; cause not established | terminal history |

| Indicator | Value |
|-----------|-------|
| Time from "docker compose up" to healthy (first start, 5 s polling) | 28 s |
| Container memory about 11 s after start (instant value, not an average) | 2.522 GiB |
| Database log mode / force logging | ARCHIVELOG / YES |

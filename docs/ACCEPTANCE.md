# Acceptance matrix

Status of every requirement of Project 20 and of the general project guidelines, with the evidence in this
repository. Status date: 2026-12-12. IDs (D, T, O, L, P, E, V, G, R, A) refer to the entries of
`docs/DECISIONS.md`; screenshots are in `docs/screenshots/` and raw outputs in `docs/test-results/`.

Status values:

- **Proven**: tested, with evidence.
- **Proven with limits**: tested, but the limits listed in the last column apply.
- **Partial**: some of the requirement is covered.
- **Not done**: no evidence yet.

## 1. Acceptance criteria of Project 20

| Criterion | Status | Evidence | Limits |
|---|---|---|---|
| A1. The database starts correctly | Proven | T-06, T-20, T-31; `docs/screenshots/06-first-startup.png`, `docs/screenshots/16-healthcheck-readiness.png`, `docs/screenshots/30b-clean-clone-deploy.png` | Time to healthy varies from 10.8 s to 52 s, cause of the spread not established (O-02, O-22, T-35, T-36); the 117 s of the loss test count from the start of down -v (O-49) |
| A2. Application connections work | Proven with limits | T-10, T-17, T-18, T-24, T-25, T-20; `docs/screenshots/22-app-run.png`, `docs/screenshots/29b-sqlcl-connection.png`, `docs/screenshots/29c-sqlcl-scripted-test.png`, `docs/screenshots/31a-sqlcl-via-compose.png`, `docs/screenshots/31b-published-port-login.png` | The published port was tested from a container through host.docker.internal; a client installed on Windows was not tested (O-25) |
| A3. Data persists after container recreation with the volume preserved | Proven | T-09, T-29, T-16; `docs/screenshots/19a-persistence-before.png`, `docs/screenshots/19b-persistence-stop-down.png`, `docs/screenshots/20-persistence-after.png`, `docs/screenshots/33a-persistence-script.png` | The manual test covers a clean stop only (L-03); an abrupt kill is covered separately (T-31) |
| A4. Configuration is reproducible | Proven with limits | T-20, T-21, T-23; `docs/screenshots/30a1-clean-clone-setup.png`, `docs/screenshots/30b-clean-clone-deploy.png`, `docs/screenshots/30c-clean-clone-tests.png`, `docs/test-results/clean-clone-transcript.txt` | Same machine, images already downloaded, README not yet followed by another person (L-13); a final test following the README to the letter is planned |
| A5. Secrets are not embedded in the image | Proven | D-06, T-11, T-23; `docs/screenshots/05-env-ignored.png`, `docs/screenshots/08b-archivelog-and-secret.png`, `docs/screenshots/21b-app-secret-check.png` | The passwords live in the local `.env` of the host, which is not versioned |

## 2. Technical specifications of Project 20

| Specification | Status | Evidence | Limits |
|---|---|---|---|
| Automated container initialization | Proven | D-08, D-09, T-03, T-05, G-01 (closed); `docs/screenshots/13-tables-and-seed-data.png`, `docs/screenshots/15-seed-idempotent.png`, `docs/screenshots/28b1-incident-loss-and-rebuild.png` | A defect of the first version (the GRANT never executed) was found and fixed (P-03, `docs/screenshots/12a-grant-bug-before.png`, `docs/screenshots/12b-grant-bug-after.png`) |
| Persistent database storage | Proven | A3 above, D-07 | Archived redo logs are in the volume and are lost with it (L-11) |
| Configurable connections | Proven with limits | T-21, T-25; `docs/screenshots/30a2-clean-clone-setup.png`, `docs/screenshots/31b-published-port-login.png` | Tested on one machine with port 1522 and 1523 |
| Startup verification | Proven with limits | D-10, T-06, T-07, T-08, D-25, T-26, T-27, T-28; `docs/screenshots/17-healthcheck-ordering.png`, `docs/screenshots/32a-health-check-ok.png`, `docs/screenshots/32b-health-check-marker.png`, `docs/screenshots/32c-health-check-stopped.png` | Strict order of the marker and the healthy status not proven at this resolution (T-06); Docker lags behind a repair (O-26) |
| Isolated services | Proven with limits | T-32, T-33, T-34; `docs/screenshots/35a-network-isolation.png`, `docs/screenshots/35b-network-isolation-ip.png` | One machine only, mechanism of the block not examined (O-41, L-18) |
| Documented recovery procedures | Proven with limits | D-20, D-21, T-14, T-15, T-16, T-31; `docs/screenshots/26a-backup-script-run.png`, `docs/screenshots/27-restore-script-dryrun.png`, `docs/screenshots/28c-incident-restore.png`, README section "Backup and recovery" | Logical export of one schema only, RMAN not tested (L-11); backups started by hand, no schedule or retention (L-07, L-10); no automatic detection or restart (L-17) |

## 3. Requirements of the general guidelines

| Requirement | Status | Evidence | Limits |
|---|---|---|---|
| Architecture and design diagrams | Partial | ASCII architecture in `README.md` | Technical architecture, deployment and sequence diagrams not drawn yet |
| Automation and code quality | Proven | `scripts/backup.sh`, `scripts/restore.sh`, `scripts/health-check.sh`, `scripts/persistence-test.sh`, `init/startup/01-init-platform.sh`, `init/sql/99-verify-init.sql`, `tests/sqlcl-run.sh` | Scripts were run by hand, no CI |
| Least privilege | Proven | D-18, T-01, D-09; `docs/screenshots/10-least-privilege-test.png` | The SQLcl image runs as root (L-12) |
| Credentials and connection parameters secured | Proven | A5 above | None beyond A5 |
| Log important operations | Partial | PLATFORM-INIT lines, `docs/test-results/backup-log-2026-12-05.txt`, `docs/DECISIONS.md` | No database auditing |
| Oracle licensing and terms of use | Partial | E-02, README section "License and references" | To be developed in the report |
| Test data only | Proven | `init/sql/03-insert-data.sql` (fictitious customers and orders) | None |
| Separate environments | Partial | T-21 (second copy with its own project name, port and volumes) | No development, test and production separation |
| Main security risks identified | Partial | O-25, L-12, L-17, L-18 | The risk analysis (for example local SYSDBA access through docker exec) is to be written in the report |
| Indicators defined before the tests | Partial | D-17 (RTO, RPO and integrity defined before the restore test) | Startup time, MTTD and MTTR were measured before a formal definition |
| Actual results supported by evidence | Proven with limits | T-07, T-08, T-16, T-28, T-31 and the table "Measured results" of `README.md` | Single runs; polling every 2 to 3 s |
| CPU, memory and storage consumption | Partial | Memory about 2.52 GiB shortly after start (`docs/screenshots/30b-clean-clone-deploy.png`), volume 4.69 GB, image 13.8 GB | No measure under load, instant values only |
| Comparison before and after the solution | Not done | None | Manual installation of oracle19c to be described step by step, without invented figures |
| At least one relevant incident | Proven | T-07, T-16, T-28, T-31 | Incidents are simulated or provoked, not spontaneous |
| Realistic business scenario | Partial | T-20 (a new developer clones the repository and gets a working database) | The demonstration scenario is to be written for the screencast |
| Individual project confirmed | Proven | D-01 | None |
| Acknowledgement of the use of AI tools | Not done | None | To be written in the report |

## 4. Deliverables

| Deliverable | Status | Evidence or plan |
|---|---|---|
| Technical report (PDF, 25 to 40 pages, English, 16 sections) | Not done | Written from this matrix and `docs/DECISIONS.md` |
| Presentation (12 to 15 slides, 10 minutes) | Not done | To be prepared after the report |
| Source code and executable scripts | Proven | `docker-compose.yml`, `init/`, `app/`, `scripts/`, `tests/` |
| Git repository with README and installation instructions | Proven with limits | `README.md`; diagrams, report and presentation still to add; history to review before any publication (L-14) |
| Persistence test reports | Proven | T-09, T-29, T-31 |
| Working demonstration: live (5 minutes) and screencast | Not done | Scenario and narration to be written; the long recovery is shown with a visible stopwatch and never presented as real time (R-02, R-03, A-01) |

## 5. Open items, in order

1. Architecture, deployment and sequence diagrams.
2. Before and after comparison: steps of the manual oracle19c installation against `docker compose up`, without invented measurements.
3. Repeated measurements: several start-ups with mean, minimum and maximum; CPU and memory under load.
4. RMAN, time-boxed, or keep the limit L-11 as declared.
5. Technical report, including security risks, licensing and the acknowledgement of AI tools.
6. Presentation and live demonstration designed to fit the time given.
7. Screencast: English voice-over, no titles, no subtitles.
8. Final test: follow the README to the letter on a clean clone; review the Git history before any public release (L-14).
9. Ask the professor whether the 10 minutes include the live demonstration and how the screencast is delivered (A-02).

# Acceptance matrix

Status of every requirement of Project 20 and of the general project guidelines, with the evidence in this
repository. Status date: 2026-12-18 (repository at commit `ae68607`). IDs (D, T, O, L, P, E, V, G, R, A) refer to the entries of
`docs/DECISIONS.md`; screenshots are in `docs/screenshots/` and raw outputs in `docs/test-results/`.

Status values:

- **Proven**: tested, with evidence.
- **Proven with limits**: tested, but the limits listed in the last column apply.
- **Partial**: some of the requirement is covered.
- **Not done**: no evidence yet.

## 1. Acceptance criteria of Project 20

| Criterion | Status | Evidence | Limits |
|---|---|---|---|
| A1. The database starts correctly | Proven | T-06, T-20, T-31, T-35, T-36; `docs/screenshots/06-first-startup.png`, `docs/screenshots/16-healthcheck-readiness.png`, `docs/screenshots/30b-clean-clone-deploy.png`, `docs/screenshots/36a-startup-measurements.png`, `docs/test-results/startup-measurements.csv` | Times to healthy are reported by series and are never merged: new volumes 28 s (first deployment) and 52 s (clean clone); kept volumes 18 to 38 s (6 single runs), then 10.8 to 27.3 s, mean 15.9 s (stop and start, 5 runs, T-35) and 23.9 to 25.1 s, mean 24.3 s (down and up, 5 runs, T-36). Cause of the spread not established (O-02, O-22). The 117 s of the loss test count from the start of down -v and are not a time to healthy (O-49) |
| A2. Application connections work | Proven with limits | T-10, T-17, T-18, T-24, T-25, T-20; `docs/screenshots/22-app-run.png`, `docs/screenshots/29b-sqlcl-connection.png`, `docs/screenshots/29c-sqlcl-scripted-test.png`, `docs/screenshots/31a-sqlcl-via-compose.png`, `docs/screenshots/31b-published-port-login.png` | The published port was tested from a container through host.docker.internal; a client installed on Windows was not tested (O-25) |
| A3. Data persists after container recreation with the volume preserved | Proven | T-09, T-29, T-16; `docs/screenshots/19a-persistence-before.png`, `docs/screenshots/19b-persistence-stop-down.png`, `docs/screenshots/20-persistence-after.png`, `docs/screenshots/33a-persistence-script.png` | The manual test covers a clean stop only (L-03); an abrupt kill is covered separately (T-31) |
| A4. Configuration is reproducible | Proven with limits | T-20, T-21, T-23; `docs/screenshots/30a1-clean-clone-setup.png`, `docs/screenshots/30b-clean-clone-deploy.png`, `docs/screenshots/30c-clean-clone-tests.png`, `docs/test-results/clean-clone-transcript.txt` | Same machine, images already downloaded, no reproduction by another person; the clone test was run without the README, so the commands were known to the tester (L-13) |
| A5. Secrets are not embedded in the image | Proven | D-06, T-11, T-23; `docs/screenshots/05-env-ignored.png`, `docs/screenshots/08b-archivelog-and-secret.png`, `docs/screenshots/21b-app-secret-check.png` | The passwords live in the local `.env` of the host, which is not versioned |

## 2. Technical specifications of Project 20

| Specification | Status | Evidence | Limits |
|---|---|---|---|
| Automated container initialization | Proven | D-08, D-09, T-03, T-05, G-01 (closed); `docs/screenshots/13-tables-and-seed-data.png`, `docs/screenshots/15-seed-idempotent.png`, `docs/screenshots/28b1-incident-loss-and-rebuild.png` | A defect of the first version (the GRANT never executed) was found and fixed (P-03, `docs/screenshots/12a-grant-bug-before.png`, `docs/screenshots/12b-grant-bug-after.png`) |
| Persistent database storage | Proven | A3 above, D-07 | Archived redo logs are in the volume and are lost with it (L-11) |
| Configurable connections | Proven with limits | T-21, T-25; `docs/screenshots/30a2-clean-clone-setup.png`, `docs/screenshots/31b-published-port-login.png` | Tested on one machine with port 1522 and 1523 |
| Startup verification | Proven with limits | D-10, T-06, T-07, T-08, D-25, T-26, T-27, T-28; `docs/screenshots/17-healthcheck-ordering.png`, `docs/screenshots/32a-health-check-ok.png`, `docs/screenshots/32b-health-check-marker.png`, `docs/screenshots/32c-health-check-stopped.png` | Strict order of the marker and the healthy status not proven at this resolution (T-06); Docker lags behind a repair (O-26). Single runs: MTTD 45 s (T-07); MTTR 19 s (T-08), not the 25 s printed on the screenshot (O-04) |
| Isolated services | Proven with limits | T-32, T-33, T-34; `docs/screenshots/35a-network-isolation.png`, `docs/screenshots/35b-network-isolation-ip.png` | One machine only, mechanism of the block not examined (O-41, L-18) |
| Documented recovery procedures | Proven with limits | D-20, D-21, T-14, T-15, T-16, T-31; `docs/screenshots/26a-backup-script-run.png`, `docs/screenshots/27-restore-script-dryrun.png`, `docs/screenshots/28c-incident-restore.png`, README section "Backup and recovery" | Logical export of one schema only, RMAN not tested (L-11); backups started by hand, no schedule or retention (L-07, L-10); no automatic detection or restart (L-17) |

## 3. Requirements of the general guidelines

| Requirement | Status | Evidence | Limits |
|---|---|---|---|
| Architecture and design diagrams | Proven | Five diagrams in `docs/architecture/`: `01-architecture.png`, `02-deployment.png`, `03-sequence-startup.png`, `04-sequence-recovery.png`, `05-activity-orchestrator.png`; checked against the repository (E-07) | PNG files only, the sources are not kept. Diagram 04 shows 117 s counted from the start of `down -v`: this is not a start-up time (O-49) |
| Automation and code quality | Proven | `scripts/backup.sh`, `scripts/restore.sh`, `scripts/health-check.sh`, `scripts/persistence-test.sh`, `init/startup/01-init-platform.sh`, `init/sql/99-verify-init.sql`, `tests/sqlcl-run.sh` | Scripts were run by hand, no CI |
| Least privilege | Proven | D-18, T-01, D-09; `docs/screenshots/10-least-privilege-test.png` | The SQLcl image runs as root (L-12) |
| Credentials and connection parameters secured | Proven | A5 above | None beyond A5 |
| Log important operations | Partial | PLATFORM-INIT lines, `docs/test-results/backup-log-2026-12-05.txt`, `docs/DECISIONS.md` | No database auditing |
| Oracle licensing and terms of use | Proven with limits | E-02, README section "License and references", report section 6.1 | The licence terms were not reviewed in detail; the report says so and states only what the author checked |
| Test data only | Proven | `init/sql/03-insert-data.sql` (fictitious customers and orders) | None |
| Separate environments | Partial | T-21 (second copy with its own project name, port and volumes) | No development, test and production separation |
| Main security risks identified | Proven with limits | O-25, L-12, L-17, L-18; report section 14.3 (table of risks and residual exposure, including local SYSDBA access through docker exec) | Qualitative analysis; no formal security audit |
| Indicators defined before the tests | Partial | D-17 (RTO, RPO and integrity defined before the restore test) | Startup time, MTTD and MTTR were measured before a formal definition |
| Actual results supported by evidence | Proven with limits | T-07, T-08, T-16, T-28, T-31, T-35, T-36 and the table "Measured results" of `README.md` | Most results are single runs polled every 2 to 3 s; the two repeated series are polled every 1 s (D-27) and have 5 runs each. Unexplained variations: O-02, O-22, O-46 (two stops of 111 s); whether `oracle19c` was stopped during the repeated runs is not confirmed (O-48) |
| CPU, memory and storage consumption | Partial | Memory: 2.522 GiB about 11 s after the first start (journal, first deployment) and 2.523 GiB on the clean clone, 27 s after start (`docs/screenshots/30b-clean-clone-deploy.png`); 1.98 to 2.41 GiB right after healthy over the 10 repeated runs and 2.13 to 2.15 GiB after recreation (T-36, `docs/test-results/startup-measurements.csv`); Docker limit 7.679 GiB; volume 4.69 GB; image 13.8 GB | Memory values are instant observations, not a benchmark under load. The only CPU value is one instant `docker stats` reading of 128.67 % on the clone during start-up (`30b`), which is not a measure of load; no CPU or memory measure under load |
| Comparison before and after the solution | Proven with limits | Report section 14.2 (qualitative comparison of the manual oracle19c installation with `docker compose up`) | Qualitative only: no setup time of oracle19c was ever measured, so no figure is given or invented |
| At least one relevant incident | Proven | T-07, T-16, T-28, T-31 | Incidents are simulated or provoked, not spontaneous |
| Realistic business scenario | Proven with limits | T-20 (a new developer clones the repository and gets a working database); report section 10.1; the demonstration video follows the same scenario | The video is delivered separately from the repository |
| Individual project confirmed | Proven | D-01 | None |
| Acknowledgement of the use of AI tools | Proven | Report section 3.5 and Appendix A | None |

## 4. Deliverables

| Deliverable | Status | Evidence or plan |
|---|---|---|
| Technical report (PDF, 25 to 40 pages, English, 16 sections) | Proven with limits | `report/Projet20_Sabri_Khadija.pdf`: 16 sections and appendices, 46 pages in total with the front matter and appendices (about 33 pages of body text); the 11 references were opened by the student on 2026-12-16 (R-05, `docs/REFERENCES.md`) | Not reviewed by the professor; evidence limits O-02/O-22, O-46, O-48 and T-06 are declared in the report |
| Presentation (12 to 15 slides, 10 minutes including questions, R-06) | Proven | `presentation/Project20-defense-final.pptx`: 12 presented slides and 1 hidden backup slide (deployment diagram), with speaker notes (about 6 minutes by word count); rehearsed aloud by the student before the defense | The duration of the rehearsals is not recorded in the repository |
| Source code and executable scripts | Proven | `docker-compose.yml`, `init/`, `app/`, `scripts/`, `tests/` |
| Git repository with README and installation instructions | Proven with limits | `README.md`; diagrams, report and presentation added in `ae68607`; the host and user names of `incident-transcript.txt` remain in the Git history (L-14) | The history was checked for the real passwords (none found); the file L-14 is kept as it is unless decided otherwise |
| Persistence test reports | Proven | T-09, T-29, T-31 |
| Working demonstration: video (OBS Studio or ApowerREC, English voice-over, 20 minutes maximum, R-07) | Proven with limits | Demonstration video recorded with OBS Studio on 2026-12-18 in a separate clone (project `oracle-clone`, port 1523) and delivered outside the repository (R-06, A-03). It shows the new-developer deployment, initialization and health check, application and SQLcl connections, persistence, the readiness-marker incident, the backup, and the loss of both volumes with the restore | The values on screen come from a new single run and differ from the report (the report values remain the reference); the long waits are shortened with a visible stopwatch and are never presented as real time (R-02) |

## 5. Remaining work

Documentary corrections (done; the evidence existed, only the text changed):

1. Diagram 04: the 117 s message is relabelled so that it cannot be read as a start-up time (O-49).
2. `README.md`: the time-to-healthy series are presented separately and the five diagrams are linked.
3. `docs/DECISIONS.md`: R-07 and O-48 clarified (entries are not erased).
4. `docs/REFERENCES.md`: added to the repository after the student's validation (R-05).
5. Presentation: slides 4, 8, 10 and the conclusion aligned with the evidence.

Deliverables: report, presentation, scripts, repository and demonstration video are complete. `incident-transcript.txt` (L-14) is kept as it is; the host and user names remain in the Git history and this is a declared limit.

Before delivery: build the final archive without `.env` and `.dmp` files and repeat the Git history check for credentials at the last commit (done at `ae68607`).

Declared limits, kept as limitations in the report:

- RMAN not tested (L-11); backups started by hand, no schedule or retention (L-07, L-10).
- No automatic detection or restart after a crash (L-17).
- No measure of CPU or load behaviour; memory values are observations.
- No reproduction by another person or on another machine (L-13).

Question A-03 (closed): according to the student, the professor answered that the video is not played during the 10-minute presentation.

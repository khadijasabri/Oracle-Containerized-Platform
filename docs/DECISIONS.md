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

## Findings from user initialization (2026-12-03)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-08 | Decision | Initialization split in two parts: a single shell orchestrator in init/startup (run by the image at every start) and SQL files in init/sql (not run by the image); application password read from a second Compose secret (app_user_pwd); canary scripts removed after proving D-05 | docker-compose.yml, init/ |
| V-01 | Verified | Prerequisites checked before writing the script: tablespace USERS exists in FREEPDB1 and is the default permanent tablespace; application user name read from .env | docs/screenshots/08c-init-prechecks.png |
| P-02 (updated) | Observation | ORA-01017 for pdbadmin at 20:17:44: cause not established. Three ORA-01017 for app_user between 21:33 and 21:35: password mistyped (reported by the student); the fourth attempt returned ORA-01045, which is only raised after successful authentication | terminal history |
| P-03 | Problem | The GRANT was never executed and the log still said "completed successfully": the SQL file had no final newline, so the EXIT line appended by the shell joined the last statement. Also, DBMS_OUTPUT messages were missing because ALTER SESSION SET CONTAINER resets session settings. Fix: newline forced after the file content; SET SERVEROUTPUT ON moved after the container switch. Both symptoms disappeared after the fix (applied together) | docs/screenshots/12a-grant-bug-before.png, 12b-grant-bug-after.png |
| P-04 | Observation | Listener warnings "TNS-12535 / ORA-3136 inbound connection timed out" at 21:34:50 and 21:37:16 on 127.0.0.1, during the period of interrupted login attempts; probable cause is abandoned password prompts, not demonstrated | docs/test-results/init-user.log |
| T-01 | Test passed | Least privilege: app_user cannot create users (ORA-01031) | docs/screenshots/10-least-privilege-test.png |
| T-02 | Test passed | Restart: init script replayed without error, application user not duplicated; password values absent from log and docker inspect | docs/screenshots/11-idempotence-restart.png |
| G-01 | Gap | The user creation branch of the corrected script has not yet run (the user already existed); to be tested on a new volume | planned |
| G-02 | Evidence note | The first automatic run (21:30:59, defective script version) is captured in docs/screenshots/09a-first-init-run-defective.png: 29 s start, log without the "application user created" line, existing application user. The privilege listing is cut off, so it does not prove the missing GRANT by itself (see 12a and 12b). A screenshot of the corrected script creating the user (09b) remains to be produced by the new-volume test | docs/screenshots/09a-first-init-run-defective.png |

| Indicator | Value |
|-----------|-------|
| Duration of the init script (log timestamps, 1 s resolution) | about 1 s (21:47:56 to 21:47:57) |
| Init finished by the first poll showing healthy (3 s polling, 29 s after up) | yes; relative order of init and healthy not resolved at this resolution |

## Findings from schema and seed data (2026-12-04)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| T-03 | Test passed | First run of 02, 03 and 99: 3 tables, 1 index, 5 customers and 8 orders loaded; 7 verification checks PASS | docs/screenshots/13-tables-and-seed-data.png |
| T-04 | Test passed | Application user queries: 5 customers, 8 orders, per-customer totals recomputed by hand and matching | docs/screenshots/14-app-user-queries.png |
| T-05 | Test passed | Second run: both MERGE report 0 rows, counts unchanged (5 and 8), verification passes | docs/screenshots/15-seed-idempotent.png |
| O-01 | Observation | CREATE TABLE IF NOT EXISTS prints "Table created." even when the table already exists; idempotence is proven by unchanged counts, not by this message | docs/screenshots/15-seed-idempotent.png |
| E-01 | Environment | Docker is reachable from WSL Ubuntu (wsl -e docker version returns 28.5.1) | terminal history |
| D-09 | Decision | 99-verify-init.sql raises an error (non-zero exit) when the user, privileges, tables or seed data are missing; it checks that no ANY privilege and no DBA role are granted | init/sql/99-verify-init.sql |

| Indicator | Value |
|-----------|-------|
| Init duration, first run (log timestamps, 1 s resolution) | about 3 s |
| Init duration, second run | about 1 s |

## Findings from the readiness marker (2026-12-04)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-10 | Decision | Health check now requires the image check AND the marker /tmp/platform-ready, created by the orchestrator only if all SQL scripts succeed; retries lowered from 10 to 3 | docker-compose.yml, init/startup/01-init-platform.sh |
| T-06 | Test passed (limited) | After --force-recreate, 7 polls (2 s): marker=False/health=starting six times, then marker=True/health=healthy; healthy never observed without the marker. First check exit=1 (22:07:59), first success started 0.34 s before init completion, so strict ordering is not proven at this resolution | docs/screenshots/17-healthcheck-ordering.png |
| O-02 | Observation | Time to healthy varies between runs: 28 s, 38 s and 23 s (single runs, 2-3 s polling); cause of the spread not established, repeated measurements needed | docs/DECISIONS.md |
| L-01 | Limitation | The marker is removed at the start of the orchestrator; after a plain "docker compose restart" the filesystem is kept, so a stale marker can exist until the init starts. --force-recreate gives a clean /tmp | init/startup/01-init-platform.sh |
| D-11 | Correction | The planned incident "remove a privilege and see unhealthy" does not apply: the health check detects a closed database or an incomplete initialization, not configuration drift | planning |

## Findings from the readiness marker incident test (2026-12-04)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| T-07 | Test passed | Marker removed in the running container: healthy for 43 s, unhealthy at 45 s (MTTD 45 s, polling every 2-3 s, single run); health check interval 15 s with 3 retries | docs/screenshots/18-marker-removal-incident-MTTD.png |
| T-08 | Test passed | Repair by re-running the orchestrator (VERIFY OK): healthy at 19 s on the last polling reading (MTTR about 19 s, single run); includes about 3 s of script run and the wait for the next 15 s check | docs/screenshots/18-marker-removal-incident-MTTR.png |
| O-03 | Observation | The container was not restarted by Docker while unhealthy (uptime 11 min since the 22:08 recreation); the restart policy acts on process exit, not on health status | terminal output, screenshot 18 MTTD |
| O-04 | Observation | The MTTR screenshot prints "MTTR (s): 25": that value includes the delay between the end of the loop and the next command; the loop reading (19 s) is the one to use | docs/screenshots/18-marker-removal-incident-MTTR.png |
| L-02 | Limitation | No automatic recovery: Docker marks the container unhealthy but does not restart it; the incident was simulated by deleting the marker, not a real database failure | planning |

## Persistence test (2026-12-04, acceptance criterion A3)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| T-09 | Test passed | Row app_events #1 written at 22:40:16, container stopped then removed (docker compose down, volume kept), new container created (ID 86e72b35ecc2 -> 3955e6a14c29); the same row was read back, customers=5, orders=8, VERIFY OK | docs/screenshots/19a-persistence-before.png, 19b-persistence-stop-down.png, 20-persistence-after.png |
| O-05 | Observation | Exit code 143 after docker compose stop is SIGTERM (128+15); logs show "ORACLE instance shut down." so the shutdown was clean | docs/screenshots/19b-persistence-stop-down.png |
| D-12 | Decision | stop_grace_period set to 120 s as a margin; measured clean stop was 4.5 s on a small database, not tested under load | docker-compose.yml |
| L-03 | Limitation | The test covers a clean stop only; an abrupt kill (crash) is not covered yet | planned incident test |

| Indicator | Value |
|-----------|-------|
| Clean stop duration (docker compose stop, single run) | 4.8 s |
| Time to healthy after container recreation, volume kept (2 s polling, single run) | 18 s |
| Volume size (docker system df -v, before the stop) | 4.69 GB |

## Python test application (2026-12-04, acceptance criterion A2)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-13 | Decision | Test application in a separate container (profile "app", started with docker compose run), connects to oracle-db:1521 over the Compose network, password read from the app_user_pwd secret file, non-root user, waits for the database through depends_on service_healthy | docker-compose.yml, app/ |
| D-14 | Decision | python-oracledb 26.2.0 (thin mode, no Oracle client): most recent version listed by pip index on 2026-12-04 | app/requirements.txt |
| T-10 | Test passed | First run (event_id 2, 23:04:50): connection on the first attempt, insert and read back, 5 customers, 8 orders, top customer Demo Cedar Telecom (3100), exit code 0. Screenshots were taken afterwards from the terminal history of the same session | docs/screenshots/21a-app-build.png, 22-app-run.png |
| T-11 | Test passed | A5 for the application image: password absent from image configuration and history (search target length 17, so not an empty string), image runs as appuser, size 228 MB. Taken after the first run (screenshot 21a does not contain these checks) | docs/screenshots/21b-app-secret-check.png |
| O-06 | Observation | Adding stop_grace_period recreated the database container; the volume was kept, data intact (identity counter continued: persistence row 1, application row 2) | docs/screenshots/22-app-run.png |
| O-07 | Observation | Logs written with ">" in PowerShell 5.1 are UTF-16 (first bytes 255,254), which git grep cannot search; password checks on first-startup.log and init-user.log were redone with Select-String: no password found, with positive controls returning True | terminal output |
| L-04 | Limitation | The base image is referenced by tag (python:3.12-slim), not by digest; the digest resolved at build time was sha256:5b5fe805d367f8f5a359ded6ab2652b7f9a206453ee6ee789c0045ba6ec15016 | docs/screenshots/21a-app-build.png |

## Backup storage preparation (2026-12-05)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-15 | Decision | Separate named volume oracle-backup mounted on /backup, so that a loss of oracle-data does not destroy the backups | docker-compose.yml |
| D-16 | Decision | One-shot service backup-init (root, no network) gives /backup to oracle:oinstall; oracle-db depends on it with service_completed_successfully; the permission fix is automated instead of manual, for reproducibility | docker-compose.yml, docs/screenshots/24-backup-volume-permissions.png |
| T-12 | Test passed | expdp, impdp and rman exist in the image; /backup was root-owned (cannot be written by oracle) before the fix; after the fix: oracle:oinstall and write-ok | docs/screenshots/23-backup-volume-and-tools.png, 24-backup-volume-permissions.png |
| O-08 | Observation | The 46 s to healthy measured at the volume addition includes stopping the old container and recreating it; not comparable to the 18-38 s startup readings | docs/screenshots/23-backup-volume-and-tools.png |
| O-09 | Observation | On the run that added backup-init, the database container was not recreated (already running), so the start order backup-init then oracle-db was not exercised; to be tested on a clean clone | docs/screenshots/24-backup-volume-permissions.png |
| O-10 | Observation | A local connection to the PDB without password works with: docker exec -e ORACLE_PDB_SID=FREEPDB1 ... sqlplus "/ as sysdba" (CON_NAME = FREEPDB1) | docs/screenshots/24-backup-volume-permissions.png |
| L-05 | Limitation | docker compose down -v removes every declared volume, including oracle-backup; a Docker volume is not an independent copy. A third copy outside Docker (./backups on the host) is required | planned |

## First Data Pump export (2026-12-05)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-17 | Decision | Indicator targets defined BEFORE the restore test: RTO 10 min or less (volume destroyed to data restored and verified); RPO 24 h maximum (on-demand backups); integrity 100 percent (row counts and file checksum). The earlier measurements (startup time, MTTD, MTTR) were taken before this formal definition | docs/DECISIONS.md |
| D-18 | Decision | The export runs as the application user (least privilege): exporting one's own schema needs no administrator account, and a compromised backup script cannot reach more than that schema | init/sql/04-create-backup-directory.sql |
| D-19 | Decision | The Data Pump DIRECTORY object backup_dir (/backup) is created by an idempotent init script (CREATE OR REPLACE) | init/sql/04-create-backup-directory.sql, docs/screenshots/25a-datapump-directory.png |
| P-05 | Problem | expdp app_user@//localhost:1521/FREEPDB1 returned UDE-00002 without asking for a password and wrote nothing to /backup; the account was OPEN and tnsping worked; the form app_user@FREEPDB1 worked immediately. Cause not proven (probably the connect string syntax) | terminal history |
| T-13 | Test passed | Manual schema export: ORDERS 8 rows, CUSTOMERS 5 rows, APP_EVENTS 2 rows, job successfully completed, /backup/manual_test.dmp | docs/screenshots/25b-datapump-manual-export.png |
| O-11 | Observation | The export job reported 1 min 43 s elapsed for three tiny tables; cause not established; to be re-measured with the automated script | docs/screenshots/25b-datapump-manual-export.png |

## Automated backup (2026-12-05)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-20 | Decision | backup.sh runs expdp as the application user; the password goes through a temporary parameter file (umask 077) deleted on exit, never on a command line; the dump is copied outside Docker to ./backups with a SHA-256 file; one line per operation is appended to backups/backup.log | scripts/backup.sh |
| T-14 | Test passed | backup.sh run twice: exit code 0, dumps of 516096 bytes (ORDERS 8, CUSTOMERS 5, APP_EVENTS 2 rows), sha256sum -c OK for both, temporary parameter file removed afterwards, no password in the console output or in the backup logs (positive control returned True). Expdp job 1 min 38 s and 1 min 31 s; whole script 114 s and 107 s | docs/screenshots/26a-backup-script-run.png, 26b-backup-script-checks.png, 25c-datapump-files.png |
| O-11 (updated) | Observation | The export takes about 1 min 30 s for three tiny tables; typing the password is not the cause (the script types none); cause not established | docs/screenshots/26a-backup-script-run.png |
| O-12 | Observation | First script run, with the 2>&1 redirection done on the PowerShell side, printed the output as red NativeCommandError text although the exit code was 0 and the files were correct; probable cause is PowerShell 5.1 handling of native stderr; the redirection is now done inside bash; the first screenshot was not kept | terminal history |
| L-06 | Limitation | backup.sh compares file sizes between container and host but computes the SHA-256 on the host copy only; a same-size corruption during the copy would not be detected | scripts/backup.sh |
| L-07 | Limitation | No retention policy: backups accumulate in ./backups and in the backup volume | planned |
| L-08 | Limitation | The backup is a logical export of one schema; users, grants and the DIRECTORY object are not in it and are rebuilt by the init scripts, so a restore needs an initialized platform first | to be tested |

## Restore script dry run (2026-12-05)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-21 | Decision | restore.sh refuses a dump whose SHA-256 does not match, copies the dump from the host into the backup volume (the host copy is the independent one), imports as the application user through a temporary parameter file, then compares the row count of every table with the export log | scripts/restore.sh |
| T-15 | Test passed (limited) | Dry run on the intact database with the dump of 18:03:42: checksum verified, impdp 56 s, whole script 75 s, ORDERS 8, CUSTOMERS 5, APP_EVENTS 2 rows all matching the export log, temporary parameter file removed, no password in the output (positive control True) | docs/screenshots/27-restore-script-dryrun.png |
| L-09 | Limitation | The dry run replaced tables with identical copies of themselves, so it proves the mechanics but not the recovery of lost data; the incident test is the real proof | planned incident test |
| O-13 | Observation | impdp took 56 s for three tiny tables; cause not established, like the 1 min 30 s of the export | docs/screenshots/27-restore-script-dryrun.png |

## Incident test: loss of both volumes, rebuild and restore (2026-12-05)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-22 | Decision | RTO is measured from the start of "docker compose down -v" to the end of restore.sh including its row count check (target 10 min). The observed RPO is the time between the end of the backup and the loss; the policy RPO is the interval between backups | docs/DECISIONS.md |
| T-16 | Test passed | Full loss of oracle-platform_oracle-data and oracle-platform_oracle-backup. oracle19c-data and the oracle19c container were not affected. Rebuild with docker compose up: healthy at 117 s, "application user created", VERIFY OK, 5 customers, 8 orders, 0 events. restore.sh from the host copy (dump of 22:47:51): checksum verified, 91 s, ORDERS 8, CUSTOMERS 5, APP_EVENTS 3. The BEFORE-BACKUP row was recovered; the AFTER-BACKUP row, written after the backup, was lost as expected. RTO 271 s against a 600 s target (single run) | docs/screenshots/28a1-incident-before-loss.png, 28a2-incident-before-loss.png, 28b1-incident-loss-and-rebuild.png, 28b2-incident-loss-and-rebuild.png, 28c-incident-restore.png, docs/test-results/incident-transcript.txt |
| O-14 | Observation | RTO breakdown, derived from log timestamps and not separately timed: about 117 s rebuild to healthy, about 59 s of manual checks before restore.sh, 91 s restore. A scripted recovery would remove the manual part | docs/test-results/incident-transcript.txt |
| O-15 | Observation | The observed RPO of 620 s mostly reflects the time spent reading the outputs before the simulated loss; the data actually lost was one row written 1 s after the backup | docs/screenshots/28a2-incident-before-loss.png |
| O-16 | Observation | Time to healthy on new volumes: 117 s here against 28 s at the first deployment; backup-init reported 42.9 s against 1.8 s earlier; cause not established | docs/screenshots/28b1-incident-loss-and-rebuild.png |
| O-17 | Observation | wsl forwards the console input: lines pasted after a wsl command were absorbed and displayed out of order in screenshot 28c, then re-run one by one; wsl commands must be run separately | docs/screenshots/28c-incident-restore.png |
| G-01 (closed) | Closed | The user creation branch of the corrected init script ran on new volumes: "application user created" | docs/screenshots/28b1-incident-loss-and-rebuild.png |
| G-02 (closed) | Closed | Screenshot 09b is replaced by 28b1, which shows the first creation of the user by the corrected script | docs/screenshots/28b1-incident-loss-and-rebuild.png |
| L-10 | Limitation | Backups are launched by hand; no schedule exists, so the real RPO is the time since the last manual backup | planned |

## Edition limits and RMAN status (2026-12-05)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| E-02 | Environment | Official limits of Oracle Database Free: up to 2 CPUs for foreground processes, 2 GB of RAM (SGA and PGA combined), 12 GB of user data on disk; no patches released; no Oracle Support service requests. A third-party site giving other figures (12 GB RAM, 20 GB data, 3 PDBs) contradicts the official documentation and is not used | https://www.oracle.com/database/free/faq/, https://docs.oracle.com/en/database/oracle/oracle-database/23/xeinl/licensing-restrictions.html |
| O-18 | Observation | The rman binary exists in the image (screenshot 23) and the database is in ARCHIVELOG with force logging (screenshot 08b); the risk noted on 2 December that RMAN would not be available did not materialise. The Lite image variant has neither RMAN nor Data Pump, per the registry page | docs/screenshots/23-backup-volume-and-tools.png |
| L-11 | Limitation | RMAN was not tested: the recovery strategy relies on a logical Data Pump export of one schema, without point-in-time recovery and without the archived redo logs, which sit in the oracle-data volume and are lost with it | docs/DECISIONS.md |

## SQLcl (2026-12-06)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-23 | Decision | SQLcl comes from the official image container-registry.oracle.com/database/sqlcl, tag 26.3.0 pinned (digest sha256:becd58a47f5e72828a2dae52db5e2c5285243206da484f19d89c68d7ac3b7441), run as a short-lived container on the Compose network and reaching the database by its service name | docs/screenshots/29a-sqlcl-image.png |
| E-03 | Environment | SQLcl Release 26.3.0.0 Production, build 26.3.0.260.1620; entrypoint /opt/oracle/sqlcl/bin/sql, default command /nolog, working directory /opt/oracle/sql_scripts; the image contains a shell | docs/screenshots/29a-sqlcl-image.png, 29b-sqlcl-connection.png |
| T-17 | Test passed | Interactive SQLcl session as app_user through oracle-db:1521/FREEPDB1: USER = APP_USER, 5 customers, per-customer totals identical to the hand computation, app_events rows 1 to 3 (state after the restore) | docs/screenshots/29b-sqlcl-connection.png |
| L-12 | Limitation | The SQLcl image runs as root (uid 0, empty User field in the image configuration); it is used only as a short-lived container without published port, on the internal network | docs/screenshots/29b-sqlcl-connection.png |

## SQLcl scripted tests (2026-12-06)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-24 | Decision | SQLcl is a service of the "tools" profile in docker-compose.yml (on-demand, same network, tag overridable with SQLCL_IMAGE); tests/sqlcl-run.sh reads the password from the app_user_pwd secret file and sends it to SQLcl on standard input, not as a command-line argument; this was designed, not checked with a process listing | docker-compose.yml, tests/sqlcl-run.sh |
| T-18 | Test passed | Scripted SQLcl test as app_user: connected user APP_USER in FREEPDB1, 5 customers, 8 orders, "SQLCL TEST OK", exit code 0, password absent from the output (positive control True) | docs/screenshots/29c-sqlcl-scripted-test.png |
| T-19 | Test passed | Negative test with a wrong password (contents of /etc/hostname): ORA-01017, no "SQLCL TEST OK", non-zero exit code (2), password absent from the output; unauthorized access is rejected and the script reports the failure | docs/screenshots/29d-sqlcl-negative-test.png |
| O-19 | Observation | Each docker compose run of a service depending on oracle-db also showed backup-init starting and exiting; probable cause is the depends_on chain (oracle-db depends on backup-init); harmless because the chown is idempotent; not verified | docs/screenshots/29c-sqlcl-scripted-test.png |

## Clean clone test (2026-12-06, acceptance criterion A4)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| T-20 | Test passed | A clone of the GitHub repository (commit 4b07e63, 181 objects, 3.06 MiB, 6.8 s) contains no .env; after creating a .env from .env.example with generated passwords, docker compose up -d gave a healthy database in 52 s, with "application user created" and VERIFY OK; the Python application and the SQLcl test both exited with code 0 (5 customers, 8 orders, event_id 1 on the new database) | docs/screenshots/30a1-clean-clone-setup.png, 30a2-clean-clone-setup.png, 30b-clean-clone-deploy.png, 30c-clean-clone-tests.png, docs/test-results/clean-clone-transcript.txt |
| T-21 | Test passed | Configurable connection: the clone used COMPOSE_PROJECT_NAME oracle-clone, container oracle-clone-dev and host port 1523 from its .env, with its own network and volumes; down -v in the clone removed only oracle-clone resources; the main platform came back healthy with 5 customers, 8 orders, 3 events | docs/screenshots/30a2-clean-clone-setup.png, 30d-clean-clone-cleanup.png |
| T-22 | Observation | Port 1523 listens on 127.0.0.1 only (Get-NetTCPConnection), not on the network interfaces; this is not yet a network isolation test | docs/screenshots/30c-clean-clone-tests.png |
| T-23 | Test passed | Clone passwords absent from the console outputs and from the transcript (positive controls True) | docs/screenshots/30c-clean-clone-tests.png, docs/test-results/clean-clone-transcript.txt |
| O-20 | Observation | A first run of the clone test was lost when its terminal window was closed (no output kept); it is not used as evidence, the test was repeated with a transcript | terminal history |
| O-21 | Observation | Before the repeated test, oracle-clone-dev (restart: unless-stopped) was Up for 1 s while oracle19c was Exited (255) for 4 s; probably a Docker or host restart, cause not established and not observed; oracle19c was not running during the test; an unplanned observation, not a test | terminal history |
| O-22 | Observation | New volumes are slower than kept volumes: backup-init took 23.4 s here, 42.9 s at the incident and 1 to 2 s with existing volumes; time to healthy was 18 to 38 s with kept volumes and 28, 52 and 117 s with new volumes; cause not established, repeated measures needed | docs/screenshots/30b-clean-clone-deploy.png |
| O-23 | Observation | Total time 107 s from the start of the clone includes about 48 s of manual typing (derived: 107 - 52 - 6.8) | docs/screenshots/30b-clean-clone-deploy.png |
| L-13 | Limitation | The clone test ran on the development machine with the images already in cache (the 39 min 27 s first pull is excluded) and without a README: the commands were known to the tester; not verified on another host | docs/DECISIONS.md |
| L-14 | Limitation | The host name and Windows user name in the PowerShell transcript headers were replaced by placeholders in clean-clone-transcript.txt; incident-transcript.txt, committed earlier, still contains them in the Git history | docs/test-results/ |

## Container restart observation (2026-12-06)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| O-24 | Observation | oracle19c has restart policy "no" and exit code 255, stopped for about 5 hours; oracle-free-dev (restart: unless-stopped) is up and healthy. This is consistent with the O-21 hypothesis of a Docker or host restart (a container with policy "no" stays down, one with unless-stopped comes back), but the restart itself was not observed; oracle19c was left stopped | terminal output |

## SQLcl through Compose and published port (2026-12-06)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| T-24 | Test passed | Interactive SQLcl session through the Compose service: docker compose --profile tools run --rm sqlcl app_user@oracle-db:1521/FREEPDB1; USER = APP_USER, 5 customers | docs/screenshots/31a-sqlcl-via-compose.png |
| T-25 | Test passed | Login through the published port: a throw-away SQLcl container reached the database with app_user@host.docker.internal:1522/FREEPDB1 (connected to Oracle AI Database 26ai Free; oracle19c was stopped). No query was run in this session | docs/screenshots/31b-published-port-login.png |
| O-25 | Observation | The port is bound to 127.0.0.1, which keeps other machines out, but a local container still reaches it through host.docker.internal; access from another machine was not tested | docs/screenshots/31b-published-port-login.png |

## Health check script (2026-12-09)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-25 | Decision | scripts/health-check.sh is read-only and uses local SYSDBA authentication inside the container (no password); it prints one PASS or FAIL line per check, stops at once if the container is not running, and exits 0 only if every check passes. Checks: container running, Docker health status, readiness marker, instance OPEN, FREEPDB1 READ WRITE, at least 5 customers and 8 orders, BACKUP_DIR path, backup volume writable; log mode and age of the last backup are informational | scripts/health-check.sh |
| T-26 | Test passed | Normal state: 9 checks PASS, 2 INFO lines, HEALTH OK in 2 s, exit code 0 | docs/screenshots/32a-health-check-ok.png |
| T-27 | Test passed | Readiness marker removed: the script reports "readiness marker missing" within about 1 s and exits 1, while Docker needs about 45 s to mark the container unhealthy (T-07); after the repair (VERIFY OK) the script exits 0 | docs/screenshots/32b-health-check-marker.png |
| T-28 | Test passed | Database stopped (docker compose stop, exit 143, 20.3 s): the script reports the container as exited, stops the checks and exits 1; after docker compose up, healthy in 27 s and the script exits 0 | docs/screenshots/32c-health-check-stopped.png |
| O-26 | Observation | After a repair done more than about 45 s after the marker removal, a first run of the script reported "Docker health status is unhealthy" (all other checks PASS, exit 1); a few seconds later docker inspect showed healthy with a failing streak of 0. The script reported the Docker state correctly; Docker lags behind the repair (check interval 15 s). Evidence is the terminal text only, no screenshot | terminal history |
| O-27 | Observation | The clean stop took 20.3 s this time against 4.5 s at the persistence test, with exit code 143 (SIGTERM, not 137); cause not established | docs/screenshots/32c-health-check-stopped.png |
| O-28 | Observation | The last recorded backup was 339635 s old (about 94 h), above the 24 h RPO target of D-17; the script shows the age but raises no warning | docs/screenshots/32c-health-check-stopped.png |
| L-15 | Limitation | The script checks the database as SYSDBA from inside the container; it does not test a login as the application user over the network, and the row thresholds (5 customers, 8 orders) are minimums, so missing rows fail but extra rows pass | scripts/health-check.sh |

## Deliverable requirements reported by the student (2026-12-08)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| R-01 | Requirement (oral) | Deadlines: deliverables on 20 December, defense on 21 December; confirmed orally by the professor, written confirmation requested | message to the professor |
| R-02 | Requirement (oral) | Screencast of the project demonstration: video file, no maximum size, no imposed duration, English voice-over to explain, no subtitles and no titles | reported by the student |
| R-03 | Requirement (oral) | Presentation of 10 minutes; whether this includes the live demonstration is to be confirmed; reading: 3 min context and architecture, 5 min demonstration, 2 min results, then 5 min of questions as in the general guidelines | reported by the student |
| R-04 | Requirement (oral) | "Project folder" means the set of all deliverables | reported by the student |
| A-01 | Assumption | The screencast complements the live demonstration; the delivery mode (file or shared link) is not specified; to be confirmed | message to the professor |
| O-29 | Observation | The README title was edited in the GitHub web editor (commit 6f59543, suffix "(Project 20)" removed); the next push was rejected (fetch first); resolved with git pull --rebase, which gave the unpushed health check commit a new hash (41e968b became 5b71973). Rule: files are edited locally only | terminal history |

## Correction to R-01 (2026-12-09)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| A-02 | Decision | The student decided not to ask the professor for a written confirmation of the dates (20 December for the deliverables, 21 December for the defense): the project closes a module, not a degree, and the dates were confirmed orally. This replaces the "written confirmation requested" of R-01. Two points remain open and will be asked orally: whether the 10 minutes include the live demonstration, and how the screencast is delivered | docs/DECISIONS.md |

## Persistence script (2026-12-09)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-26 | Decision | scripts/persistence-test.sh automates criterion A3: it refuses to run unless the platform is healthy and the data volume exists, writes a uniquely tagged row, runs docker compose down (never with -v), recreates with docker compose up -d, and checks new container, same volume (creation date), tagged row back, customers and orders unchanged; exit 0 only if everything passes | scripts/persistence-test.sh |
| T-29 | Test passed | Persistence script: container be0d83e77f7d replaced by 45fdc1c12f6f, same data volume (created 2026-12-05T23:00:29Z), tagged row found, 5 customers and 8 orders unchanged; down took 11 s, healthy after 27 s, total 44 s, exit code 0 | docs/screenshots/33a-persistence-script.png |
| T-30 | Test passed | The script refuses to start when the platform is not healthy (container stopped, status reported as unhealthy): message, "stopped after 0s", exit code 1, nothing destructive executed | docs/screenshots/33b-persistence-negative.png |
| O-30 | Observation | Docker reported the status "unhealthy" for the stopped container; the script refuses every non-healthy state without distinguishing stopped from unhealthy; cause of the status not established | docs/screenshots/33b-persistence-negative.png |
| O-31 | Observation | Running docker compose up -d from WSL after PowerShell replaced the container (new container ID), while a second up from PowerShell left it Running; probable cause: Compose sees different mount paths (D:\ against /mnt/d/) and recreates; volumes were kept; the path difference itself was not demonstrated | docs/screenshots/33c-health-after-recovery.png |
| O-32 | Observation | Last line of screenshot 33b ("6 checks failed") comes from running health-check.sh just after docker compose up, before the container was healthy; it is expected and was repeated after healthy (33c: HEALTH OK, exit 0) | docs/screenshots/33b-persistence-negative.png, 33c-health-after-recovery.png |
| L-16 | Limitation | Compose commands must be run from one shell: persistence-test.sh runs from WSL, so a later docker compose up -d from PowerShell recreates the container once (about 30 s, data kept) | scripts/persistence-test.sh |

| Indicator | Value |
|-----------|-------|
| Time to healthy after docker compose down and up, kept volume (persistence script, single run) | 27 s |
| Time to healthy after stop and start, kept volume | 27 s |
| Clean stop duration of the database container (single runs: 4.5 s, 4.8 s, 7.3 s, 20.3 s) | 4.5 s to 20.3 s |

## Abrupt kill test (2026-12-10)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| T-31 | Test passed | docker kill (SIGKILL, exit 137) with one committed row and one open uncommitted transaction (active transactions 1, the uncommitted row invisible to other sessions before the kill). After docker start: healthy in 22 s; committed row present (1), uncommitted row absent (0), 5 customers, 8 orders; health-check.sh exit 0. The alert log reports "Beginning crash recovery" and "Completed crash recovery"; attribution of these lines to this kill is checked with timestamps in the next entry | docs/screenshots/34a1-kill-before.png, 34a2-kill-before.png, 34b-kill-recovery.png, 34c1-kill-verification.png, 34c2-kill-verification.png, docs/test-results/kill-transcript.txt |
| O-33 | Observation | After docker kill the container stayed exited for the 42 s observed (restarts 0, exit 137) although the policy is unless-stopped; probable cause: an explicit docker kill is treated as a manual stop; not demonstrated, and a crash of the main process was not tested | docs/screenshots/34b-kill-recovery.png |
| O-34 | Observation | The 719 s from the kill to healthy include the delay of the operator (about 11 minutes) and are not a recovery time; the time of the platform itself is 22 s from docker start | docs/screenshots/34c1-kill-verification.png |
| O-35 | Observation | The alert log is cumulative; the grep for crash recovery matched 8 lines of "excluding pdb ... cleanly closed" without timestamps (earlier restarts included), so the attribution to this kill needs the timestamps | docs/screenshots/34c2-kill-verification.png |
| O-36 | Observation | A fresh backup was made before the test (dump of 20:01:53, script 130 s); the last recorded backup was 33 s old at the health check, which brought the age of the last backup back under the 24 h target of D-17 (it was about 94 h before) | docs/screenshots/34a1-kill-before.png |
| O-37 | Observation | docker exec oracle-free-dev kill -9 1 was run after the transcript was stopped; its result is not recorded in this test | terminal history |
| L-17 | Limitation | No automatic detection and no automatic recovery: Docker did not restart the killed container, and nothing runs health-check.sh periodically or sends an alert; after a crash a person must notice and start the container | docs/screenshots/34b-kill-recovery.png |

| Indicator | Value |
|-----------|-------|
| Time from docker start to healthy after SIGKILL, with crash recovery (single run, 2 s polling) | 22 s |
| Duration of backup.sh (4 runs: 114, 107, 93, 130 s) | 93 s to 130 s |
| Duration of restore.sh (2 runs: 75 s dry run, 91 s after the loss of the volumes) | 75 s to 91 s |

## Abrupt kill test: follow-up (2026-12-11)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| O-38 | Observation | The alert log contains exactly one "Beginning crash recovery of 1 threads", timestamped 2026-12-10T20:23:56.832239+00:00 right after ALTER DATABASE OPEN; it falls after the 20:04:03 backup and fits the start of this test, but the exact time of the kill and of docker start was not recorded, so the link rests on the uniqueness of the entry; this settles O-35 only partly | docker exec oracle-free-dev grep -n -B3 "Beginning crash recovery" |
| O-39 | Observation | After docker exec oracle-free-dev kill -9 1 the container was running, healthy, restarts 0, exit code 0; probable cause: the signal had no effect on process 1 of its own container; to be confirmed with the StartedAt time; a real crash of the main process was not tested | terminal history |

## Abrupt kill test: confirmation (2026-12-11)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| O-40 | Observation | StartedAt of the container is 2026-12-10T20:23:47Z, the time of docker start, so docker exec kill -9 1 did not restart it (O-39 confirmed); the crash recovery recorded at 20:23:56Z comes 9 s after this start and is the only crash recovery message of the alert log, which links it to the start that followed the SIGKILL (O-38 settled) | terminal history |

## Network isolation (2026-12-11)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| T-32 | Test passed | From the project network (oracle-platform_oracle-net) a throw-away container resolves oracle-db and reaches port 1521, by name and by address (positive controls); from the default Docker network the name is not resolved and the address is not reachable on port 1521 (timeout of 5 s) | docs/screenshots/35a-network-isolation.png, 35b-network-isolation-ip.png |
| T-33 | Test passed | The database port is published on 127.0.0.1:1522 only (PortBindings, docker port, Get-NetTCPConnection shows 127.0.0.1); a TCP test through the local network address of the PC on port 1522 fails while 127.0.0.1 succeeds; oracle19c, outside this project, is published on all interfaces (empty HostIp), as a contrast | docs/screenshots/35a-network-isolation.png, 35b-network-isolation-ip.png |
| T-34 | Test passed | The one-shot service backup-init has NetworkMode none (no network) | docs/screenshots/35a-network-isolation.png |
| O-41 | Observation | The test from the default network cannot tell a refusal from a timeout (both print NOT-REACHABLE); the mechanism of the block (Docker Desktop runs its networks in a virtual machine) was not examined; the by-name test fails earlier, on name resolution | docs/screenshots/35a-network-isolation.png |
| L-18 | Limitation | Isolation was tested only from containers on the same machine; no test from another machine; a local container still reaches the published port through host.docker.internal (O-25); no firewall rule was examined | docs/DECISIONS.md |

## Previous manual environment: facts observed (2026-12-13)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| E-04 | Environment | The earlier environment was assembled by hand: D:\OracleDocker holds a folder named docker-images (last write 2026-10-19) and log_script.txt (230482 bytes, 2026-11-15); the image oracle/database:19.3.0-se2 was built locally (docker history shows the build arguments SLIMMING=true and INSTALL_FILE_1=LINUX.X6..., a layer of 6.24 GB and one of 733 MB, and a HEALTHCHECK); container oracle19c created 2026-10-25T17:35:44Z, restart policy no, port 1521 published on all interfaces, environment variable ORACLE_PWD present (name only; value not displayed). The content of the docker-images folder and of the log was not examined | terminal history |
| O-42 | Observation | The first four commands of this session failed with "error during connect ... dockerDesktopLinuxEngine": the Docker Desktop engine was not running; they succeeded once it was started; cause of the stop not established (the date had changed since the previous session) | terminal history |

## Previous manual environment: additional readings (2026-12-13)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| O-43 | Observation | The environment variable ORACLE_PWD of the container oracle19c has an empty value (length 0), like the variable in the image configuration; the password is therefore not visible in docker inspect, as for the platform (A5); how the password of oracle19c was supplied is not known | terminal history |
| E-05 | Environment | The first folders of D:\OracleDocker\docker-images are .github, Archive, Contrib, GraalVM, NoSQL, OracleAccessManagement, OracleAnalytics and OracleBI, names consistent with a copy of Oracle's docker-images repository (not verified); log_script.txt contains no line with buildContainerImage (0 matches); the content of the log was not examined | terminal history |

## Docker Desktop restart observation (2026-12-13)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| O-42 (updated) | Observation | The Docker engine was not running at the start of the session because Docker Desktop was closed; the student opened Docker Desktop manually (process start 16:30:31) before running the comparison commands; this known cause replaces the unexplained failure of the first four commands; why Docker Desktop was closed is not known | student statement, terminal history |
| O-44 | Observation | After the manual start of Docker Desktop, with no command run on the containers, oracle-free-dev (restart: unless-stopped) was running again and healthy (StartedAt 2026-12-13T16:30:54Z, 23 s after the Docker Desktop process started if the PC clock is UTC; docker ps showed Up 4 minutes at 16:35 UTC), while oracle19c (policy no), which the student had started the day before for a lab, showed Exited (255) 4 minutes ago and was not restarted; one occurrence, about a stop of Docker itself, not about docker kill (O-33) | student statement, terminal history |
| O-45 | Observation | Measurement conditions differ between runs: oracle19c was running during the first start (28 s, 2026-12-03) and during the rebuild after the incident (117 s, 2026-12-05), and stopped during the clean clone test (52 s), the persistence script (27 s) and the kill test (22 s); competition for memory and disk may explain part of the spread of O-02, O-16 and O-22; not tested, and mixed with the difference between new and kept volumes; the repeated measurements are taken with oracle19c stopped | terminal history, docker ps and docker stats outputs |

## Repeated start-up measurements (2026-12-13)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| D-27 | Decision | scripts/measure-startup.sh repeats a start-up N times in two modes (stop-start: docker stop then docker start; recreate: docker compose down without -v then up -d); a warm-up docker compose up -d runs first, so that the one-off recreation when switching from PowerShell to WSL (O-31) stays out of the figures; the timer runs from the end of the stop to the healthy status, polled every second; one CSV row per run goes to docs/test-results/startup-measurements.csv | scripts/measure-startup.sh |
| T-35 | Test passed | stop-start, 5 runs (batch 20261213T225305Z): healthy after the start in 27.3, 11.9, 10.8, 13.3 and 16.3 s (mean 15.9, min 10.8, max 27.3); docker stop took 14.1, 4.5, 111.4, 111.3 and 9.7 s (mean 50.2) | docs/screenshots/36a-startup-measurements.png, docs/test-results/startup-measurements.csv |
| T-36 | Test passed | recreate, 5 runs (batch 20261213T225916Z): healthy after up in 23.9, 23.9, 24.3, 24.4 and 25.1 s (mean 24.3, spread 1.2 s); down took 6.9, 8.8, 9.5, 9.0 and 6.6 s (mean 8.2); memory right after healthy 2.13 to 2.15 GiB here and 1.98 to 2.41 GiB over the 10 runs (instant values, limit 7.679 GiB) | docs/screenshots/36a-startup-measurements.png, 36b-startup-csv.png, docs/test-results/startup-measurements.csv |
| O-46 | Observation | Two consecutive docker stop calls (runs 3 and 4 of stop-start) took 111.4 and 111.3 s against 4.5 to 20.3 s in earlier runs and 6.6 to 9.5 s for compose down; this is below the 120 s stop_grace_period of D-12 if that value is the one applied (not verified); with the default 10 s of Docker they would probably have been interrupted; the state of the database after these stops was not checked and the cause of the delay is not established | docs/test-results/startup-measurements.csv |
| O-47 | Observation | The two modes measure different operations (start of an existing container against creation of a new one by Compose, which also runs backup-init), so their means are not comparable; the recreate series is regular (1.2 s spread), the stop-start series is not (10.8 to 27.3 s); the 1 s polling of the script is finer than the 2 to 3 s polling of earlier entries (O-02, O-22) | docs/test-results/startup-measurements.csv |
| O-48 | Observation | Whether oracle19c was stopped during these measurements, as planned in O-45, is not shown by the outputs (docker ps was not run before them); to be confirmed by the student. Clarification of 2026-12-17: the student checked from a terminal that oracle19c had the status Exited before the measurements; this check is not captured in the recorded outputs of the runs, so it remains a statement of the student | terminal history |
| E-06 | Environment | D:\OracleDocker\docker-images contains a .git folder and OracleDatabase\SingleInstance\dockerfiles\19.3.0 with the Dockerfile, build and run scripts, Checksum.se2, db_inst.rsp and the archive LINUX.X64_193000_db_home.zip of 3059705302 bytes (about 3.06 GB); consistent with a clone of Oracle's docker-images repository plus a manually downloaded installation archive; not verified: no download or build command was found and log_script.txt has no buildContainerImage line | terminal history |

## Correction of the 117 s figure and new professor requirements (2026-12-16)

| ID | Type | Description | Evidence |
|----|------|-------------|----------|
| O-49 | Correction | In the loss test the stopwatch started at the beginning of docker compose down -v, so the 117 s read when the status became healthy include the removal of the container and volumes (container removal 9.2 s), the pause between two blocks of commands and the up -d itself (container started after 43.6 s); they are not a time to healthy on new volumes. The comparable figures are 28 s (first deployment) and 52 s (clean clone). This corrects O-14 (about 117 s rebuild), O-16, the README and ACCEPTANCE.md; the 271 s RTO keeps its definition (D-22) and still includes manual pauses | docs/screenshots/28b1-incident-loss-and-rebuild.png, docs/screenshots/30b-clean-clone-deploy.png |
| R-05 | Requirement (oral) | Every reference of the report must have been opened and checked by the student; the reference ledger is docs/REFERENCES.md | reported by the student |
| R-06 | Requirement (oral) | Presentation of 10 minutes including the questions; the demonstration is not given live but in the video | reported by the student |
| R-07 | Requirement (written) | Demonstration video recorded with OBS Studio or ApowerREC, showing the project in action and its main features, with clear and concise verbal explanations; maximum 20 minutes according to the student; message of the professor kept as evidence. Clarification of 2026-12-17: the screenshot 37-professor-message-demo-video.png is kept outside the repository by the student's choice | docs/screenshots/37-professor-message-demo-video.png |
| A-03 | Decision | R-06 and R-07 replace the assumptions R-03 and A-01: the demonstration is delivered as the video, English voice-over as reported in R-02; whether the video is played during the 10 minutes or viewed beforehand is to be asked. Clarification of 2026-12-18: according to the student, the professor answered that the video is not played during the presentation | docs/DECISIONS.md |
| E-07 | Environment | Architecture diagrams 01 to 05 (architecture, deployment, startup sequence, recovery sequence, orchestrator activity) are in docs/architecture; checked against the repository: diagram 04 gives 117 s after the start of down -v (see O-49); suggested additions: Docker Hub as the source of python:3.12-slim in diagram 02 and the app_user_pwd secret toward app and sqlcl in diagram 01 | docs/architecture/ |
| D-28 | Decision | The demonstration video is recorded with OBS Studio, segment by segment, in a separate clone of the repository (project oracle-clone, container oracle-clone-dev, host port 1523, throwaway passwords, .env never shown on screen) after stopping the main platform; oracle19c was not touched. The segments are assembled with Clipchamp without titles or subtitles; the long waits are shortened and shown with a visible stopwatch, never presented as real time (R-02). The final video lasts 11 min 34 s and is delivered outside the repository | video file, outside the repository |
| T-37 | Test passed | Single run recorded for the video on 2026-12-18, not part of the series of the report, whose values remain the reference. Deployment on new volumes: healthy reported at 70 s, an upper bound because the polling loop was started late (the initialization had finished about 61 s after the start according to the volume creation time and the PLATFORM-INIT log). Persistence test: 27 s. Marker removed: the health-check script failed at once and Docker reported unhealthy after 31 s. Backup: 150 s. Loss of both volumes: healthy 100 s after the start of down -v, restore.sh reported 117 s (this is not the 117 s of O-49), total 219 s including the pauses between commands; checksum verified and rows restored (APP_EVENTS 2, CUSTOMERS 5, ORDERS 8) | video file, outside the repository |

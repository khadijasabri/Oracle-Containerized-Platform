# Containerized Oracle Database Platform

A reproducible Oracle AI Database 26ai Free environment described entirely by code: Docker Compose,
persistent storage, automated initialization, a health check, a Python test application, an SQLcl
client, test scripts, and a documented backup and restore procedure.

Individual project for the Oracle Database Administration course.

**Business problem:** a software company has inconsistent Oracle development environments, which causes
configuration conflicts, slow onboarding and defects that cannot be reproduced.

**Mission:** one command gives every developer the same initialized database.

## Architecture

```
docker compose
  backup-init   one-shot helper: gives the /backup volume to the oracle user
  oracle-db     Oracle Database Free, image database/free:23.26.3.0
                  volume oracle-data   -> /opt/oracle/oradata   database files
                  volume oracle-backup -> /backup               Data Pump dumps
                  ./init/startup, ./init/sql (read-only)        initialization
                  secrets oracle_pwd, app_user_pwd              files in /run/secrets
  app           profile "app":   Python test application (separate container)
  sqlcl         profile "tools": SQLcl 26.3.0 client
network oracle-net (dedicated); host port 127.0.0.1:ORACLE_HOST_PORT -> 1521
```

Architecture diagrams (`docs/architecture/`):

- [01 Technical architecture](docs/architecture/01-architecture.png)
- [02 Deployment](docs/architecture/02-deployment.png)
- [03 Sequence: start-up and readiness](docs/architecture/03-sequence-startup.png)
- [04 Sequence: loss of both volumes and recovery](docs/architecture/04-sequence-recovery.png) (the 117 s are counted from the start of `down -v`)
- [05 Activity: initialization orchestrator](docs/architecture/05-activity-orchestrator.png)

## Prerequisites (versions used for the tests)

- Windows 11, PowerShell 5.1, Docker Desktop 4.50.0 (Engine 28.5.1, Compose v2.40.3), Git 2.49.0
- WSL 2 with Ubuntu and access to Docker from WSL (`wsl -e docker version` must answer): the backup,
  restore, health check and persistence scripts are started with `wsl bash`
- Docker saw 8 CPUs and about 7.7 GiB of RAM; Oracle Free uses at most 2 GB of RAM
- At least 20 GB of free disk (measured: Oracle image 13.8 GB, database volume 4.69 GB, plus the Python and SQLcl images)
- The first image pull took 39 min 27 s on the author's connection; later starts need no download

## Quick start (PowerShell)

```powershell
git clone https://github.com/khadijasabri/Oracle-Containerized-Platform.git
cd Oracle-Containerized-Platform
Copy-Item .env.example .env
notepad .env
```

In `.env`, replace the two placeholder passwords (`ORACLE_PWD`, `APP_USER_PASSWORD`) with your own;
use letters and digits only. `.env` is ignored by Git and must never be committed.

```powershell
docker compose up -d
do { Start-Sleep -Seconds 2; $h = docker inspect --format "{{.State.Health.Status}}" oracle-free-dev } until ($h -eq "healthy")
```

Use the value of `ORACLE_CONTAINER_NAME` instead of `oracle-free-dev` if you changed it.
"healthy" means the database is open and the initialization scripts have finished.
Times to healthy depend on the situation and must not be merged: 28 s (first deployment) and 52 s (clean clone) with new volumes; with existing volumes, see the series in [Measured results](#measured-results). The 117 s printed in the loss test count from the start of `down -v` and are not a start-up time.

## Configuration (`.env`)

| Variable | Default in `.env.example` | Meaning |
|---|---|---|
| `ORACLE_IMAGE` | `container-registry.oracle.com/database/free:23.26.3.0` | Pinned image tag |
| `COMPOSE_PROJECT_NAME` | `oracle-platform` | Prefix of the network and volumes |
| `ORACLE_CONTAINER_NAME` | `oracle-free-dev` | Database container name |
| `ORACLE_HOST_PORT` | `1522` | Port published on 127.0.0.1 |
| `ORACLE_SERVICE` | `FREEPDB1` | Pluggable database service |
| `ORACLE_PWD` | placeholder | Administrator password (SYS, SYSTEM, PDBADMIN) |
| `APP_USER` / `APP_USER_PASSWORD` | `app_user` / placeholder | Application user |
| `SQLCL_IMAGE` | `container-registry.oracle.com/database/sqlcl:26.3.0` | SQLcl image |

A second copy can run beside the first by changing `COMPOSE_PROJECT_NAME`, `ORACLE_CONTAINER_NAME` and
`ORACLE_HOST_PORT` (tested with `oracle-clone` and port 1523, while the main platform was stopped).

## How the initialization works

- The image holds a prebuilt database. Its `setup` directory runs only when a new database is created, so
  it does **not** run here (checked with a test script); its `startup` directory runs at **every** start.
- `init/startup/01-init-platform.sh` is the only script placed there. It runs `init/sql/*.sql` in
  alphabetical order as SYSDBA and passes the application user name and password to them.
- All SQL scripts are idempotent, so running them at each start creates nothing twice:
  `01` application user and privileges, `02` tables, `03` seed data (MERGE), `04` Data Pump directory,
  `99` verification (fails with an error if the user, the privileges, the tables or the data are missing).
- When every script succeeds, the orchestrator creates `/tmp/platform-ready`. The container health check
  is the image check (database open, pluggable databases READ WRITE) **and** this marker.

## Connection parameters

| | Published port | Compose network |
|---|---|---|
| Host | `127.0.0.1` (`host.docker.internal` from a container) | `oracle-db` |
| Port | `ORACLE_HOST_PORT` (1522) | `1521` |
| Service | `FREEPDB1` | `FREEPDB1` |
| User | `app_user` | `app_user` |

The published port was tested with SQLcl from a container through `host.docker.internal`; a client
installed directly on Windows was not tested.

```powershell
# SQLcl through Compose (the password is asked)
docker compose --profile tools run --rm sqlcl app_user@oracle-db:1521/FREEPDB1
# Through the published port
docker run --rm -it container-registry.oracle.com/database/sqlcl:26.3.0 app_user@host.docker.internal:1522/FREEPDB1
# Administrator inside the container: local authentication, no password
"SELECT name FROM v`$database;" | docker exec -i oracle-free-dev sqlplus -s "/ as sysdba"
```

## Verify the platform

```powershell
# Python application: connect, insert, read back (ends with "test completed successfully")
docker compose --profile app run --rm app
# SQLcl smoke test (prints SQLCL TEST OK, exit code 0)
cmd /c "docker compose --profile tools run --rm -T --entrypoint sh sqlcl /opt/oracle/sql_scripts/sqlcl-run.sh /opt/oracle/sql_scripts/connection-test.sql < NUL 2>&1"
# Read-only health report: one PASS or FAIL line per check, exit code 0 only if everything passes
wsl bash scripts/health-check.sh
# Persistence test: removes the container (never the volumes), recreates it, checks the data
wsl bash scripts/persistence-test.sh
```

Run each `wsl` command on its own line: `wsl` reads the console input.

## Persistence

| Command | Container | Data |
|---|---|---|
| `docker compose stop` | kept, stopped | kept |
| `docker compose down` | removed | **kept** (volumes stay) |
| `docker compose down -v` | removed | **deleted** (both volumes) |

A volume is not a backup: `down -v` removes the backup volume too.

## Backup and recovery

```powershell
wsl bash scripts/backup.sh                       # Data Pump export of the application schema
wsl bash scripts/restore.sh                      # restores the newest dump in ./backups
wsl bash scripts/restore.sh app_YYYYMMDDTHHMMSSZ.dmp
```

`backup.sh` runs `expdp` as the application user, copies the dump to `./backups` on the host
(ignored by Git) with a SHA-256 file, and logs one line per operation in `backups/backup.log`.
`restore.sh` refuses a dump whose checksum differs, imports it, and compares the row count of each
table with the export log.

**Recovery after the loss of both volumes** (the copy in `./backups` is the independent one):

```powershell
docker compose up -d          # rebuilds the platform and the empty application schema
# wait for "healthy" (see Quick start), then:
wsl bash scripts/restore.sh   # restores the newest dump and verifies the row counts
```

Measured once: recovery time 271 s, including about 59 s of manual checks (details in `docs/DECISIONS.md`).
The data written after the last backup is lost: the recovery point is the time of the last backup.

## Troubleshooting

- `ORA-01017` at login: the password is not the one in `.env` (it is not displayed when typed; paste it).
- Port already in use: change `ORACLE_HOST_PORT` in `.env`.
- Never run `docker compose down -v` without checking the project name first
  (`docker compose config | Select-String "^name:"`): it deletes that project's volumes.
- `.gitattributes` keeps the `.sh`, `.sql`, `.yml` and `.py` files in LF; a CRLF script fails inside the container.
- After a crash or a `docker kill`, Docker did not restart the container in the test: run
  `docker start oracle-free-dev`, wait for "healthy", then `wsl bash scripts/health-check.sh`.
- Use one shell for Compose commands: `docker compose up -d` run from WSL after PowerShell (or the reverse)
  recreated the container in the test; the volumes were kept.

## Measured results

Single runs on the author's machine, polled every 2 to 3 s, unless stated; sources and limits are in `docs/DECISIONS.md`.

| Measure | Value |
|---|---|
| Time to healthy, existing volumes | 18 to 38 s (6 single runs); repeated: 10.8 to 27.3 s, mean 15.9 s (5 runs, stop and start) and 23.9 to 25.1 s, mean 24.3 s (5 runs, down and up) |
| Time to healthy, new volumes | 28 and 52 s (2 runs; the 117 s of the loss test count from the start of down -v and include manual pauses, see O-49 in docs/DECISIONS.md) |
| Stop of the database container | 4.5 to 111.4 s (9 runs, two of them 111 s) |
| Readiness marker removed: detected by Docker / by `health-check.sh` | 45 s / about 1 s |
| Repair of the readiness marker (back to healthy) | 19 s |
| `backup.sh` (4 runs) / `restore.sh` (2 runs) | 93 to 130 s / 75 and 91 s |
| Loss of both volumes: rebuild and restore (recovery time, target 600 s) | 271 s |
| `docker start` to healthy after `docker kill` | 22 s |
| Clean clone from GitHub, then healthy | 6.8 s, then 52 s |
| Database container memory shortly after start (instant value) | 1.98 to 2.41 GiB right after healthy (10 repeated runs); about 2.52 GiB at the first start |

## Repository layout

```
docker-compose.yml   services, volumes, network, secrets, health check
.env.example         configuration template (the real .env is not versioned)
init/startup/        orchestrator run by the image at every start (idempotent)
init/sql/            01 user, 02 tables, 03 seed data, 04 backup directory, 99 verification
app/                 Python test application (Dockerfile, app.py, requirements.txt)
scripts/             backup.sh, restore.sh, health-check.sh, persistence-test.sh
tests/               SQLcl smoke test and its runner
backups/             local backups (ignored by Git)
docs/                DECISIONS.md (decisions, tests, measurements), screenshots/, test-results/
```

## Security

- Passwords come from `.env` (ignored by Git) and are given to the containers as secret files, not as
  environment variables or image content; checked on the database image, the application image and the logs.
- The database port is published on 127.0.0.1 only; a connection through the local network address of the PC
  failed, and the services share a dedicated network.
- From the default Docker network, the database name is not resolved and its address on port 1521 is not
  reachable (tested on one machine; the mechanism of the block was not examined).
- The application user has CREATE SESSION, CREATE TABLE and CREATE SEQUENCE only; creating a user is refused.
- All data is fictitious test data.

## Known limitations

- Backups are started by hand: there is no schedule and no retention policy.
- The backup is a logical export of one schema (no point-in-time recovery); RMAN was not tested.
- A killed container is not restarted by Docker (tested with `docker kill`), and nothing runs the health
  check periodically or sends an alert: after a crash a person must notice and start the container.
- After a plain `docker compose restart`, a stale readiness marker can exist until the initialization restarts.
- The SQLcl image runs as root; the Python base image is referenced by tag, not by digest.
- Network isolation and the published port were not tested from another machine.
- The tests were run by hand on one machine, with the images already downloaded.
- Oracle Database Free: up to 2 CPUs, 2 GB of RAM, 12 GB of user data, no patches.

## Evidence

Every decision, test, measurement and limitation is logged with its evidence in `docs/DECISIONS.md`;
screenshots are in `docs/screenshots/` and raw outputs in `docs/test-results/`.

## License and references

The database image is distributed under licence terms published by Oracle with the image. These terms were not reviewed in detail for this project; only the resource limits of the edition were checked (see the Oracle pages below). The sources opened and checked are recorded in `docs/REFERENCES.md`.

- https://container-registry.oracle.com/ords/ocr/ba/database/free
- https://www.oracle.com/database/free/faq/
- https://docs.oracle.com/en/database/oracle/oracle-database/23/xeinl/licensing-restrictions.html

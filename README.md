# Containerized Oracle Database Platform (Project 20)

A reproducible Oracle AI Database 26ai Free environment described entirely by code: Docker Compose,
persistent storage, automated initialization, a health check, a Python test application, an SQLcl
client, and a documented backup and restore procedure.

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

## Prerequisites (versions used for the tests)

- Windows 11, PowerShell 5.1, Docker Desktop 4.50.0 (Engine 28.5.1, Compose v2.40.3), Git 2.49.0
- WSL 2 with Ubuntu and access to Docker from WSL (`wsl -e docker version` must answer): the backup and
  restore scripts are started with `wsl bash`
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
Measured time to healthy: 18 to 38 s with existing volumes, 28 to 117 s with new volumes.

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
```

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

## Repository layout

```
docker-compose.yml   services, volumes, network, secrets, health check
.env.example         configuration template (the real .env is not versioned)
init/startup/        orchestrator run by the image at every start (idempotent)
init/sql/            01 user, 02 tables, 03 seed data, 04 backup directory, 99 verification
app/                 Python test application (Dockerfile, app.py, requirements.txt)
scripts/             backup.sh, restore.sh
tests/               SQLcl smoke test and its runner
backups/             local backups (ignored by Git)
docs/                DECISIONS.md (decisions, tests, measurements), screenshots/, test-results/
```

## Security

- Passwords come from `.env` (ignored by Git) and are given to the containers as secret files, not as
  environment variables or image content; checked on the database image, the application image and the logs.
- The port is published on 127.0.0.1 only, and the services share a dedicated network.
- The application user has CREATE SESSION, CREATE TABLE and CREATE SEQUENCE only; creating a user is refused.
- All data is fictitious test data.

## Known limitations

- Backups are started by hand: there is no schedule and no retention policy.
- The backup is a logical export of one schema (no point-in-time recovery); RMAN was not tested.
- After a plain `docker compose restart`, a stale readiness marker can exist until the initialization restarts.
- The SQLcl image runs as root; the Python base image is referenced by tag, not by digest.
- Access to the published port from another machine was not tested.
- The tests were run by hand on one machine, with the images already downloaded.
- Oracle Database Free: up to 2 CPUs, 2 GB of RAM, 12 GB of user data, no patches.

## Evidence

Every decision, test, measurement and limitation is logged with its evidence in `docs/DECISIONS.md`;
screenshots are in `docs/screenshots/` and raw outputs in `docs/test-results/`.

## License and references

The database image is distributed under the Oracle Free Use Terms and Conditions (included in the image).

- https://container-registry.oracle.com/ords/ocr/ba/database/free
- https://www.oracle.com/database/free/faq/
- https://docs.oracle.com/en/database/oracle/oracle-database/23/xeinl/licensing-restrictions.html

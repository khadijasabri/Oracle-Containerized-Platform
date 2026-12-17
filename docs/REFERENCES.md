# Reference ledger

Rule given by the professor: **no reference may appear in the report unless it has been opened and checked
by the student.** A source read by an assistant is not enough. For every source below, the student opens the
link, reads the passage and fills the last column. A claim that the page does not support is removed from the
report (or rewritten as the student's own measurement).

Last column format: `opened YYYY-MM-DD, claim confirmed: yes | partly | no (what the page says instead)`.
The report's reference list is built only from rows whose last column is filled with a date and a verdict.

## 1. Sources and claims

|ID|Source and URL|What it supports in this project|Check by the assistant, 2026-12-17|Opened by the student (date, claim confirmed yes/partly/no)|
|-|-|-|-|-|
|REF-01|Docker documentation, "Start containers automatically": https://docs.docker.com/engine/containers/start-containers-automatically/|`no` is the default (no automatic restart). A policy takes effect only after the container has been up for at least 10 s. `unless-stopped`: a container stopped manually is not restarted, not even after a daemon restart. The page does not mention `docker kill`, so O-33 stays a hypothesis|Page read. It confirms the default, the 10 s rule and the absence of `docker kill`. Correction to the earlier wording: the sentence "restarted only when the Docker daemon restarts or the container is restarted manually" belongs to the `always` policy, not to `unless-stopped`|opened 2026-12-16, claim confirmed: yes (the page does not mention `docker kill`, so O-33 stays a hypothesis)|
|REF-02|Oracle Database Free FAQ: https://www.oracle.com/database/free/faq/|Limits: up to 2 CPUs for foreground processes, 2 GB of RAM (SGA and PGA combined), 12 GB of user data. No patches. No service request against Free. No restriction on where it is deployed but not supported. Image: `docker pull container-registry.oracle.com/database/free`. SQLcl is not included. Data Pump export and import is the migration path from XE|Page read, every claim confirmed (page metadata: 2026-12-05)|opened 2026-12-16, claim confirmed: yes|
|REF-03|Oracle Container Registry, repository database/free: https://container-registry.oracle.com/ords/ocr/ba/database/free|Official image name; Full and Lite variants; tag 23.26.3.0; `setup` and `startup` directories; `ENABLE_ARCHIVELOG` default; statement of D-02 that Lite has neither RMAN nor Data Pump|**Not checked.** The page is an application that the assistant's tool cannot read ("Application not found"). Only the student's own reading in a browser can confirm it. Independent project evidence: `expdp`, `impdp` and `rman` exist in the Full image (T-12), `startup` ran and `setup` did not (D-05, `07-init-scripts-test.png`), ARCHIVELOG (`08b`)|opened 2026-12-16, claim confirmed: yes|
|REF-04|Docker Compose, "Manage secrets securely in Docker Compose": https://docs.docker.com/compose/how-tos/use-secrets/ and reference "Secrets": https://docs.docker.com/reference/compose-file/secrets/|Secrets are mounted as files in `/run/secrets/<name>`; a service only gets the secrets it lists; a secret can be created from a host environment variable with `environment:` (D-06, D-16)|Both pages read. Confirmed: mount in `/run/secrets/<name>`, explicit grant per service, `environment` source ("created with the value of an environment variable on the host", Compose only). The how-to example of the `environment` source is a build secret; the runtime mount in this project is shown by the student's own tests (`08b`, `21b`)|opened 2026-12-16, claim confirmed: partly (the how-to example of the `environment` source is a build secret; the runtime mount in this project is shown by my own tests 08b and 21b)|
|REF-05|Docker Compose, "Control startup and shutdown order": https://docs.docker.com/compose/how-tos/startup-order|`depends_on` with `service_healthy` and `service_completed_successfully`; default only waits until the container is running (D-10, D-16, D-13, D-24)|Page read. Confirmed: the three conditions, and "Compose does not wait until a container is ready, only until it's running"|opened 2026-12-16, claim confirmed: yes|
|REF-06|Docker Compose, Services (workload) reference, `healthcheck`: https://docs.docker.com/reference/compose-file/workload-spec/|`healthcheck` keys used in `docker-compose.yml`: `test` with `CMD-SHELL`, `interval`, `timeout`, `retries`, `start_period` (D-10)|Page read. Confirmed: `CMD-SHELL` runs the string with `/bin/sh`; same defaults as the Dockerfile `HEALTHCHECK`. The page does **not** explain `retries` or `start_period` in detail: describe their effect from the Dockerfile reference or from the project's own measurements (T-07: unhealthy at 45 s with 15 s interval and 3 retries)|opened 2026-12-16, claim confirmed: partly (`retries` and `start_period` are not explained in detail on the page; their effect is shown by my own measurement T-07)|
|REF-07|Oracle Database Free, "Licensing Restrictions": https://docs.oracle.com/en/database/oracle/oracle-database/23/xeinl/licensing-restrictions.html|CPU, RAM and user-data limits of the image (E-02); cited in the README|Page read. Confirmed: 2 CPU cores, 2 GB of RAM, 12 GB of user data (ORA-12954 when exceeded); also one installation per logical environment, including a container (ORA-00442)|opened 2026-12-16, claim confirmed: yes|
|REF-08|Oracle Data Pump overview: https://docs.oracle.com/en/database/oracle/oracle-database/26/sutil/oracle-data-pump-overview.html|`expdp`/`impdp`; files are read and written on the database server; a DBA creates the directory object for an unprivileged user; "do not run Data Pump jobs as SYS" (D-18, D-19, D-20)|Page read (first part, up to the release-compatibility section). Confirmed: clients `expdp` and `impdp`; server-side file I/O; `CREATE DIRECTORY` and `GRANT READ, WRITE`; caution about SYS|opened 2026-12-16, claim confirmed: yes|
|REF-09|Oracle Data Pump Import parameters: https://docs.oracle.com/en/database/oracle/oracle-database/26/sutil/parameters-available-command-line-mode-import-oracle-data-pump.html|`DIRECTORY` and `TABLE_EXISTS_ACTION` (used by `restore.sh`: `table_exists_action=replace`; L-09)|`DIRECTORY` confirmed (a directory object, not a path; default `DATA_PUMP_DIR`). `TABLE_EXISTS_ACTION`: only its one-line summary was readable by the assistant ("what to do if the table it is trying to create already exists"); the list of values, including `REPLACE`, must be confirmed by the student on the page|opened 2026-12-16, claim confirmed: yes (`DIRECTORY` and `TABLE_EXISTS_ACTION` with the value `REPLACE`)|
|REF-10|python-oracledb, "Connecting to Oracle Database": https://python-oracledb.readthedocs.io/en/stable/user_guide/connection_handling.html and "Using bind variables": https://python-oracledb.readthedocs.io/en/stable/user_guide/bind.html|Thin mode is the default and needs no Oracle Client; Easy Connect string `host:port/service`; bind variables (D-13, D-14; `app/app.py` uses `:src` and `:msg`)|Read on the versioned copy v2.5.1 (connection page) and `stable` (bind page); the project uses 26.2.0, so the student should open the `stable` links. Confirmed: "By default, python-oracledb runs in a Thin mode", "This mode does not need Oracle Client libraries"; Easy Connect with port; bind variables help against SQL injection and reduce parsing|opened 2026-12-16, claim confirmed: yes (`stable` URLs)|
|REF-11|Oracle Container Registry, repository database/sqlcl: https://container-registry.oracle.com/ords/ocr/ba/database/sqlcl|SQLcl image and tag 26.3.0 (D-23, E-03)|**Not checked.** Same limit as REF-03: the assistant's tool cannot read this application. The project's own evidence: `29a-sqlcl-image.png`|opened 2026-12-16, claim confirmed: yes|

## 2. Needed by the report, no usable page found yet

|Topic|Used for|Status|
|-|-|-|
|Oracle documentation on instance (crash) recovery in the current release|Why the committed row survived the kill and the uncommitted one did not (T-31)|The searches returned only old releases (9i, 10g) or unrelated pages. Do not cite an old release. Either the student finds the current Concepts or Backup and Recovery page and adds it as REF-12, or the report describes only what the project observed (alert log lines "Beginning crash recovery" and "Completed crash recovery", O-38, O-40)|
|Oracle AI Database Licensing Guide: https://docs.oracle.com/en/database/oracle/oracle-database/26/dblic/index.html|Which features Free includes|The assistant did not read this page. Not needed if the report relies on REF-02 and REF-07; cite it only after the student has opened it|
|SQLcl documentation|Scripting through standard input (D-24)|No page identified. The behaviour was shown by the student's own tests (T-18, T-19); describe it as a test result, not as a documented feature|

## 3. Statements of the journal that rest on an external source

|Journal entry|Statement|Source|
|-|-|-|
|E-02|Limits of Free, no patches, no service requests|REF-02, REF-07|
|O-33, O-24, O-44|Behaviour of `no` and `unless-stopped`; manual stop|REF-01 (see its correction)|
|D-02|Lite image has neither RMAN nor Data Pump|REF-03, not checked by the assistant; the Full image content is proven by T-12|
|D-05|`setup` scripts do not run with the prebuilt database|REF-03 for the statement; confirmed by the student's own test (`07-init-scripts-test.png`)|
|D-06, D-16|Secrets as files in `/run/secrets`; service dependencies|REF-04, REF-05|
|D-10|Health check and readiness|REF-05, REF-06|
|D-18, D-19, D-20, D-21|Data Pump as the application user; directory object; import with `REPLACE`|REF-08, REF-09|
|D-13, D-14|Python thin mode, bind variables|REF-10|
|E-03, D-23|SQLcl image and tag|REF-11, not checked by the assistant|

## 4. How to record a check

In the last column of section 1, write the date, whether the page confirms the claim (yes, partly, no) and, if
not, what the page says instead. A claim that is only partly confirmed is reworded in the report to say exactly
what the page supports.

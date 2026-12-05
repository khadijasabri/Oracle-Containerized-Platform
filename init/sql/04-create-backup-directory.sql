-- 04-create-backup-directory.sql
-- Logical name used by Data Pump for the backup volume mounted on /backup.
-- CREATE OR REPLACE makes it idempotent.
WHENEVER SQLERROR EXIT FAILURE
SET VERIFY OFF
ALTER SESSION SET CONTAINER = FREEPDB1;
SET SERVEROUTPUT ON
CREATE OR REPLACE DIRECTORY backup_dir AS '/backup';
-- Least privilege: the application user may read and write backups of its own schema only
GRANT READ, WRITE ON DIRECTORY backup_dir TO &app_user;

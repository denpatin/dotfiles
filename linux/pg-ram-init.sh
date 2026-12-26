#!/usr/bin/env bash
# Runs before postgresql.service on every boot. The cluster lives in tmpfs, so
# after a reboot it is either restored from the snapshot that pg-ram-save took
# at the last clean stop, or created empty.
set -euo pipefail

PGDATA=/ram/pg/data
PGCONF=/etc/postgresql/pg-ram.conf
SNAPSHOT=/var/lib/postgres/ram-snapshot.tar.zst
OWNER="${PG_OWNER:?PG_OWNER is not set}"
MAJOR="$(postgres -V | awk '{print $3}' | cut -d. -f1)"

[ -f "$PGDATA/PG_VERSION" ] && exit 0
[ -d /ram/pg ] || {
  echo "pg-ram-init: /ram/pg does not exist (is /ram mounted?)" >&2
  exit 1
}

if [ -f "$SNAPSHOT" ]; then
  mkdir -m 0700 "$PGDATA"
  if tar -C "$PGDATA" -I zstd -xf "$SNAPSHOT" && [ "$(cat "$PGDATA/PG_VERSION")" = "$MAJOR" ]; then
    echo "pg-ram-init: restored cluster from $SNAPSHOT ($(date -r "$SNAPSHOT" '+%F %T'))"
    exit 0
  fi
  echo "pg-ram-init: snapshot unusable (corrupt, or not PostgreSQL $MAJOR); starting empty" >&2
  rm -rf "$PGDATA"
fi

initdb --username=postgres --encoding=UTF8 --locale=C.UTF-8 --auth-local=trust --auth-host=trust -D "$PGDATA"
printf "include = '%s'\n" "$PGCONF" >>"$PGDATA/postgresql.conf"
postgres --single -D "$PGDATA" postgres <<SQL
CREATE ROLE "$OWNER" SUPERUSER LOGIN CREATEDB;
SQL
echo "pg-ram-init: fresh cluster at $PGDATA (PostgreSQL $MAJOR, superusers postgres and $OWNER)"

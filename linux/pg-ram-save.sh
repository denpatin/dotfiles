#!/usr/bin/env bash
# ExecStopPost of postgresql.service: after a clean stop, pack the tmpfs cluster
# onto disk so the next boot can restore it. A crashed or still-running server
# is never snapshotted, so the snapshot is always a cleanly shut down cluster.
set -euo pipefail

PGDATA=/ram/pg/data
SNAPSHOT=/var/lib/postgres/ram-snapshot.tar.zst

[ "${SERVICE_RESULT:-success}" = success ] || exit 0
[ -f "$PGDATA/PG_VERSION" ] || exit 0
[ ! -f "$PGDATA/postmaster.pid" ] || exit 0

tar -C "$PGDATA" -I 'zstd -T0 -3' -cf "$SNAPSHOT.tmp" .
mv "$SNAPSHOT.tmp" "$SNAPSHOT"

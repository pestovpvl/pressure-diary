#!/bin/sh
set -eu

case "${POSTGRES_QUEUE_DB:?POSTGRES_QUEUE_DB is required}" in
  *[!a-zA-Z0-9_]*)
    echo "POSTGRES_QUEUE_DB contains unsupported characters" >&2
    exit 1
    ;;
esac

if [ "$POSTGRES_QUEUE_DB" = "$POSTGRES_DB" ]; then
  exit 0
fi

psql --set ON_ERROR_STOP=1 \
  --username "$POSTGRES_USER" \
  --dbname "$POSTGRES_DB" \
  --set queue_database="$POSTGRES_QUEUE_DB" <<'SQL'
SELECT format('CREATE DATABASE %I', :'queue_database')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = :'queue_database')\gexec
SQL

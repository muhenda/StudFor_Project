#!/usr/bin/env bash
# StudFor - PostgreSQL setup for Linux/macOS. Usage: ./setup_database.sh
set -euo pipefail
DB=${DB_NAME:-studfor}; USER=${DB_USER:-studfor_app}; PASS=${DB_PASS:-studfor_dev_pw}
HERE="$(cd "$(dirname "$0")" && pwd)"
sudo -u postgres psql -tAc "SELECT 1 FROM pg_roles WHERE rolname='$USER'" | grep -q 1 || sudo -u postgres psql -c "CREATE ROLE $USER LOGIN PASSWORD '$PASS'"
sudo -u postgres psql -tAc "SELECT 1 FROM pg_database WHERE datname='$DB'" | grep -q 1 || sudo -u postgres psql -c "CREATE DATABASE $DB OWNER $USER"
PGPASSWORD=$PASS psql -h 127.0.0.1 -U "$USER" -d "$DB" -v ON_ERROR_STOP=1 -f "$HERE/studfor_full.sql"
echo "Database '$DB' is ready."

#!/usr/bin/env sh
set -eu

INTERVAL="${BACKUP_INTERVAL_SECONDS:-86400}"

echo "Backup loop started. Interval=${INTERVAL}s retention=${BACKUP_RETENTION_DAYS:-14}d"

# First run after a short delay so Passbolt can generate GPG/JWT keys.
sleep 30
/bin/sh /usr/local/bin/backup.sh || echo "Initial backup failed (will retry)."

while true; do
  sleep "${INTERVAL}"
  /bin/sh /usr/local/bin/backup.sh || echo "Scheduled backup failed."
done

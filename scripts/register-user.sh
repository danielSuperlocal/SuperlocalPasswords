#!/usr/bin/env sh
# Create a Passbolt user. First user should be role=admin.
# Usage:
#   ./scripts/register-user.sh admin you@example.com Vorname Nachname
#   ./scripts/register-user.sh user  you@example.com Vorname Nachname
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"

ROLE="${1:-}"
EMAIL="${2:-}"
FIRST="${3:-}"
LAST="${4:-}"

if [ -z "${ROLE}" ] || [ -z "${EMAIL}" ] || [ -z "${FIRST}" ] || [ -z "${LAST}" ]; then
  echo "Usage: $0 <admin|user> <email> <first-name> <last-name>" >&2
  exit 1
fi

if [ "${ROLE}" != "admin" ] && [ "${ROLE}" != "user" ]; then
  echo "Role must be admin or user." >&2
  exit 1
fi

echo "Lege ${ROLE} an: ${EMAIL}"
docker compose exec -T passbolt su -m -c \
  "/usr/share/php/passbolt/bin/cake passbolt register_user -u ${EMAIL} -f ${FIRST} -l ${LAST} -r ${ROLE}" \
  -s /bin/sh www-data

echo
echo "Setup-Link oben im Browser öffnen."
echo "Lokal liegt die Einladungsmail zusätzlich in Mailpit: http://localhost:${MAILPIT_UI_PORT:-8025}"

# Superlocal Passbolt

Deploybarer [Passbolt CE](https://www.passbolt.com/docs/hosting/) Stack: Accounts anlegen, Passwörter verwalten, Daten zuerst im Stack, später optional [Supabase](https://supabase.com/) als Postgres.

## Was läuft

| Dienst | Zweck | Port |
| --- | --- | --- |
| **passbolt** | Passwortmanager (CE 5.14) | http://localhost:8080 |
| **db** | Postgres 16 im Stack | intern |
| **mailpit** | Einladungs- und Recovery-Mails | http://localhost:8025 |
| **backup** | Täglicher Dump + GPG/JWT-Keys | `./backups` |

Postgres statt MariaDB, damit der Wechsel zu Supabase nur die Connection URL ändert. Anleitung: [Hosting Guide](https://www.passbolt.com/docs/hosting/), [Docker CE](https://www.passbolt.com/docs/hosting/install/ce/docker/), [Postgres](https://www.passbolt.com/docs/hosting/database/postgres/).

## Schnellstart

Voraussetzung: Docker Desktop / Docker Compose.

```bash
./scripts/init-env.sh
docker compose up -d
```

Warten, bis `docker compose ps` Passbolt als healthy zeigt (erster Start kann 1–2 Minuten dauern, GPG-Key-Generierung).

Ersten Admin anlegen:

```bash
./scripts/register-user.sh admin you@example.com Ada Lovelace
```

Den ausgegebenen Setup-Link im Browser öffnen. Die Mail liegt zusätzlich in Mailpit: http://localhost:8025

Dann:

1. [Passbolt Browser Extension](https://www.passbolt.com/download) installieren
2. Account im Wizard einrichten und das **Recovery Kit** lokal sichern
3. Im Web-UI Passwörter anlegen, teilen, verwalten

Weitere Accounts (nur Admins können einladen, `PASSBOLT_REGISTRATION_PUBLIC=false`):

```bash
./scripts/register-user.sh user teammate@example.com Max Mustermann
```

Oder: `make admin EMAIL=... FIRST=... LAST=...` / `make user EMAIL=... FIRST=... LAST=...`

## Backup-Policy

Passbolt speichert Vault-Metadaten und verschlüsselte Secrets in Postgres. Ohne Server-GPG-Keys und JWT-Keys ist ein Dump allein nicht wiederherstellbar. Offizielle Liste: [Backup from Docker](https://www.passbolt.com/docs/hosting/maintenance/backup/from-docker/).

| Regel | Vorgabe |
| --- | --- |
| **Was** | Postgres-Dump, Server-GPG (`serverkey.asc` / `serverkey_private.asc`), JWT-Keys, `meta.txt` |
| **Wann** | Automatisch täglich (`BACKUP_INTERVAL_SECONDS=86400`), plus manuell vor jedem Update |
| **Wo** | `./backups/*.tar.gz` (nicht im Git), Rechte 600 |
| **Retention** | 14 Tage lokal (`BACKUP_RETENTION_DAYS`) |
| **Off-site** | Mindestens wöchentlich Kopie von `backups/` an einen zweiten Ort (S3, restic, anderes Volume). Backups enthalten den Server-Private-Key — dort verschlüsseln. |
| **Restore-Test** | Monatlich einmal `./scripts/restore.sh` gegen eine Kopie / Staging |
| **Nicht enthalten** | Private OpenPGP-Keys der User. Jeder User sichert das Recovery Kit selbst. |

Manuelles Backup / Restore:

```bash
docker compose exec backup /bin/sh /usr/local/bin/backup.sh
./scripts/restore.sh backups/latest.tar.gz
```

## Supabase als Datenbank

Der Stack bleibt gleich, nur Postgres wandert nach Supabase. **Direct Connection (Port 5432)** nutzen, nicht den Transaction-Pooler (6543) — Passbolt braucht Session-Semantik für Migrationen.

1. In Supabase das SQL aus `scripts/supabase-schema.sql` ausführen
2. Optional lokalen Stand mitnehmen: Backup erstellen, `.env` auf Supabase umbiegen, Restore gegen die Remote-DB
3. In `.env` setzen (Passwort URL-encoden, wenn Sonderzeichen):

```env
PGSSLMODE=require
POSTGRES_HOST=db.YOUR_PROJECT.supabase.co
POSTGRES_PORT=5432
POSTGRES_DB=postgres
POSTGRES_USER=postgres
POSTGRES_PASSWORD=...
DATASOURCES_DEFAULT_URL=postgres://postgres:...@db.YOUR_PROJECT.supabase.co:5432/postgres?schema=passbolt&sslmode=require
DB_WAIT_HOST=db.YOUR_PROJECT.supabase.co
DB_WAIT_PORT=5432
```

4. Nur App-Dienste starten, lokale DB nicht mitziehen:

```bash
docker compose up -d passbolt mailpit backup
docker compose stop db
```

Nicht auf eine bestehende, bereits befüllte Instanz „einfach Postgres umstellen“ — Passbolt warnt davor in der [Postgres-Doku](https://www.passbolt.com/docs/hosting/database/postgres/). Entweder frisch installieren oder Dump/Restore.

## Produktion

In `.env` mindestens:

- `APP_FULL_BASE_URL=https://passwords.example.com` (ohne Slash am Ende)
- `PASSBOLT_SSL_FORCE=true` und TLS am Reverse Proxy
- Echtes SMTP statt Mailpit (sonst keine Recovery-Mails außerhalb des Stacks)
- Off-site-Backups aktiv
- Image-Tag bei Updates bewusst anheben, dann `docker compose pull && docker compose up -d` — siehe [Update Docker](https://www.passbolt.com/docs/hosting/update/docker/)

## Ops

```bash
docker compose logs -f passbolt
./scripts/health.sh
docker compose down          # Volumes bleiben
docker compose down -v       # löscht DB + GPG + JWT — nur mit gültigem Backup
```

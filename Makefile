.PHONY: init up down logs ps admin user backup restore health

init:
	./scripts/init-env.sh

up: init
	docker compose up -d

down:
	docker compose down

logs:
	docker compose logs -f --tail=200

ps:
	docker compose ps

admin:
	@test -n "$(EMAIL)" && test -n "$(FIRST)" && test -n "$(LAST)" || \
	  (echo "Usage: make admin EMAIL=you@example.com FIRST=Ada LAST=Lovelace" >&2; exit 1)
	./scripts/register-user.sh admin "$(EMAIL)" "$(FIRST)" "$(LAST)"

user:
	@test -n "$(EMAIL)" && test -n "$(FIRST)" && test -n "$(LAST)" || \
	  (echo "Usage: make user EMAIL=you@example.com FIRST=Ada LAST=Lovelace" >&2; exit 1)
	./scripts/register-user.sh user "$(EMAIL)" "$(FIRST)" "$(LAST)"

backup:
	docker compose exec backup /bin/sh /usr/local/bin/backup.sh

restore:
	./scripts/restore.sh $(FILE)

health:
	./scripts/health.sh

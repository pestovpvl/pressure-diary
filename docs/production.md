# Pressure Diary production runbook

Target: a single Ubuntu 24.04 server, `pressure.appsuite.space`, Docker Engine,
Docker Compose, PostgreSQL 17, one Rails web process, and one Solid Queue worker.
The application listens only on `127.0.0.1:3000`; the existing or selected host
reverse proxy terminates TLS. PostgreSQL has no published host port.

Do not run any command in this document until the server read-only audit is
complete and the exact reverse proxy, firewall, disk layout, and backup target
have been confirmed.

Read-only audit on 2026-07-19 confirmed Ubuntu 24.04.1, Docker 27.3.1,
Compose 2.29.7, Nginx, and Certbot 5.7. The server had 9.7 GB disk space free,
approximately 535 MB available RAM, and no swap. Production images therefore
build as `linux/amd64` in GitHub Actions after CI succeeds; the server only
pulls the immutable commit-SHA tag from private GHCR.

## Confirmed external settings

- DNS provider: Beget.
- IPv4 A record to prepare: `pressure.appsuite.space -> 83.222.27.249`.
- The read-only audit found the current A record pointing to `91.106.207.54`;
  do not switch it until the new local proxy route passes pre-DNS checks.
- Do not create an AAAA record until working server IPv6 is verified.
- Operational timezone: `Europe/Moscow`; Rails and PostgreSQL timestamps remain
  unambiguous and Rails stores application timestamps in UTC.
- Beget S3 endpoint: `https://s3.ru1.storage.beget.cloud`.
- S3 region: `ru1`; path-style access is enabled.
- Temporary-image bucket: `5dc08255dc56-goodhearted-yara`.
- SMTP, when a mailbox is ready: `smtp.beget.com`, port `465`, SSL/TLS, plain
  password authentication. Until then `SMTP_ADDRESS` stays empty and password
  reset delivery is unavailable.

Provider references:

- https://beget.com/ru/kb/manual/obektnoe-hranilishche-s3-v-beget
- https://beget.com/ru/kb/how-to/mail/obshhie-svedeniya

S3 access key and secret key, OpenAI key, Rails master key, PostgreSQL password,
and future SMTP password are secrets. Never put them in Git, chat, command-line
arguments, shell history, screenshots, or support tickets.

## Server layout and secret file

Application directory: `/var/www/pressure-diary`. The protected
server-side `.env.production` is used because Rails, PostgreSQL, the AWS SDK,
and the OpenAI SDK all expect ordinary environment variables. Docker Compose
reads this file and passes only the required variables to each service. This
keeps secrets out of the repository and image while avoiding custom secret
adapters during early Rails boot.

Create the file directly on the server from `.env.production.example` using an
interactive editor. Set `umask 077` first and enforce owner-only permissions:

```bash
umask 077
install -d -m 700 /var/www/pressure-diary
cp .env.production.example .env.production
chmod 600 .env.production
```

Generate the PostgreSQL password directly on the server with a cryptographic
random generator and paste it only inside the protected editor. Securely copy
the existing local `config/master.key` over SSH; do not generate a different
key unless Rails credentials are re-encrypted. Enter the OpenAI and S3 keys
directly in the protected file. Never display the completed file with `cat`,
`docker compose config`, shell tracing, or diagnostic output.

Use the same PostgreSQL password, URL-encoded where required, in
`POSTGRES_PASSWORD`, `DATABASE_URL`, and `QUEUE_DATABASE_URL`. Keep the primary
and queue database names separate.

Before every Compose command:

```bash
cd /var/www/pressure-diary
export COMPOSE_FILE=compose.production.yaml
```

Commands below explicitly use `--env-file .env.production` so image tags and
settings are reproducible. Never use a floating `latest` tag; set
`APP_IMAGE_TAG` to the exact Git commit SHA or release tag being deployed.

## Read-only server audit

Before installation or configuration changes, record:

```bash
cat /etc/os-release
df -h
free -h
docker version
docker compose version
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Ports}}\t{{.Status}}'
ss -lntup
systemctl --type=service --state=running
ufw status verbose
iptables -S
systemctl list-timers --all
crontab -l
ls -la /etc/nginx /etc/caddy /etc/traefik 2>/dev/null
```

Do not restart, stop, reconfigure, or remove any existing service during this
audit. The exact proxy virtual host and certificate procedure are chosen only
after these results are reviewed.

The audit found Nginx active with a valid configuration, Certbot managed
certificates, ports 80/443 allowed by UFW, no global IPv6 address, and
`127.0.0.1:3000` free. It also found an existing daily PostgreSQL backup at
03:00 UTC writing to `/mnt/s3-backups`; Pressure Diary is not yet included and
the existing backup set has not been restore-tested as part of this deployment.

## Private GHCR access

The server must pull `ghcr.io/pestovpvl/pressure-diary:<commit-sha>`. Create a
dedicated GitHub credential with read-only package access. Enter it only in the
server terminal; never store it in Git or paste it into chat:

```bash
read -r -s -p "GHCR read token: " GHCR_TOKEN
printf '%s' "$GHCR_TOKEN" | docker login ghcr.io --username pestovpvl --password-stdin
unset GHCR_TOKEN
```

Confirm the package is private and the credential has no write/admin scope.
Docker stores login state under root's protected Docker configuration; enforce
owner-only permissions on that directory.

## First deploy

After the Git commit, private GitHub repository, server audit, DNS approval,
secrets, reverse proxy, and backup destination are confirmed:

```bash
git fetch --prune origin
git checkout --detach CONFIRMED_COMMIT_SHA
```

Set `APP_IMAGE_TAG` in `.env.production` to that SHA, then:

```bash
docker compose --env-file .env.production -f compose.production.yaml pull web worker migrate
docker compose --env-file .env.production -f compose.production.yaml up -d db
docker compose --env-file .env.production -f compose.production.yaml run --rm migrate
docker compose --env-file .env.production -f compose.production.yaml up -d web worker
docker compose --env-file .env.production -f compose.production.yaml ps
curl --fail --silent http://127.0.0.1:3000/up
```

`migrate` deliberately runs `db:prepare` as a separate one-shot service. Web
startup never performs production migrations. Never run `docker compose down
-v`; the PostgreSQL volume must not be deleted.

## Reverse proxy and HTTPS

The proxy must forward only `pressure.appsuite.space` to
`http://127.0.0.1:3000`, preserve `Host`, set `X-Forwarded-For`,
`X-Forwarded-Proto https`, and support WebSocket upgrade headers if channels
are introduced later. Expose only TCP 80 and 443 publicly. Port 3000 remains
bound to loopback; PostgreSQL is container-network-only.

Use the certificate mechanism already installed on the server. Do not replace
or overwrite unrelated proxy configuration. Redirect HTTP to HTTPS. Rails HSTS
is intentionally limited to this host: no parent-domain subdomains and no
preload. Confirm the headers through the real hostname before considering the
deployment complete.

## Ordinary update

1. Confirm the target Git SHA and keep the current SHA/image tag recorded.
2. Create a database backup and successfully verify it in a temporary database.
3. `git fetch --prune origin` and detach-checkout the confirmed SHA.
4. Set `APP_IMAGE_TAG` to the confirmed SHA.
5. Pull the CI-built image tagged with the confirmed commit SHA; web, worker,
   and migrate use that same immutable image.
6. Run the explicit `migrate` service.
7. Recreate only `web` and `worker`.
8. Check `/up`, logs, worker health, and the production smoke-test.
9. Retain the previous image tag and Git SHA for rollback.

```bash
./script/production/backup
./script/production/test-restore /absolute/path/to/the-new-backup.dump
docker compose --env-file .env.production -f compose.production.yaml pull web worker migrate
docker compose --env-file .env.production -f compose.production.yaml run --rm migrate
docker compose --env-file .env.production -f compose.production.yaml up -d --no-deps web worker
curl --fail --silent https://pressure.appsuite.space/up
```

Review every migration for backward compatibility before running it. Take an
additional backup before destructive or incompatible migrations.

## Logs and health

```bash
docker compose --env-file .env.production -f compose.production.yaml ps
docker compose --env-file .env.production -f compose.production.yaml logs --since=30m web worker db
curl --fail --silent http://127.0.0.1:3000/up
curl --fail --silent https://pressure.appsuite.space/up
```

Do not paste logs into chat before checking them for email addresses, IPs,
measurement values, comments, filenames, API responses, or tokens.

If the worker is unhealthy, inspect only worker logs and queue state first,
then recreate the worker without touching PostgreSQL or web:

```bash
docker compose --env-file .env.production -f compose.production.yaml up -d --no-deps --force-recreate worker
```

After a host reboot, Docker's `unless-stopped` policy starts PostgreSQL, web,
and worker. Verify `docker compose ps`, both healthchecks, and the recurring
cleanup job rather than assuming recovery succeeded.

## Backup and restore

`script/production/backup` creates a mode-0600 PostgreSQL custom-format dump,
checksum, checks command exit status, and removes files older than the configured
retention. `script/production/test-restore` restores a selected dump into a
uniquely named temporary database, verifies public tables, and removes only that
temporary database.

The application S3 bucket stores temporary recognition images and must not be
used as a backup archive. Before real user data is accepted, create a separate
private off-server backup bucket/repository, encrypt backups (for example with
restic), configure a systemd timer, alert on failure, and complete at least one
restore test. Until that is done, backups are not considered operational.

A full emergency restore uses a newly created empty primary database and
`pg_restore --exit-on-error`. Never restore over the live database without a
separately verified backup, an explicit maintenance window, and a rollback copy.

## Rollback

Application-only rollback:

1. Record current failing SHA and logs.
2. Set `APP_IMAGE_TAG` to the retained previous image tag.
3. Detach-checkout the matching previous Git SHA so Compose and code agree.
4. Recreate only web and worker with `--no-deps`.
5. Check internal and public health, then smoke-test.

Do not automatically roll back a database migration. If a new migration is not
backward-compatible, follow its reviewed recovery plan or restore the verified
pre-migration backup during an approved maintenance window.

## Secret rotation

- Rails master key: create new credentials and key together, deploy both as one
  change, then revoke the old material after smoke-test.
- OpenAI/S3/SMTP: create a replacement credential, update `.env.production`,
  recreate web and worker, test, then revoke the old credential.
- PostgreSQL: create or alter the role password inside PostgreSQL, update all
  three matching values in `.env.production`, recreate app containers, test,
  and keep the database port private throughout.

Never print the environment or use `docker inspect` output in shared logs.

## Disk-full response

Check filesystem and Docker usage read-only first. Inspect PostgreSQL size,
backup retention, container logs, and unused images. Do not prune volumes.
Remove only identified, reproducible artifacts after confirming their exact
paths. Preserve the current and previous application image until deployment and
rollback checks pass.

## Production smoke-test

Use synthetic data only. Verify through the real HTTPS hostname:

- `/up`, HTTP-to-HTTPS redirect, certificate, HSTS scope, secure cookies;
- registration, login/logout, manual create/edit/delete;
- series and averages, 7/30-day statistics, CSV, English/Russian UI;
- account deletion and cross-user authorization;
- password reset only after SMTP is configured;
- OpenAI recognition, review-before-save, and temporary S3 object cleanup;
- web and worker after restart/reboot;
- absence of keys, raw provider responses, images, and medical data in logs.

Keep `ALLOW_INDEXING=false` and `robots.txt` disallowing crawling until this
check succeeds. Enabling indexing requires a separate reviewed change to both
the environment and `public/robots.txt`.

# Pressure Diary

A mobile-first blood pressure diary built with Ruby on Rails. Enter readings by hand, or take a photo of your monitor and let an OpenAI vision model read the values. You always confirm them before anything is saved.

[Русская версия](README.ru.md)

<p>
  <img src="docs/screenshots/new.webp" width="240" alt="New measurement">
  <img src="docs/screenshots/history.webp" width="240" alt="History">
  <img src="docs/screenshots/statistics.webp" width="240" alt="Statistics">
</p>

## Features

- Accounts, manual readings, series of readings, history and tags
- Reading values from a photo of the monitor with a pluggable OpenAI vision provider
- Date and time taken from the photo's file name, when it holds a full, unambiguous timestamp
- 7- and 30-day statistics with charts and an accessible table of exact values
- CSV export of confirmed readings
- English and Russian interface: the browser's language is used first, and the user can change it

## Stack

Ruby 4.0.10 · Rails 8.1.3 · PostgreSQL 17 · Hotwire · Solid Queue · libvips · Minitest · Docker Compose

## Getting started

You need only Docker and Docker Compose. Ruby, Rails, PostgreSQL and system libraries run inside the containers.

```bash
make build
make db-prepare
make dev
```

The app runs at http://localhost:3000. `make dev` starts the web app, PostgreSQL and a separate worker, all from one image. The worker processes photos through Solid Queue, which is backed by PostgreSQL.

Common commands (`make help` lists them all):

```bash
make dev / make down          # start and stop the local environment
make console / make shell     # Rails console or shell in a one-off web container
make db-prepare / make migrate
make test / make lint / make security / make check
make logs                     # app, worker and PostgreSQL logs
```

The make targets are thin wrappers around `docker compose`.

## Configuration

Local development works with the defaults in `compose.yaml`. To change them, copy `.env.example` to `.env`, which git ignores. The main variables are `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB`, `POSTGRES_TEST_DB`, `DB_HOST`, `DB_PORT` and `MAILER_FROM`.

Photo recognition is off by default (`RECOGNITION_PROVIDER=disabled`). In that mode no photo is attached and the app offers manual entry. To turn it on, set these only in your local `.env` or a secret manager:

```env
RECOGNITION_PROVIDER=openai
OPENAI_API_KEY=your-secret-key
OPENAI_VISION_MODEL=gpt-5.6-luna
OPENAI_TIMEOUT_SECONDS=20
RECOGNITION_MAX_ATTEMPTS=3
```

Never put the key in `.env.example`, the Docker image, logs or the repository. A fake provider exists only for automated tests. Outside the test environment, `RECOGNITION_PROVIDER=fake` is treated as `disabled`, and there is no automatic fallback from OpenAI to fake.

## Privacy and safety by design

- **Photos are cleaned first.** The original photo is never sent to the provider: OpenAI receives only a normalized JPEG with metadata removed.
- **Files are temporary.** Both files get random technical names and are deleted at every end of processing. The full API response, the image and base64 data are not stored.
- **Failures save nothing.** A failed recognition creates no reading and does not fill in guessed values.
- **Supported uploads.** JPEG, PNG and WebP, up to 10 MB and 40 megapixels. HEIC/HEIF is rejected for now, because the codec is not yet covered by a reproducible end-to-end test inside the image.
- **File names.** The original file name is not stored. If its timestamp is missing, ambiguous or too far in the future, the user's current local time is used, and editing the time marks the source as `manual`.
- **No medical advice.** Statistics show daily averages and keep days without readings visible as gaps. The app shows no diagnostic zones and gives no medical advice.
- **Safe CSV export.** The export guards text fields against spreadsheet formula injection and is served with `Cache-Control: no-store`.
- **Account deletion.** Deleting an account removes its readings, series, tags, recognition attempts and related temporary images.

## Production

Production Compose, server preparation, backups, restore checks, updates, rollback, HTTPS checks and secret rotation are described in [`docs/production.md`](docs/production.md).

## Author

Pavel Pestov · [pavelpestov.com](https://pavelpestov.com/projects/pressure-diary/)

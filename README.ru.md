# Pressure Diary

Mobile-first дневник артериального давления на Ruby on Rails. Реализованы этапы 0–6: аккаунты, ручные измерения, серии, история, теги, безопасная временная обработка фотографий, дата из имени файла, подключаемый OpenAI vision provider, статистика за 7/30 дней и CSV-экспорт. Интерфейс доступен на английском и русском; начальный язык определяется по настройкам браузера и может быть изменён пользователем.

## Требования

Нужны только Docker и Docker Compose. Ruby, Rails, Bundler, PostgreSQL и системные библиотеки устанавливаются внутри контейнеров.

Закреплённый стек:

- Ruby 4.0.10;
- Rails 8.1.3;
- PostgreSQL 17;
- Hotwire;
- Solid Queue;
- libvips;
- Minitest.

## Первый запуск

```bash
make build
make db-prepare
make dev
```

Приложение будет доступно на `http://localhost:3000`.

`make dev` запускает `web`, PostgreSQL и отдельный `worker` из одного application image. Worker обрабатывает фотографии через PostgreSQL-backed Solid Queue.

## Основные команды

Все команды и короткие пояснения можно посмотреть в любой момент:

```bash
make help
```

Чаще всего понадобятся:

```bash
# Запуск и остановка локального окружения
make dev
make down

# Rails console и shell внутри одноразового web-контейнера
make console
make shell

# База данных
make db-prepare
make migrate

# Тесты, стиль и безопасность
make test
make lint
make security
make check

# Логи приложения, worker и PostgreSQL
make logs
```

Make-команды являются короткими оболочками над `docker compose`; Ruby и Rails по-прежнему не требуются на хосте. Команды staging/production будут добавлены после выбора платформы развёртывания, способа хранения секретов и стратегии отката.

## Конфигурация

Значения для локальной разработки уже имеют безопасные development defaults в `compose.yaml`. При необходимости скопируйте `.env.example` в `.env` и измените их. `.env` исключён из контроля версий.

Основные переменные:

- `POSTGRES_USER`;
- `POSTGRES_PASSWORD`;
- `POSTGRES_DB`;
- `POSTGRES_TEST_DB`;
- `DB_HOST`;
- `DB_PORT`;
- `MAILER_FROM`.

Распознавание по умолчанию отключено: `RECOGNITION_PROVIDER=disabled`. В этом режиме приложение не создаёт попытку распознавания, не прикрепляет фотографию и предлагает ручной ввод. Для реального распознавания задайте только в локальном `.env` или secret manager:

```env
RECOGNITION_PROVIDER=openai
OPENAI_API_KEY=your-secret-key
OPENAI_VISION_MODEL=gpt-5.6-luna
OPENAI_TIMEOUT_SECONDS=20
RECOGNITION_MAX_ATTEMPTS=3
```

Ключ нельзя добавлять в `.env.example`, Docker image, логи или репозиторий. `FakeRecognizerProvider` с тестовыми значениями доступен только внутри автоматических тестов. Вне test environment значение `RECOGNITION_PROVIDER=fake` безопасно трактуется как `disabled`; автоматического fallback с OpenAI на fake нет.

Production secrets не должны храниться в репозитории.

## Production deployment

Production Compose, server preparation, backups, restore verification, updates,
rollback, HTTPS checks, and secret rotation are documented in
[`docs/production.md`](docs/production.md). Do not use the production runbook
before the server read-only audit and explicit approval of server/DNS changes.

## Реализованные возможности и ограничения

Ручной дневник и pipeline исходное фото → нормализованный JPEG → vision provider → явное подтверждение работают. При отключённом распознавании загрузка обрывается до создания `RecognitionAttempt` и Active Storage blob. Исходное фото никогда не передаётся провайдеру: OpenAI получает только очищенный JPEG без metadata. Исходное фото и JPEG имеют случайные технические имена и удаляются во всех конечных ветках обработки. Полный ответ API, изображение и base64 не сохраняются. Ошибка распознавания не создаёт `Reading` и не подставляет предполагаемые значения. Поддерживаются JPEG, PNG и WebP до 10 МБ и 40 мегапикселей; HEIC/HEIF пока отклоняется, поскольку codec не подтверждён воспроизводимым end-to-end тестом внутри образа.

Дата и время извлекаются только из полного однозначного timestamp в исходном имени файла. Само исходное имя не сохраняется: до записи в Active Storage файл получает случайное техническое имя. Если формат не распознан, дата невозможна/неоднозначна или слишком далеко в будущем, используется текущее локальное время пользователя. Любое видимое изменение времени перед подтверждением помечает источник как `manual`.

Статистика показывает дневные арифметические средние за 7 или 30 локальных календарных дней. Дни без измерений остаются видимыми как пропуски; приложение не показывает диагностические зоны и не даёт медицинских рекомендаций. Графики имеют доступный табличный эквивалент с точными значениями.

CSV-экспорт включает только подтверждённые измерения текущего пользователя: локальные дату и время, timezone, SYS, DIA, пульс, идентификатор серии, теги, комментарий и источники ввода/даты. Экспорт защищает текстовые поля от интерпретации как spreadsheet-формулы и отдаётся с `Cache-Control: no-store`.

Удаление аккаунта удаляет измерения, серии, пользовательские теги, попытки распознавания и связанные временные изображения. Основные маршруты остаются обычными REST-like Rails routes и пригодны для последующей оболочки Hotwire Native без добавления нативного приложения на текущем этапе.

HEIC/HEIF пока не поддерживается, поскольку codec не подтверждён воспроизводимым end-to-end тестом внутри Docker image. Production-развёртывание, secret manager и S3-compatible временное хранилище должны настраиваться отдельно под выбранную платформу.

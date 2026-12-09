# Аудит и дорожная карта: personal-website-prod

**Дата:** 2026-12-09  
**Статус:** Draft

---

## 1. Стек технологий

- **Framework:** Astro 5.x (output: server, SSR)
- **UI:** React 19 + TailwindCSS 4
- **CMS:** Decap CMS (Git Gateway) + Auth.js (GitHub OAuth)
- **Backend:** Node.js 22 (Node adapter для Astro)
- **Контейнеризация:** Docker (multi-stage build), Docker Compose
- **CI/CD:** GitHub Actions → GHCR (ghcr.io/dmitrybond-tech/personal-website-prod)

---

## 2. Структура репозитория

```
personal-website-prod/
├── apps/
│   └── website/              # Основное приложение (Astro)
│       ├── src/
│       │   ├── app/          # Feature-Sliced Design: app layer
│       │   ├── components/   # UI-компоненты
│       │   ├── content/      # Контент (post, about, education...)
│       │   ├── entities/     # FSD: entities
│       │   ├── features/     # FSD: features
│       │   ├── layouts/      # Astro layouts
│       │   ├── pages/        # Маршруты (Astro pages)
│       │   ├── providers/    # React providers
│       │   ├── server/       # Server-side logic (API routes)
│       │   ├── shared/       # Общие утилиты, типы
│       │   ├── styles/       # Глобальные стили
│       │   ├── widgets/      # FSD: widgets
│       ├── scripts/          # Вспомогательные скрипты (migrate, seed, preflight)
│       ├── public/           # Статические ассеты (uploads, logos, favicons)
│       ├── astro.config.ts   # Конфигурация Astro
│       ├── Dockerfile        # Продакшн-сборка (SSR)
│       └── package.json
├── scripts/                  # Скрипты деплоя, миграций, webhook
│   ├── deploy-from-ghcr.sh   # Деплой с VM из GHCR
│   ├── rollback-to-known-good.ps1  # Откат на известный коммит
│   ├── oauth-acceptance-tests.sh
│   └── ...
├── .github/workflows/        # CI/CD пайплайны
│   ├── ci-docker.yml         # Build & Push (workflow_dispatch)
│   ├── docker-ghcr.yml       # Build SSR → GHCR (push to main)
│   ├── deploy-preprod.yml     # Deploy на self-hosted runner
│   ├── deploy-ssg.yml         # SSG build → rsync на VPS
│   └── build-ssg.yml
├── compose.prod.yml           # Docker Compose для продакшн-VM
├── compose.dev.yml            # Docker Compose для локальной разработки
├── Dockerfile                 # Корневой Dockerfile (SSG?)
├── Dockerfile.ssg            # SSG-сборка
├── Dockerfile.dev            # Dev-окружение
├── infra/                    # Инфраструктурные конфиги
│   ├── caddy/                # Caddyfile
│   ├── nginx/                # Nginx конфиги
│   ├── gateway/              # API Gateway (Traefik?)
│   ├── mailcow/              # Mailcow (почтовый сервер?)
│   └── cal/                  # Cal.com интеграция
├── env/                      # Примеры env-файлов
│   ├── cal.example.env
│   ├── mailcow.example.env
│   └── website.example.env
├── env.prod                  # Продакшн-секреты (НЕ КОММИТИТЬ!)
├── env.build                 # Build-time переменные (НЕ КОММИТЬ!)
├── .env.example              # Пример переменных окружения
├── .nvmrc                   # Node версия (22.x?)
└── package.json             # Корневой (workspaces: apps/website)
```

---

## 3. Как запускаются тесты

- **Автотесты:** ОТСУТСТВУЮТ (нет `*.test.ts`, `*.spec.ts`, нет framework типа vitest/jest)
- **Type checking:** `npm run check` (tsc -p apps/website --noEmit)
- **Linting:** ОТСУТСТВУЕТ (нет ESLint, Prettier, Biome в зависимостях)
- **Pre-commit hook:** `.husky/pre-commit` — запускает `normalize-post-fields.mjs` и `git add` изменённых постов

**TODO:** добавить vitest + ESLint + Prettier (согласовать с пользователем)

---

## 4. Как собирается Docker-образ

### Продакшн (SSR)
- Workflow: `.github/workflows/docker-ghcr.yml` (push to main)
- Dockerfile: `apps/website/Dockerfile`
- Теги: `main`, `sha-<commit>`
- Registry: `ghcr.io/dmitrybond-tech/personal-website-prod`

### Preprod
- Workflow: `.github/workflows/ci-docker.yml` (workflow_dispatch)
- Dockerfile: `Dockerfile.ssg` (корень репозитория)
- Теги: `sha-<commit>`, `main`, `latest`

### Deploy на VM
- Скрипт: `scripts/deploy-from-ghcr.sh` (bash, для Linux VM)
- Скрипт: `scripts/rollback-to-known-good.ps1` (PowerShell, для отката)
- Compose: `compose.prod.yml` (локальный), `VPS_COMPOSE_SAMPLE.yml` (на VM)

---

## 5. Как настроен CI/CD

### GitHub Actions workflows
1. `docker-ghcr.yml` — триггер: push to main → build SSR image → push to GHCR
2. `ci-docker.yml` — триггер: workflow_dispatch → build SSG image → push to GHCR
3. `deploy-preprod.yml` — триггер: workflow_dispatch → deploy на self-hosted runner (VM с меткой `preprod`)
4. `deploy-ssg.yml` — триггер: workflow_dispatch → SSG build → rsync на VPS
5. `build-ssg.yml` — (?нужно проверить)

### Self-hosted runner
- Метка: `preprod` (Linux, X64)
- Используется для preprod-деплоя

### Secrets (GitHub)
- `DEPLOY_HOST`, `DEPLOY_USER`, `DEPLOY_SSH_KEY` — для SSH-деплоя на VPS
- `GITHUB_TOKEN` — автоматически для GHCR

---

## 6. Проблемы и вопросы (требуют уточнения пользователя)

### 6.1 Безопасность
- [ ] **КРИТИЧНО:** `env.prod` и `env.build` закоммичены в репозиторий (содержат секреты: `AUTHJS_GITHUB_CLIENT_SECRET`, `DECAP_GITHUB_CLIENT_SECRET`, `AUTH_SECRET`, `CAL_WEBHOOK_SECRET`)
  - **Действие:** удалить из git history (`git filter-branch` или BFG Repo-Cleaner), ротировать все секреты, добавить в `.gitignore` (уже есть, но файлы уже в истории)
  - **Вопрос:** кто имеет доступ к репозиторию? приватный или публичный?

### 6.2 Тестирование
- [ ] Автотесты отсутствуют полностью
  - **Вопрос:** добавить vitest? какие сценарии покрыть в первую очередь (OAuth, CMS, API routes)?

### 6.3 Линтинг
- [ ] Линтеры не настроены (нет ESLint, Prettier)
  - **Вопрос:** использовать ESLint + Prettier или Biome? какие правила (astro/recommended, typescript-eslint)?

### 6.4 Деплой
- [ ] Неясно, какой способ деплоя используется на продакшн-VM:
  - SSR контейнер через `compose.prod.yml`?
  - SSG статика через rsync?
  - Оба варианта?
- [ ] Неясен адрес продакшн-VM (IP или домен)
- [ ] Неясен путь к compose-файлу на VM (`/opt/website/`? `/srv/`?)
- [ ] Неясна стратегия отката: по тегу образа или по коммиту?

### 6.5 Мусор в репозитории
- [ ] В корне много файлов `DECAP_*.diff`, `DECAP_*.md`, `*.patch` — это отладочные артефакты или часть документации?
  - **Действие:** если мусор — удалить, если документация — перенести в `docs/`

### 6.6 Makefile
- [ ] Отсутствует единый интерфейс для команд проекта
  - **Предложение:** создать `Makefile` с целями:
    ```makefile
    .PHONY: dev build test smoke
    
    dev:              ## Запустить dev-сервер
    	npm run dev
    
    build:            ## Собрать продакшн-билд
    	npm run build:prod
    
    test:             ## Запустить тесты (TODO: когда появятся)
    	@echo "Нет автотестов"
    
    smoke:            ## Smoke-check: старт -> проверка HTTP 200 -> остановка
    	./scripts/smoke-check.sh
    ```

---

## 7. Пошаговый план настройки (локальный контур)

### Этап 1: Безопасность (критично)
1. Удалить `env.prod` и `env.build` из индекса Git (`git rm --cached`)
2. Очистить историю (BFG/git-filter-repo) — **требует force-push**
3. Ротировать все секреты (GitHub OAuth, Decap OAuth, Cal.com webhook) — делает пользователь
4. Убедиться, что `.gitignore` покрывает все секреты
5. Задокументировать процесс работы с секретами (1Password? direnv?)

### Этап 2: Инфраструктура
1. Создать `Makefile` с целями: `dev`, `build`, `check`, `test`, `smoke`
2. Создать `scripts/smoke-check.sh` (старт → проверка HTTP 200 → гарантированная остановка)
3. Настроить локальный pre-commit hook (type check)

### Этап 3: Качество кода
1. Добавить vitest для автотестов (покрыть: OAuth flow, CMS integration, API routes)
2. Настроить ESLint + Prettier (или Biome)
3. Добавить workflow для запуска тестов на PR

### Этап 4: Документация и очистка
1. Очистить корень репозитория от мусора (`DECAP_*.diff`, `*.patch`)
2. Перенести документацию в `docs/`
3. Обновить `README.md` (как запустить локально)

---

## 8. Контакты и ссылки

- **Repository:** https://github.com/dmitrybond-tech/personal-website-prod
- **Production:** https://dmitrybond.tech (уточнить)
- **Registry:** ghcr.io/dmitrybond-tech/personal-website-prod
- **CI/CD:** https://github.com/dmitrybond-tech/personal-website-prod/actions

---

**Последнее обновление:** 2026-12-09  
**Фокус:** локальная разработка (деплой отложен)

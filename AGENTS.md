# Agent Instructions: personal-website-prod (Local Development)

**Версия:** 2.0 (2026-12-09)  
**Фокус:** локальная разработка, отладка, запуск

---

## 1. Цикл локальной разработки (SOP)

### 1.1 Анализ и план
- Изучать **только релевантные файлы**:
  - Фокус: `apps/website/src/`, `apps/website/scripts/`, `scripts/`, `astro.config.ts`
  - Игнорировать: `node_modules/`, `.git/`, `dist/`, `.astro/`, бинарные ассеты
- Для нетривиальных задач (изменение >3 файлов, новая фича):
  1. Кратко описать план правок
  2. Дождаться подтверждения пользователя

### 1.2 Реализация и локальная верификация
**Пайплайн:**
1. Внести точечные правки (минимальный blast radius)
2. Прогнать проверки:
   ```bash
   make check    # tsc --noEmit (type checking)
   make test     # vitest (когда появятся тесты)
   ```
3. Запустить приложение локально:
   ```bash
   make dev      # astro dev --host --port 4321 --strictPort
   ```
4. Выполнить smoke-check (в отдельном терминале):
   ```bash
   make smoke    # curl http://localhost:4321 → ожидание HTTP 200 OK
   ```
5. **Гарантированно остановить процесс:**
   - Скрипт `make smoke` автоматически убивает процесс после проверки
   - Ручная проверка: `Ctrl+C` в терминале с `make dev`
   - Убедиться, что порт свободен: `netstat -ano | findstr :4321` (Windows)

**Правило остановки:** если после 2–3 итераций ошибка не решается — остановиться, приложить лог, предложить эскалацию на Gemini.

### 1.3 Контрольная точка — перед `git commit`
**Обязательные шаги:**
1. Проверить изменения:
   ```bash
   git status --short
   git diff --stat
   ```
2. Убедиться, что **не попадают секреты:**
   - `.env`, `.env.local`, `env.prod`, `env.build` (уже в `.gitignore`)
   - `*.key`, `*.pem`, `*.secret`
3. Показать пользователю:
   - Краткое резюме изменений
   - Вывод проверок (успех/провал)
   - **Запросить явное подтверждение** перед `git commit` и `git push`

---

## 2. Правила безопасности

### 2.1 Никаких секретов в коде и логах
- **Запрещено:**
  - Коммитить `.env`, `env.prod`, `env.build`, `*.key`, `*.pem`, `*.secret`
  - Выводить содержимое секретных файлов в консоль (`cat env.prod`)
  - Логировать значения секретов
- **Разрешено:**
  - Проверка существования: `test -f env.prod`
  - Подсчёт строк: `wc -l env.prod`

### 2.2 Детерминированные команды
- Использовать единые команды проекта через `Makefile`:
  - `make dev` — запуск dev-сервера
  - `make build` — продакшн-сборка
  - `make check` — type checking
  - `make test` — автотесты (когда появятся)
  - `make smoke` — smoke-check с автоочисткой

### 2.3 Минимальный blast radius
- Не делать несогласованный рефакторинг соседних модулей без необходимости
- Если нужно изменить общий код (`util`, `lib`, `config`) — согласовать с пользователем

---

## 3. Структура проекта (кратко)

```
personal-website-prod/
├── apps/website/          # Основное приложение (Astro SSR)
│   ├── src/
│   │   ├── app/           # Application layer (FSD)
│   │   ├── components/    # UI-компоненты
│   │   ├── content/       # Контент (post, about, education)
│   │   ├── pages/         # Маршруты Astro
│   │   ├── server/        # API routes
│   │   └── ...
│   ├── scripts/           # Вспомогательные скрипты
│   ├── public/            # Статические ассеты
│   ├── astro.config.ts
│   └── package.json
├── scripts/               # Скрипты деплоя, миграций, webhook
├── .github/workflows/     # CI/CD (не трогаем пока)
├── compose.dev.yml         # Docker Compose для локальной разработки
├── package.json            # Корневой (workspaces)
└── Makefile               # Единый интерфейс команд (TODO: создать)
```

---

## 4. Команды локальной разработки

### Основные (через Makefile)
```bash
make dev          # Запустить dev-сервер (Astro, порт 4321)
make build        # Собрать продакшн-билд
make check        # Type checking (tsc --noEmit)
make test         # Автотесты (TODO: когда появятся)
make smoke        # Smoke-check: старт -> HTTP 200 -> остановка
```

### Dev-сервер
```bash
npm run dev                          # Astro dev (порт 4321)
npm run dev:cms                      # Astro + Decap proxy (порт 4321 + 8081)
```

### Build
```bash
npm run build                        # Продакшн-сборка Astro
npm run build:prod                    # С переключением на prod-конфиг CMS
```

### Type checking
```bash
npm run check                         # tsc -p apps/website --noEmit
```

### Контент (CMS)
```bash
npm run cms:sanitize                   # Санитизировать конфиг Decap CMS
npm run cms:inspect                   # Инспекция дубликатов
npm run cms:preflight                 # Pre-flight проверка
npm run cms:devcfg                   # Переключить на dev-конфиг
npm run cms:prodcfg                  # Переключить на prod-конфиг
```

### Контент (материалы)
```bash
cd apps/website
npm run content:pull                   # Pull контента из CMS
npm run content:normalize-media        # Нормализовать пути к медиа
npm run content:sanitize               # Санитизировать frontmatter
npm run content:format                 # Форматировать markdown
```

### Иконки
```bash
npm run icons:rebuild                  # Пересобрать бандл иконок
npm run icons:collect                  # Собрать иконки из контента
```

---

## 5. Проблемы (требуют решения)

### 5.1 Критично: секреты в Git
- `env.prod` и `env.build` были закоммичены (содержат OAuth секреты)
- **Выполнено:** `git rm --cached` (staged), правила в `.gitignore` подтверждены
- **Осталось:** очистка истории (git-filter-repo/BFG) — команда подготовлена, **ожидает отдельного подтверждения пользователя** (force-push!)

### 5.2 Отсутствуют автотесты
- Нет framework (vitest/jest), нет тестов
- **План:** добавить vitest, покрыть критичную логику (OAuth, CMS, API routes)
- **Статус:** готов к настройке после подтверждения

### 5.3 Отсутствуют линтеры
- Нет ESLint/Prettier/Biome
- **План:** настроить (выбор: ESLint+Prettier или Biome)
- **Статус:** ожидается решение пользователя

### 5.4 Мусор в корне
- 70 файлов: 20 `*.diff`/`*.patch` + 50 отладочных `*.md` (DECAP_*/DEBUG_*), ~684 KB, все отслеживаются git
- **Действие:** удалить или перенести в `docs/archive/`
- **Статус:** список составлен, ожидается подтверждение (ничего не удаляется без него)

### 5.5 `make` не установлен
- Makefile готов, но бинарник `make` отсутствует в git-bash
- **Установка:** `winget install GnuMake.Make` (или через scoop/choco)
- До установки команды дублируются напрямую: `bash scripts/smoke-check.sh`, `npm run check`

---

## 6. Пошаговый план (локальный контур)

### Этап 1: Безопасность
1. Удалить `env.prod` и `env.build` из индекса Git
2. Очистить историю (BFG/git-filter-repo) — **требует force-push**
3. Ротировать секреты (делает пользователь)

### Этап 2: Инфраструктура
1. ~~Создать `Makefile` с целями: `dev`, `build`, `check`, `test`, `smoke`~~ ✅ готов (нужен бинарник `make`)
2. ~~Создать `scripts/smoke-check.sh` (старт → проверка HTTP 200 → гарантированная остановка)~~ ✅ готов, проверен (OK, порт освобождается)
3. Настроить локальный pre-commit hook (type check)

### Этап 3: Качество кода
1. Добавить vitest (покрыть: OAuth flow, CMS integration, API routes)
2. Настроить ESLint + Prettier (или Biome)
3. Добавить workflow для запуска тестов на PR

### Этап 4: Очистка
1. Удалить/перенести мусор из корня (`DECAP_*.diff`, `*.patch`)
2. Обновить `README.md` (как запустить локально)

---

## 7. Ссылки

- **Repository:** https://github.com/dmitrybond-tech/personal-website-prod
- **CI/CD:** https://github.com/dmitrybond-tech/personal-website-prod/actions (не трогаем пока)

---

**Последнее обновление:** 2026-12-09  
**Фокус:** локальная разработка (деплой отложен)

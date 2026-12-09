# Makefile для локальной разработки
# Использование: make <target>

.PHONY: help dev build check test smoke clean

# По умолчанию показать справку
help:
	@echo "Доступные цели:"
	@echo "  make dev          - Запустить dev-сервер (Astro, порт 4321)"
	@echo "  make build        - Собрать билд (workspace apps/website)"
	@echo "  make check        - Type checking (tsc --noEmit)"
	@echo "  make test         - Автотесты (TODO: когда появятся)"
	@echo "  make smoke        - Smoke-check: старт -> HTTP 200 -> остановка"
	@echo "  make clean        - Очистить временные файлы"

# Запустить dev-сервер
dev:
	npm run dev

# Собрать билд (workspace apps/website)
build:
	npm run build

# Type checking (workspace apps/website: tsc -p . --noEmit)
check:
	npm run check -w apps/website

# Автотесты (заглушка)
test:
	@echo "Автотесты не настроены. Планируется добавление vitest."
	@exit 0

# Smoke-check: запустить -> проверить HTTP 200 -> остановить
smoke:
	@echo "Запуск smoke-check..."
	@bash scripts/smoke-check.sh

# Очистка временных файлов
clean:
	@rm -rf .astro apps/website/.astro apps/website/dist node_modules/.cache
	@echo "Готово."

#!/usr/bin/env bash
# scripts/smoke-check.sh
# Smoke-check локального контура: старт приложения -> проверка HTTP 200 на / -> ГАРАНТИРОВАННАЯ остановка.
#
# Использование:
#   make smoke                     (из корня репозитория)
#   bash scripts/smoke-check.sh    (напрямую)
#
# Переменные окружения:
#   SMOKE_PORT     порт приложения (default: 4321)
#   SMOKE_TIMEOUT   секунд ожидания старта (default: 120)
#   SMOKE_CMD       команда запуска (default: "npm run dev")
#
# Гарантии остановки:
#   - trap EXIT/INT TERM убивает процесс-обёртку и всё, что слушает порт;
#   - после убийства скрипт ждёт освобождения порта (до 10 с) и репортит, если порт занят.
set -u

PORT="${SMOKE_PORT:-4321}"
MAX_WAIT="${SMOKE_TIMEOUT:-120}"
CMD="${SMOKE_CMD:-npm run dev}"
URL="http://127.0.0.1:${PORT}/"
LOG="$(mktemp)"
BODY_FILE="$(mktemp)"

case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) IS_WIN=1 ;;
  *)                    IS_WIN=0 ;;
esac

# MSYS конвертирует аргументы вида /dev/null в Windows-путь для нативных бинарников
# (curl/netstat) -> отключаем path conversion на время работы скрипта.
if [ "$IS_WIN" = 1 ]; then
  export MSYS_NO_PATHCONV=1
fi

# PIDs, слушающих PORT (Windows netstat / POSIX lsof|ss)
pids_on_port() {
  if [ "$IS_WIN" = 1 ]; then
    netstat -ano 2>/dev/null | awk -v port=":${PORT}" '$2 ~ port"$" && toupper($4)=="LISTENING" {print $5}' | sort -u
  elif command -v lsof >/dev/null 2>&1; then
    lsof -tiTCP:"$PORT" -sTCP:LISTEN 2>/dev/null | sort -u
  elif command -v ss >/dev/null 2>&1; then
    ss -ltnp 2>/dev/null | awk -v port=":${PORT}" '$4 ~ ":"port"$"' | grep -oE 'pid=[0-9]+' | cut -d= -f2 | sort -u
  fi
}

kill_pids() {
  local pids pid
  pids="$(pids_on_port)"
  [ -z "$pids" ] && return 0
  if [ "$IS_WIN" = 1 ]; then
    for pid in $pids; do
      taskkill /PID "$pid" /T /F >/dev/null 2>&1 || true
    done
  else
    # shellcheck disable=SC2086
    kill $pids 2>/dev/null || true
  fi
}

cleanup() {
  local rc=$? i
  [ -n "${SERVER_PID:-}" ] && kill "$SERVER_PID" >/dev/null 2>&1 || true
  kill_pids
  for i in 1 2 3 4 5 6 7 8 9 10; do
    [ -z "$(pids_on_port)" ] && break
    sleep 1
  done
  if [ -n "$(pids_on_port)" ]; then
    echo "[smoke] WARNING: порт ${PORT} всё ещё занят после очистки (PIDs: $(pids_on_port | tr '\n' ' '))" >&2
  fi
  rm -f "$BODY_FILE" "$LOG" 2>/dev/null || true
  exit "$rc"
}
trap cleanup EXIT INT TERM

# --- Pre-check: порт должен быть свободен ---
if [ -n "$(pids_on_port)" ]; then
  echo "[smoke] ERROR: порт ${PORT} уже занят (PIDs: $(pids_on_port | tr '\n' ' ')). Останови процесс и повтори." >&2
  exit 1
fi

# --- Старт ---
cd "$(dirname "$0")/.." || exit 1
echo "[smoke] Старт: ${CMD}  (URL: ${URL}, лог: ${LOG}, таймаут: ${MAX_WAIT}s)"
( eval "$CMD" ) >"$LOG" 2>&1 &
SERVER_PID=$!

# --- Ожидание HTTP 200 ---
deadline=$(( $(date +%s) + MAX_WAIT ))
code=000
while [ "$(date +%s)" -lt "$deadline" ]; do
  # %{http_code} печатает 000 при отсутствии ответа; код выхода curl не важен
  code="$(curl -sL -o "$BODY_FILE" -w '%{http_code}' --max-time 5 --max-redirs 5 "$URL" 2>/dev/null || true)"
  code="${code: -3}"
  [ "$code" = "200" ] && break
  # ранний выход, если процесс уже мёртв
  if ! kill -0 "$SERVER_PID" 2>/dev/null; then
    code="DEAD"
    break
  fi
  sleep 2
done

# --- Результат ---
if [ "$code" = "200" ]; then
  echo "[smoke] OK: ${URL} -> HTTP 200"
  exit 0
fi

echo "[smoke] FAIL: нет HTTP 200 за ${MAX_WAIT}s (код: ${code}). Последние 40 строк лога:" >&2
tail -n 40 "$LOG" >&2
exit 1
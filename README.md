# ServiceUSB Studio PRO

Веб-студия конфигурации и Windows-сборщик загрузочной флешки сервисника (Ventoy, Windows 10/11 ISO через Fido, Winget, aria2, `curl -C -`, Office 2021/2024 офлайн, драйверпаки SDI/SDIO, уведомления и автономный HTML-справочник).

## Структура проекта

- `src/` — React + TypeScript + Tailwind веб-студия (каталог 44 утилит, настройка драйверпаков, уведомлений, симулятор сборки, генерация ZIP-комплекта).
- `src/templates/` — шаблоны PowerShell-скриптов (`Build-ServiceUSB.ps1`, `ServiceUSB-GUI.ps1`) и вспомогательных файлов.
- `scripts/generate-bundle.ts` — CLI-генератор комплекта скриптов из конфигурации каталога.
- `launcher/` — нативный Go-лаунчер для Windows (`ServiceUSB-Builder-Pro.exe`) с UAC-повышением, встроенным payload (`go:embed`), проверкой обновлений из GitHub Releases и SHA-256 верификацией.
- `.github/workflows/build-exe.yml` — CI/CD: тесты, typecheck, сборка фронта, проверка Go/PowerShell и публикация релизов.

## Режимы работы

1. **Режим 1** — Установка Ventoy на USB-накопитель (MBR/GPT) и загрузка полного комплекта утилит.
2. **Режим 2** — Докачка/обновление утилит на уже размеченную флешку с Ventoy.
3. **Режим 3** — Обновление Ventoy на флешке без потери данных.
4. **Режим 4** — Сборка комплекта в локальную папку на диске.

## Аргументы командной строки (`ServiceUSB-Builder-Pro.exe`)

- Без аргументов — запуск WPF GUI-оболочки (`ServiceUSB-GUI.ps1`).
- `--console` — запуск консольного сборщика (`Build-ServiceUSB.ps1`).
- `--debug` — запуск GUI с видимой консолью PowerShell для диагностики ошибок.
- `--update-only` — только проверка/скачивание обновлений без запуска окна.

## Конфигурация обновлений (`update.json`)

При необходимости рядом с `ServiceUSB-Builder-Pro.exe` можно создать `update.json`:

```json
{
  "repo": "Malik-246/ServiceUSB-Builder-Pro",
  "token": "",
  "auto_update": true,
  "self_update": true,
  "overwrite_tools_json": false
}
```

> Поле `token` требуется только для приватного репозитория (read-only токен с правом `Contents`).

## Локальная разработка и проверка

```bash
npm ci
npm test          # Модульные тесты (tsx --test src/utils/*.test.ts)
npm run lint      # Проверка TypeScript (tsc --noEmit)
npm run build     # Сборка веб-студии (vite build)
```

Сборка Go-лаунчера на Windows/Linux:

```bash
cd launcher
go test ./...
GOOS=windows GOARCH=amd64 CGO_ENABLED=0 go build -trimpath -ldflags "-s -w -H windowsgui" -o ServiceUSB-Builder-Pro.exe .
```

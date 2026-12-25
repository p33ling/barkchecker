# Bark Checker

## 1.0.2 · 2026-12-25

🎉 **Поздравляем с выходом Bark Checker 1.0.2!** С мартовского релиза прошло больше полугода. Спасибо всем, кто продолжал пользоваться программой и ждал обновления!

### Что нового

- Передайте несколько файлов одной командой или проверьте целую папку через `barkchecker --all`.
- Используйте `--summary` для короткого отчёта и `--no-input` для запуска без вопросов. Код выхода `0` означает отсутствие предупреждений, `1` — находки, `2` — ошибку.
- Установите программу без `sudo` через `bash install.sh --local`. Из распакованного архива можно установить её без сети с флагом `--offline`.

### Что исправили

- Сканер считает передачу загрузки из `curl` или `wget` в оболочку один раз на строку. Ошибка чтения базы или извлечения строк из `.bundle` больше не даёт ложный результат «ОК».
- Программа не зависает при закрытом вводе. Одноимённые файлы в карантине хранятся отдельно. Журнал больше не копирует проверяемые строки.
- Установщик и обновления используют актуальный адрес репозитория. Если версия 1.0.1 не обновляется, запустите новый `install.sh` и выберите «Переустановить».

[Инструкция на русском](https://github.com/p33ling/barkchecker/blob/v1.0.2/README.ru.md) · [Скачать установщик](https://github.com/p33ling/barkchecker/releases/download/v1.0.2/install.sh)

### English

🎉 **Welcome back!** This is our first release in over six months. Thank you for sticking with Bark Checker.

Scan multiple files or a directory with `--all`. Use `--summary` for totals or `--no-input` for unattended scans. Exit codes distinguish clean results (`0`), findings (`1`) and errors (`2`).

This release fixes duplicate pipeline findings, avoids prompts on closed input, keeps same-name quarantined files separate and stops writing source lines to the log. Extraction and database errors are reported explicitly.

Download `install.sh` and `SHA256SUMS` below. Check the installer with `sha256sum -c SHA256SUMS` and run `bash install.sh --local` for a per-user installation. If the 1.0.1 updater cannot reach the old address, run `bash install.sh` and choose **Reinstall**. [Full instructions](https://github.com/p33ling/barkchecker/blob/v1.0.2/README.md)

## 1.0.1 · 2026-03-22

Added a count of critical matches before the quarantine prompt and updated the installation instructions.

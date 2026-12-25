#!/usr/bin/env bash
# Standalone installer for Bark Checker. Run as your normal user.
set -o pipefail
umask 077

# Older releases instructed users to start this script with sudo. Switch back
# before touching the user's home, and elevate only the system binary install.
if (( EUID == 0 )) && [[ -n ${SUDO_USER:-} && $SUDO_USER != root ]]; then
    exec sudo -H -u "$SUDO_USER" -- bash "$(readlink -f -- "$0")" "$@"
fi

target=/usr/local/bin/barkchecker
config="${HOME:?HOME is required}/.barkchecker"
offline=0
branch=main
channel=stable
ui_lang=en
elevate=()
for arg in "$@"; do
    case $arg in
        --local) target="$HOME/.local/bin/barkchecker" ;;
        --offline) offline=1 ;;
        -h|--help) echo 'Usage: bash install.sh [--local] [--offline]'; exit 0 ;;
        *) printf 'Unknown option: %q\n' "$arg" >&2; exit 2 ;;
    esac
done
if [[ $target == /usr/local/bin/barkchecker ]] && (( EUID != 0 )); then elevate=(sudo); fi

say() {
    if [[ $ui_lang == ru ]]; then printf '%s\n' "$2"; else printf '%s\n' "$1"; fi
}

die() {
    say "Error: $1" "Ошибка: $2" >&2
    exit 2
}

choose() {
    while read -r -p '> ' choice; do
        case $choice in
            1|2) return 0 ;;
            3) if [[ $1 == 3 ]]; then return 0; fi ;;
        esac
        say 'Invalid choice.' 'Неверный выбор.'
    done
    die 'No input. Run from a terminal.' 'Нет ввода. Запустите из терминала.'
}

fetch() {
    local url="https://raw.githubusercontent.com/p33ling/barkchecker/$branch/$1"
    if command -v curl >/dev/null; then
        curl -fsSL --connect-timeout 10 --max-time 60 --proto '=https' -o "$stage/$1" "$url" || return 1
    elif command -v wget >/dev/null; then
        wget -q --https-only --timeout=30 --tries=2 -O "$stage/$1" "$url" || return 1
    else
        die 'Install curl or wget.' 'Установите curl или wget.'
    fi
    [[ -s $stage/$1 ]]
}

get_files() {
    local path src
    mkdir -p -- "$stage/db" || return 1
    if (( offline )); then
        src=$(dirname -- "$(readlink -f -- "$0")") || return 1
        for path in barkchecker version.txt db_version.txt db/sh.db db/bundle.db; do
            cp -- "$src/$path" "$stage/$path" || return 1
        done
        return 0
    fi
    say '1) Stable (main)   2) Beta' '1) Стабильный (main)   2) Бета'
    choose 2
    if [[ $choice == 2 ]]; then branch=beta; channel=beta; fi
    say 'Downloading Bark Checker…' 'Скачиваем Bark Checker…'
    if ! fetch version.txt; then
        [[ $branch == beta ]] || return 1
        say 'Beta unavailable. Trying stable.' 'Канал beta недоступен. Пробуем stable.'
        branch=main
        channel=stable
        fetch version.txt || return 1
    fi
    for path in barkchecker db_version.txt db/sh.db db/bundle.db; do
        fetch "$path" || return 1
    done
}

verify_files() {
    local dbver db
    version=$(<"$stage/version.txt")
    dbver=$(<"$stage/db_version.txt")
    [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+([.-][0-9A-Za-z.-]+)?$ && $dbver =~ ^[0-9]+(\.[0-9]+)+$ ]] || return 1
    grep -Fxq "PROGRAM_VERSION=\"$version\"" "$stage/barkchecker" && bash -n "$stage/barkchecker" || return 1
    for db in "$stage/db/sh.db" "$stage/db/bundle.db"; do
        awk -F '|' 'NF < 3 || $1 !~ /^(critical|warning|info)$/ || !$2 || !length($3) {exit 1}
                    END {if (!NR) exit 1}' "$db" || return 1
    done
}

install_files() {
    mkdir -p -- "$config/db" "$config/.quarantine" || return 1
    if [[ $target == "$HOME/.local/bin/barkchecker" ]]; then
        mkdir -p -- "$HOME/.local/bin" || return 1
    fi
    printf 'LANGUAGE="%s"\nCHANNEL="%s"\nWELCOMED=""\n' "$ui_lang" "$channel" > "$stage/settings.conf" || return 1
    "${elevate[@]}" install -m 755 -T -- "$stage/barkchecker" "$target" || return 1
    install -m 600 -- "$stage/db/sh.db" "$stage/db/bundle.db" "$config/db/" &&
        install -m 600 -- "$stage/db_version.txt" "$config/db/" &&
        install -m 600 -T -- "$stage/settings.conf" "$config/settings.conf"
}

printf 'Bark Checker\n1) Русский   2) English\n'
choose 2
if [[ $choice == 1 ]]; then ui_lang=ru; fi

if [[ -e $target || -L $target ]]; then
    printf '%q\n' "$target"
    say '1) Reinstall   2) Uninstall   3) Exit' '1) Переустановить   2) Удалить   3) Выйти'
    choose 3
    case $choice in
        2)
            "${elevate[@]}" rm -f -- "$target" || die 'Uninstall failed.' 'Не удалось удалить программу.'
            say "Removed. User data and quarantine kept in $config." "Программа удалена. Данные и карантин сохранены в $config."
            exit 0 ;;
        3) exit 0 ;;
    esac
fi

stage=$(mktemp -d "${TMPDIR:-/tmp}/barkchecker-install.XXXXXXXX") || exit 2
trap 'rm -rf -- "$stage"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

get_files || die 'Could not get all files.' 'Не удалось получить все файлы.'
verify_files || die 'Invalid program or database.' 'Ошибка проверки программы или базы.'
install_files || die 'Installation failed.' 'Ошибка установки.'

say "Installed Bark Checker $version ($channel)." "Bark Checker $version установлен ($channel)."
printf '  %q --help\n' "$target"
if [[ $target == "$HOME/.local/bin/barkchecker" && :$PATH: != *":$HOME/.local/bin:"* ]]; then
    say 'Add ~/.local/bin to PATH to run barkchecker by name.' 'Чтобы запускать barkchecker по имени, добавьте ~/.local/bin в PATH.'
fi

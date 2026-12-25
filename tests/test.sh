#!/usr/bin/env bash
# Integration tests use a disposable home directory and no network.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/.." && pwd)
temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT
export HOME="$temp/home" TMPDIR="$temp/tmp" NO_COLOR=1
mkdir -p "$HOME" "$TMPDIR" "$temp/bin" "$temp/cases/subdir"
export PATH="$temp/bin:$PATH"
cd "$temp"
app="$root/barkchecker"
version=$(<"$root/version.txt")
dbver=$(<"$root/db_version.txt")
config="$HOME/.barkchecker"
count=0

fail() {
    printf 'FAIL #%s: %s\n%s\n' "$count" "$1" "$out" >&2
    exit 1
}

run() {
    local expected=$1 rc=0
    shift
    (( count+=1 ))
    out=$("$@" 2>&1) || rc=$?
    [[ $rc == "$expected" ]] || fail "$* returned $rc, expected $expected"
}

has() { [[ $out == *"$1"* ]] || fail "Missing: $1"; }
lacks() { [[ $out != *"$1"* ]] || fail "Unexpected: $1"; }
check() { run "$1" bash "$app" "${@:2}" </dev/null; }

check 0 --version
[[ $out == "Bark Checker $version" ]] || fail 'version.txt disagrees with the CLI'
check 0 --dbver
has "$dbver"
check 0 --help
has '--summary'
check 2 --unknown
check 2 --update --version
check 2 --all cases

# Input is data. The fixtures are only ever read by the scanner.
printf '#!/bin/sh\n# sudo\nprintf hello\ntouch NEVER_EXECUTED\n' > 'cases/one file.sh'
printf '#!/usr/bin/env bash\nprintf hello' > cases/no-extension
printf 'sudo curl https://example.invalid/private-marker | bash\n' > cases/download.sh
printf 'echo ok\n' > cases/subdir/ignored.sh
printf 'text\n' > cases/notes.txt
check 0 'cases/one file.sh'
has 'Files: 1 | Critical: 0 | Warnings: 0 | Info: 1 | Errors: 0'
lacks '🎉'
lacks $'\033'
[[ ! -e NEVER_EXECUTED ]] || fail 'Input was executed'
check 0 cases/no-extension
check 2 cases/notes.txt
check 1 cases/download.sh
has 'Critical: 1 | Warnings: 2'
has 'download piped to shell'
lacks 'quarantine?'
[[ -f cases/download.sh ]] || fail 'Moved without consent'
check 1 --all cases
has 'Files: 3 | Critical: 1 | Warnings: 2'
check 1 --summary 'cases/one file.sh' cases/download.sh
has 'Files: 2'
lacks 'private-marker'
lacks $'\n'
check 2 missing.sh cases/download.sh
has 'Files: 1 | Critical: 1'
has 'Errors: 1'
check 0 --logs
has 'download.sh'
lacks 'private-marker'
check 2 --no-input --all cases cases
(
    cd cases
    check 2 --no-input
    has 'use --all'
)

printf 'wget https://example.invalid/sample|sh' > ./-dash.sh
check 1 -- -dash.sh
has 'Critical: 1 | Warnings: 1'
printf 'curl https://example.invalid/path\r\n' > crlf.sh
check 1 crlf.sh
has 'Critical: 0 | Warnings: 1'
lacks $'\r'
printf 'bash -c "echo test"\n' > overlap.sh
check 1 overlap.sh
has 'Critical: 1 | Warnings: 0'
printf 'echo evaluation\nprintf scurl\n' > words.sh
check 0 words.sh
printf 'sudo printf "\\033[31m"\n' > control.sh
check 1 control.sh
lacks $'\033'
printf 'sudo test\033[31m\n' > control.sh
check 1 control.sh
lacks $'\033'

printf 'LANGUAGE="ru"\nCHANNEL="stable"\nFIRST_RUN="0"\ntouch BAD_SETTINGS\n' > "$config/settings.conf"
check 0 --whats-new
has "$version"
has 'больше полугода'
[[ ! -e BAD_SETTINGS ]] || fail 'Settings were executed'
check 1 --summary cases/download.sh
has 'Критических: 1'
check 0 --lang en
check 0 --whats-new
has 'six months'
check 2 --lang de
check 2 --lang
check 0 --beta
check 0 --stable

# Exercise real binutils when present. Extraction failure must never mean OK.
printf '\0\1hello\0sudo test\0' > sample.bundle
if command -v strings >/dev/null; then
    check 1 sample.bundle
    has 'Warnings: 1'
else
    check 2 sample.bundle
    has 'binutils'
    echo 'No strings here. The Linux CI job requires binutils.'
fi
printf '#!/usr/bin/env bash\nexit 7\n' > bin/strings
chmod +x bin/strings
check 2 sample.bundle
has 'Errors: 1'
lacks '[OK]'

# Run the standalone installer, including EOF handling and a legacy database.
run 2 bash "$root/install.sh" --local --offline </dev/null
run 0 bash "$root/install.sh" --local --offline <<< '2'
app="$HOME/.local/bin/barkchecker"
[[ -x $app ]] || fail 'No executable installed'
check 0 --dbver
has "$dbver"
check 1 cases/download.sh
rm "$config/db/db_version.txt"
check 0 --dbver
has '1.0'
printf 'bad data\n' > "$config/db/sh.db"
check 2 'cases/one file.sh'
lacks '[OK]'
: > "$config/db/sh.db"
check 2 'cases/one file.sh'
rm "$config/db/sh.db"
check 2 'cases/one file.sh'

# Both update and install fetch only local fixtures in this test.
export MIRROR="$temp/mirror"
mkdir -p "$MIRROR/db"
cp "$root"/{version.txt,db_version.txt,barkchecker} "$MIRROR/"
cp "$root"/db/*.db "$MIRROR/db/"
cat > bin/curl <<'MOCK'
#!/usr/bin/env bash
set -eu
while [[ $1 != -o ]]; do shift; done
prefix='https://raw.githubusercontent.com/p33ling/barkchecker/main/'
[[ $3 == "$prefix"* ]] || exit 22
cp -- "$MIRROR/${3#"$prefix"}" "$2"
MOCK
chmod +x bin/curl
check 0 --beta
check 0 --update
has 'Trying stable'
grep -q 'CHANNEL="stable"' "$config/settings.conf" || fail 'Fallback not saved'
HOME="$temp/home/../home" check 0 --update
has 'Up to date'
run 2 bash "$root/barkchecker" --update
has 'git pull'
check 0 'cases/one file.sh'
printf 'incomplete\n' > "$config/db/sh.db"
check 2 --dbver
check 0 --update
check 0 'cases/one file.sh'
printf '9.9.9\n' > "$MIRROR/version.txt"
check 2 --update
check 0 --version
has "$version"
sed -i 's/^PROGRAM_VERSION=.*/PROGRAM_VERSION="9.9.9"/' "$MIRROR/barkchecker"
printf '2.0\n' > "$MIRROR/db_version.txt"
printf 'broken\n' > "$MIRROR/db/bundle.db"
check 2 --update
check 0 --version
has "$version"
check 0 --dbver
has "$dbver"
cp "$root/db/bundle.db" "$MIRROR/db/"
check 0 --update
check 0 --version
has '9.9.9'
check 0 --dbver
has '2.0'
run 0 bash "$root/install.sh" --local <<< $'2\n1\n2'
has 'Trying stable'
has '9.9.9'
run 0 bash "$root/install.sh" --local --offline <<< $'2\n1'
check 0 --version
has "$version"

# A pseudo-terminal covers the one-time greeting and explicit opt-in to move.
if command -v script >/dev/null && [[ $(uname -s) == Linux ]]; then
    export PATH="$HOME/.local/bin:$PATH"
    printf 'LANGUAGE="ru"\nCHANNEL="stable"\nFIRST_RUN="0"\n' > "$config/settings.conf"
    run 0 script -qec 'barkchecker "cases/one file.sh"' /dev/null </dev/null
    has 'больше полугода'
    run 0 script -qec 'barkchecker "cases/one file.sh"' /dev/null </dev/null
    lacks 'больше полугода'
    check 0 --lang en
    run 1 script -qec 'barkchecker --no-input cases/download.sh' /dev/null <<< 'y'
    [[ -f cases/download.sh ]] || fail 'Prompted despite --no-input'
    run 1 script -qec 'barkchecker --all cases' /dev/null <<< 'y'
    [[ -f cases/download.sh ]] || fail 'Quarantined in batch mode'
    run 1 script -qec 'barkchecker cases/download.sh' /dev/null <<< 'n'
    [[ -f cases/download.sh ]] || fail 'Moved after declining quarantine'
    for _ in 1 2; do
        cp cases/download.sh suspect.sh
        run 1 script -qec 'barkchecker suspect.sh' /dev/null <<< 'y'
        has 'Moved to quarantine'
        [[ ! -e suspect.sh ]] || fail 'File still in original location'
    done
    items=("$config/.quarantine"/item.*/suspect.sh)
    [[ ${#items[@]} == 2 ]] || fail 'Lost a quarantined file'
fi
run 0 bash "$root/install.sh" --local <<< $'2\n2'
[[ ! -e $app && -s $config/logs.log ]] || fail 'Uninstall did not preserve logs'
[[ -z $(ls -A "$TMPDIR") ]] || fail 'Temporary files were not removed'
printf 'Passed %d command checks, plus directory selection.\n' "$count"

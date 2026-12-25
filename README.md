# Bark Checker

[![Checks](https://github.com/p33ling/barkchecker/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/p33ling/barkchecker/actions/workflows/check.yml)
[![Release](https://img.shields.io/github/v/release/p33ling/barkchecker?label=release)](https://github.com/p33ling/barkchecker/releases/latest)
[![License](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

**[Русская версия](README.ru.md)** · [Release notes](CHANGELOG.md) · [Download installer](https://github.com/p33ling/barkchecker/releases/latest/download/install.sh)

Bark Checker reads Linux shell scripts and `.bundle` files without running them. It shows which lines match its local rules, flags downloads piped to a shell and lets you move a file into quarantine.

🎉 **1.0.2 is here!** Thanks for sticking with us through a break of more than six months. You can now pass several files at once or check a whole directory with `--all`.

## Try it without installing

Use Linux with Bash 4.2+, GNU coreutils, grep and awk. Install `binutils` for `.bundle` support. Scans run offline.

```bash
git clone https://github.com/p33ling/barkchecker.git
cd barkchecker
./barkchecker --help
./barkchecker --summary install.sh
```

The installer itself contains commands such as `sudo`, so this example produces warnings. Review each match in context. A clean scan does not guarantee that a file is safe.

## Install or upgrade

Download [install.sh](https://github.com/p33ling/barkchecker/releases/latest/download/install.sh) and [SHA256SUMS](https://github.com/p33ling/barkchecker/releases/latest/download/SHA256SUMS) into the same directory. Review the installer, then run the following as your normal user.

```bash
sha256sum -c SHA256SUMS
bash install.sh --local
~/.local/bin/barkchecker --version
```

- Add `~/.local/bin` to `PATH` to use `barkchecker` by name. Omit `--local` to install in `/usr/local/bin` with `sudo`. The settings and database belong to the installing user.
- The standalone installer downloads the selected channel using `curl` or `wget`. To install the exact files in a [release archive](https://github.com/p33ling/barkchecker/releases/latest), unpack it and run `bash install.sh --local --offline` inside it.
- **Upgrading from 1.0.1?** If the old updater cannot connect, run the new installer with the same installation location and select **Reinstall**. Run it again to uninstall. Logs and quarantine stay in place.

## Scan files

```bash
barkchecker                          # pick a file in the current directory
barkchecker setup.sh "my app.bundle"
barkchecker --all ~/Downloads        # one directory, including hidden files
barkchecker --summary --all scripts  # just the totals, no prompts
barkchecker --no-input setup.sh      # full report, no prompts
barkchecker -- -example.sh           # name starts with a dash
```

For a line containing a `wget` download piped to `sh`, the summary looks like this.

```text
Files: 1 | Critical: 1 | Warnings: 1 | Info: 0 | Errors: 0
```

| Exit | Meaning |
| --- | --- |
| `0` | No warning or critical findings. Informational matches are allowed. |
| `1` | At least one warning or critical finding, even if the file was quarantined. |
| `2` | Invalid input, no suitable files or a scan error. Errors take precedence over findings. |

The scanner checks `.sh` files and scripts with a supported shell shebang. For `.bundle` files, line numbers refer to `strings -a` output. Directory scans skip symlinks and subdirectories. Rules work on individual lines and can miss dynamically constructed commands or match quoted examples.

Only a single interactive scan with a critical finding offers quarantine. A positive answer moves the file to a unique directory under `~/.barkchecker/.quarantine/` and prints the new path. Batch scans and redirected input never move files.

## Manage Bark Checker

| Command | Action |
| --- | --- |
| `--lang ru`, `--lang en` | Save the language. Use `--lang` alone for a menu. |
| `--version`, `--dbver` | Show the program or local rule database version. |
| `--logs` | Read `~/.barkchecker/logs.log`. New scan entries contain paths and counts, without source lines. |
| `--stable`, `--beta` | Choose the channel for the next update. If beta is unavailable, the updater tries stable. |
| `--update` | Update the installed program and rules. Use `git pull` in a checkout. |
| `--whats-new`, `--help` | Replay the release greeting or show the full command list. |

## Tests

Run `bash tests/test.sh` from a checkout. The suite uses a temporary home directory and local fixtures for downloads. Linux CI also checks the terminal prompts, quarantine and real bundle extraction.

[MIT license](LICENSE) · [Report a problem](https://github.com/p33ling/barkchecker/issues)

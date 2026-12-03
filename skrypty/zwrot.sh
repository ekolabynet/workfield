#!/usr/bin/env bash
# zwrot.sh — Rytuał zwrotu z terenu.
#
# Od 03.12.2026 ten czasownik jest w Pythonie: zwrot.py (obok), żeby działał
# także na Windows i macOS. Ten plik tylko go uruchamia — te same argumenty,
# ten sam wypis, ten sam kod wyjścia. JEDNA implementacja: poprawki idą do
# zwrot.py, nie tutaj. Poprzednia treść (bash) — w historii gita.
#
# Pomoc: bash zwrot.sh --help
WERSJA="1.3.0"
exec python3 "$(dirname "${BASH_SOURCE[0]}")/zwrot.py" "$@"

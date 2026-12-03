#!/usr/bin/env bash
# przyjmij.sh — Przyjmij zwrot z PACZKI.
#
# Od 03.12.2026 ten czasownik jest w Pythonie: przyjmij.py (obok), żeby działał
# także na Windows i macOS. Ten plik tylko go uruchamia — te same argumenty,
# ten sam wypis, ten sam kod wyjścia. JEDNA implementacja: poprawki idą do
# przyjmij.py, nie tutaj. Poprzednia treść (bash) — w historii gita.
#
# Pomoc: bash przyjmij.sh --help
WERSJA="1.0.0"
exec python3 "$(dirname "${BASH_SOURCE[0]}")/przyjmij.py" "$@"

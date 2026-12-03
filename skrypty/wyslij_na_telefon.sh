#!/usr/bin/env bash
# wyslij_na_telefon.sh — Wersja terenowa projektu na telefon, kablem (adb).
#
# Od 03.12.2026 ten czasownik jest w Pythonie: wyslij_na_telefon.py (obok), żeby działał
# także na Windows i macOS. Ten plik tylko go uruchamia — te same argumenty,
# ten sam wypis, ten sam kod wyjścia. JEDNA implementacja: poprawki idą do
# wyslij_na_telefon.py, nie tutaj. Poprzednia treść (bash) — w historii gita.
#
# Pomoc: bash wyslij_na_telefon.sh --help
WERSJA="1.0.0"
exec python3 "$(dirname "${BASH_SOURCE[0]}")/wyslij_na_telefon.py" "$@"

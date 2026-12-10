# WorkFieldGIS 0.14.18 „Fractal Fir”

Wydanie z 10.12.2026 — poprawka do 0.14.16.

## Mapa, która stała przy 0,0

- Projekt bez widoku mapy (zwykle pusty, świeżo założony) nie otwiera się już w okolicy punktu 0,0 z mapą, której nie da się przesunąć ani powiększyć. Dostaje widok na swoje dane, a gdy danych jeszcze nie ma — na całą Polskę.
- Taki zepsuty widok nie jest już zapamiętywany. Dotąd raz zapamiętany wracał przy każdym starcie aplikacji. Projekty dotknięte usterką naprawią się same przy pierwszym otwarciu w tej wersji.
- Nowy projekt z menu („Nowy projekt”) startuje tam, gdzie jesteś (pozycja GNSS). Bez pozycji — w miejscu, które pokazywała mapa, o ile to Polska.
- Projekt, który otworzył się na całej Polsce, sam przechodzi do Twojej okolicy, gdy tylko pozna pozycję — z odbiornika ustawionego w aplikacji albo z GPS samego telefonu. Raz, przez pierwszą minutę; jeśli w tym czasie sam przybliżysz mapę, nic nie przeskakuje.

Bez zmian w tej wersji: lupa wyszukiwania schowana pod górną belką — sprawa w toku.

---
APK: arm64-v8a · versionCode 1418 · md5 `739de158c02c11bcfe4a367f4ea33636`

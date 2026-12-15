# WorkFieldGIS 0.14.51 „Fractal Fir”

Wydanie z 15.12.2026. Zastępuje 0.14.44 i 0.14.47.

## Przestoje przy dodawaniu zdjęć — usunięte

- W projektach z wieloma obiektami ze zdjęciami aplikacja po dodaniu zdjęcia potrafiła stanąć na około minutę. Im więcej obiektów miało zdjęcia, tym było gorzej.
- Przyczyna: zamknięta galeria zdjęć stale obserwowała każdy folder zdjęć projektu i po każdym nowym zdjęciu wielokrotnie składała listę wszystkich zdjęć. Teraz robi to tylko wtedy, gdy jest otwarta.
- Zmierzone na telefonie w projekcie ze 136 folderami zdjęć: przy pracy ciągłej (obiekt, zdjęcie, zapis) ekran staje najwyżej na 0,3–0,9 s.
- Sprostowanie: nota wersji 0.14.47 mówiła o usunięciu tych przestojów. Tamte poprawki nie trafiały w przyczynę.

## Mniej pamięci przy zdjęciach

- Miniatury zdjęć w formularzu i podgląd w aparacie wbudowanym nie są już trzymane w pełnej rozdzielczości. W pomiarze szczyt pamięci aplikacji spadł z około 1,5 GB do 0,95 GB. Zdjęcia na dysku są bez zmian.

## Powrót do sprawdzonego kodu

- Poza poprawkami z tej noty aplikacja działa na kodzie wersji 0.14.22, która pracowała w terenie 12.12.
- Czasowo wycofane funkcje z wersji 0.14.40–0.14.47: pinezki „zapamiętaj wartość” i aparat w nagłówku formularza, zwarta tabela atrybutów, ujednolicanie wartości, palety i kształty kategorii, odległość etykiet, podkłady bez dotyku, raster GPKG przez „Dodaj z pliku”, „Importuj styl”. Będą wracać pojedynczo, każda po pomiarze na telefonie.
- Dziennik nieba (zapis satelitów) jest wyłączony. Dane nieba zapisane wcześniej w projektach zostają.

## Pomiar pracy aplikacji

- Aplikacja zapisuje w dzienniku telefonu każdy przestój ekranu dłuższy niż 0,3 s, z czasem trwania i ostatnią czynnością. Skrypt skrypty/perf_watch.sh zbiera to przez kabel razem z pamięcią i wątkami.

## Znane ograniczenia

- Otwarcie dużego projektu trwa około 10 s, w tym czasie ekran nie reaguje.
- Pierwsze zdjęcie po otwarciu projektu: kilka sekund przestoju przed aparatem i po powrocie. Kolejne zdjęcia idą bez opóźnień.

---
APK: arm64-v8a · versionCode 1451 · md5 `efece1381a5cfedc627d46c11cdd2e33`

# WorkFieldGIS 0.14.44 „Fractal Fir”

Wydanie z 14.12.2026: poprawki po dniu pracy w terenie.

## Szybkość

- Usunięte podpowiedzi wartości w polach tekstowych. Ich wyszukiwanie zatrzymywało formularz przy wejściu w pole. Okno „Ujednolić wartości” działa dalej.

## Warstwy i zaznaczanie

- Ikona dłoni („reaguje na dotknięcie”) w oknie Warstwy pokazuje prawdziwy stan warstwy. Wcześniej mogła pokazywać „wyłączone”, a obiekty i tak się zaznaczały.
- Dłoń działa dla każdej warstwy, także dla podkładu wektorowego OSM i rastrów.
- Podkłady (ortofotomapy, WMS, OSM i inne rastry oraz kafle) domyślnie nie reagują na stuknięcie w mapę. Zaznaczanie można włączyć dłonią dla każdej warstwy osobno. Ustawienie zapisane wcześniej w projekcie zostaje.

## Dodawanie danych

- Raster w pliku GPKG (np. ortofotomapa z kaflami) albo MBTiles dodaje się przez Warstwy → Dodaj z pliku. Wchodzi w naturalnych kolorach, pod warstwy z danymi.
- Dodanie rastra z GPKG nie wywraca już aplikacji (wcześniej przy dodawaniu rastra mogła się zamknąć).

## Style

- W Warstwy → Zaawansowane „Wczytaj styl” nazywa się teraz „Importuj styl”: bierze plik stylu z dowolnego miejsca, także z Pobranych. „Wczytaj styl” w oknie stylizacji wybiera z listy stylów projektu.

---
APK: arm64-v8a · versionCode 1444 · md5 `0460718ebda43df950a4e665f9d32971`

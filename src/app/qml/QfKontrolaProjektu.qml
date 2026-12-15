/***************************************************************************
  QfKontrolaProjektu.qml - kontrola projektu przy otwarciu

 ---------------------
 WorkField: przy każdym otwarciu projektu sprawdza, czego mu brakuje,
 i mówi o tym GŁOŚNO — zanim ktokolwiek tego potrzebuje.

 Powód. 17.08.2026 wyjazd w teren skończył się powrotem do biura, bo żaden
 szablon nie miał kompletu ulepszeń. Wniosek Piotra: „niezrealizowane
 funkcjonalności są niebezpieczne — myślimy, że są, a ich nie ma".
 Brakująca warstwa albo brakujący plik słownika nie dają żadnego objawu:
 panel wygląda normalnie i milczy. Ten komponent zamienia ciszę w zdanie.

 ======================================================================
 JEDNO ŹRÓDŁO PRAWDY — 23.09.2026
 ======================================================================
 Do dziś ten plik miał WŁASNĄ listę braków: sprawdzał warstwę tyczenia
 i plik kafli po swojemu, ręcznie. Obok tego istniał katalog wyposażenia
 ze stemplem w bazie — i dwie listy zaczęły się rozjeżdżać. Kontrola mówiła
 „brak definicji kafli paska" przy pliku, który Wyposażenie uznawało za
 dobry, bo patrzyły na co innego: jedna na obecność pliku, druga na jego
 zawartość i wersję modułu.

 Od dziś strukturę zna WYŁĄCZNIE katalog. Ten komponent go pyta i tłumaczy
 odpowiedź na jedno zdanie do dymka. Nowy moduł w katalogu pojawia się tu
 sam, bez dopisywania czegokolwiek.

 ZOSTAJE JEDEN WŁASNY SPRAWDZIAN: słownik gatunków. To nie struktura, tylko
 TREŚĆ — żaden katalog jej nie opisze i żaden kod nie wymyśli. Musi
 przyjechać z sieci.

 ETAP 1 — TYLKO CZYTA. Niczego nie zakłada i niczego nie zmienia.
 Zakładanie mieszka w Wyposażeniu, gdzie jest kopia zapasowa i widać wynik.

 Patrz docs/WYPOSAZENIE.md i docs/CZASOWNIKI_TERENOWE.md.
 ***************************************************************************/

import QtQuick
import org.qfield
import org.qfield.core
import org.qgis
// PLAKIETKA KONTROLI (25.09.2026) — kolor ostrzeżenia i rozmiar
// przycisku biorą się z motywu, żeby plakietka była tej samej
// wielkości co reszta ikon i bladła razem z ciemnym motywem.
import Theme

Item {
  id: kontrola

  //! Czego brakuje — lista map { rzecz, opis, waga: "brak" | "uwaga" }
  property var braki: []

  /**
   * Okno, do którego prowadzi przycisk w dymku.
   *
   * Do 23.09.2026 prowadził do QfNaprawaProjektu — ekranu, który robił
   * kafle po swojemu (nadpisując cały plik i dając dwóm warstwom tę samą
   * etykietę). Dziś prowadzi do Wyposażenia, bo tam siedzą czasowniki.
   *
   * Wołamy `otworz()`, jeżeli okno je ma: Wyposażenie musi odświeżyć listę
   * PRZED pokazaniem się, inaczej wstaje puste.
   */
  property var ekranDocelowy: null

  //! Błędy w DANYCH — inna kategoria i inne okno niż braki wyposażenia.
  //! Liczone z `NarzedziaProjektu.stanProjektu()`, filtr `rodzaj === "dane"`.
  property var bledyDanych: []

  //! Czy ostatnia kontrola cokolwiek znalazła
  readonly property bool czysto: braki.length === 0 && bledyDanych.length === 0

  // [WF-SIDE-BUTTONS] WorkFieldGIS 10.12.2026 — dymek siada w miejscu podanym
  // przez okno główne (prawa kolumna, na wysokości lupy). Bez miejsca stoi jak
  // dotąd pod górną belką. Widoczny tylko z przełącznikiem w Ustawieniach
  // (domyślnie wyłączony); ostrzeżenia są zawsze w menu → Naprawa projektu.
  property Item badgeSlot: null
  readonly property bool badgeShown: !czysto && typeof qfieldSettings !== "undefined" && qfieldSettings.showProjectCheckBadge === true

  signal sprawdzono(var braki)

  //! Ten sam katalog modułów, który widzi okno Wyposażenia.
  Wyposazenie {
    id: wyposazenie
  }

  function katalogProjektu() {
    return qgisProject ? qgisProject.homePath : "";
  }

  /**
   * Sprawdza aktualnie wczytany projekt. Same odczyty — bezpieczne
   * do wywołania kiedykolwiek i ile razy się chce.
   */
  function sprawdz() {

    const katalog = katalogProjektu();
    const znalezione = [];

    if (katalog === "") {
      kontrola.braki = [];
      kontrola.bledyDanych = [];
      return [];
    }

    // Błędy w danych: osobna lista, bo prowadzą do osobnego okna.
    let bd = [];
    try {
      // [WF-STATE-ONCE] 15.12.2026 — wspólny wynik z okna głównego (ważny 5 s)
      const st = (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfProjectState) ? mainWindow.wfProjectState() : NarzedziaProjektu.stanProjektu(qgisProject);
      const wszystkie = (st && st.ostrzezenia) ? st.ostrzezenia : [];
      for (let k = 0; k < wszystkie.length; k++)
        if (wszystkie[k].rodzaj === "dane")
          bd.push(wszystkie[k]);
    } catch (e) {
      bd = [];
    }
    kontrola.bledyDanych = bd;

    // ── struktura: pytamy KATALOG, nie własną listę ─────────────
    const stan = wyposazenie.sprawdz(qgisProject);
    for (let i = 0; i < stan.length; i++) {
      const m = stan[i];
      if (m.stan === "brak") {
        znalezione.push({ "rzecz": m.modul, "opis": m.nazwa, "waga": "brak" });
      } else if (m.stan === "starszy") {
        znalezione.push({
          "rzecz": m.modul,
          "opis": qsTr("%1 — starsza wersja").arg(m.nazwa),
          "waga": "brak"
        });
      } else if (m.stan === "nowszy") {
        // Znaczy coś ODWROTNEGO niż reszta: projekt zrobiono nowszą
        // aplikacją. „Dołóż moduł" byłoby tu radą złą.
        znalezione.push({
          "rzecz": m.modul,
          "opis": qsTr("%1 — TO APLIKACJA JEST STARSZA niż projekt").arg(m.nazwa),
          "waga": "uwaga"
        });
      }
    }

    // ── słownik gatunków i wskaźniki ───────────────────────────
    // Tego aplikacja NIE wymyśli — to wiedza, nie struktura. Bez pliku
    // panel metatagów wygląda normalnie i nic nie podpowiada
    // (phototagstore.cpp: szuka wf_wskazniki.gpkg obok projektu).
    // Pobieranie siedzi w Wyposażeniu, żeby dymek miał JEDEN cel.
    // [WF-FITO-ONLY] Only a project with the phytosociology module needs it.
    if (NarzedziaProjektu.usesPhytosociology(qgisProject) && !FileUtils.fileExists(katalog + "/wf_wskazniki.gpkg")) {
      znalezione.push({
        "rzecz": "wskazniki",
        "opis": qsTr("słownik gatunków — podpowiadanie nie zadziała"),
        "waga": "brak"
      });
    }

    kontrola.braki = znalezione;
    kontrola.sprawdzono(znalezione);
    return znalezione;
  }

  /**
   * Treść dymka: nagłówek, ciało z NAGŁÓWKAMI SEKCJI i odsyłacze.
   *
   * Do 23.09.2026 było to jedno zdanie ciągiem. Ale dymek mówi o dwóch
   * różnych rzeczach — czego projektowi brakuje i co jest zepsute
   * w danych — które naprawia się w dwóch różnych oknach. Jedno zdanie
   * z jednym przyciskiem musiało zgadywać, do którego prowadzić.
   *
   * Zwraca `null`, gdy nie ma o czym mówić.
   */
  function trescDymka() {
    const brakujace = braki.filter(b => b.waga === "brak");
    const uwagi = braki.filter(b => b.waga === "uwaga");
    const bledy = bledyDanych;

    if (brakujace.length === 0 && uwagi.length === 0 && bledy.length === 0)
      return null;

    const linie = [];
    // Kolejność: najpierw to, co mówi o STRACONEJ pracy, potem o pracy,
    // która się nie uda.
    if (bledy.length > 0) {
      linie.push(qsTr("BŁĘDY W DANYCH · %1").arg(bledy.length));
      linie.push("   " + bledy[0].opis);
      if (bledy.length > 1)
        linie.push(qsTr("   …i jeszcze %1").arg(bledy.length - 1));
    }
    if (brakujace.length > 0) {
      linie.push(qsTr("USTAWIENIA · %1").arg(brakujace.length));
      linie.push("   " + brakujace.map(b => b.opis).join(", "));
    }
    // „Aplikacja starsza niż projekt" znaczy coś odwrotnego niż reszta
    // i nie prowadzi do żadnego z tych dwóch okien — sama linijka.
    for (let i = 0; i < uwagi.length; i++)
      linie.push("· " + uwagi[i].opis);

    return {
      "naglowek": bledy.length > 0
                    ? qsTr("Ten projekt ma błędy w danych")
                    : qsTr("Ten projekt nie jest gotowy do pracy"),
      "tekst": linie.join("\n"),
      "maUstawienia": brakujace.length > 0,
      "maBledy": bledy.length > 0
    };
  }

  //! Zostaje dla zgodności — pyta o to samo, zwraca jedno zdanie.
  function podsumowanie() {
    const tr2 = trescDymka();
    return tr2 === null ? "" : tr2.tekst.replace(/\n/g, " ");
  }

  Connections {
    target: iface

    function onLoadProjectEnded(path, name) {
      if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached project-check"); // [WF-TIME]
      // Wzorzec szablonu pomijamy — on z założenia bywa niekompletny.
      if (path.indexOf("/templates/") !== -1 || path.indexOf("/szablony/") !== -1)
        return;

      // Po wczytaniu warstwy dochodzą jeszcze przez chwilę; pytamy po nich.
      opozniona.restart();
    }
  }

  // ── PLAKIETKA W PRAWYM GÓRNYM ROGU (25.09.2026) ─────────────────
  //
  // Komunikat mówi swoje raz; potem zostaje ślad, który nie zasłania
  // mapy i nie wymaga zamykania. Kliknięcie pokazuje to samo zdanie
  // na żądanie — także wtedy, gdy odcisk jest już znany.
  //
  // Ta klasa była dotąd niewidoczna (`Item` bez rozmiaru). Rozciąga
  // się na rodzica WYŁĄCZNIE po to, żeby mieć do czego przyczepić
  // plakietkę; nic nie rysuje i nie łapie myszy poza nią samą.
  anchors.fill: parent

  //! Ustawiane na czas pokazania komunikatu z kliknięcia plakietki.
  property bool naZadanie: false

  //! Odcisk treści — po nim poznajemy, czy to JUŻ BYŁO powiedziane.
  //! [WF-NO-BANNER] Data errors → the repair window; missing equipment → Wyposażenie.
  function pokazRozwiazanie() {
    sprawdz();
    if (bledyDanych.length > 0 && typeof wfAkcje !== 'undefined' && wfAkcje.stanProjektu) {
      wfAkcje.stanProjektu();
    } else if (ekranDocelowy) {
      if (typeof ekranDocelowy.otworz === "function")
        ekranDocelowy.otworz();
      else
        ekranDocelowy.open();
    }
  }

  function odcisk(tresc) {
    return tresc === null ? "" : (tresc.naglowek + "|" + tresc.tekst);
  }

  Rectangle {
    id: plakietka

    // ── ODSTĘP OD GÓRNEJ BELKI (poprawka 25.09.2026) ──────────────
    //
    // Zgłoszenie Piotra z telefonu: plakietka „chowa się za paskiem
    // stanu (pod zębatką)”. Było `8 + mainWindow.sceneTopMargin`.
    //
    // Podejrzewałem najpierw, że `mainWindow` jest w tym pliku
    // niewidoczne i że strażnik `typeof` po cichu bierze zero.
    // SPRAWDZONE W qmltestrunner I NIEPRAWDA: komponent z osobnego
    // pliku widzi identyfikator dokumentu, w którym go osadzono —
    // nazwy schodzą w dół przez łańcuch kontekstów. Dlatego 103 pliki
    // QML w tym drzewie mogą pisać `mainWindow.` i to działa.
    //
    // Prawdziwy powód: `sceneTopMargin` to ZŁA liczba. Na Androidzie
    // okno ma `ExpandedClientAreaHint`, więc mapa sięga POD górną
    // belkę — `sceneTopMargin` mówi o wcięciu na pasek stanu, a nie
    // o wysokości tego, co nad mapą naprawdę leży.
    //
    // ── W JEDNYM RZĘDZIE Z LUPĄ (25.09.2026, druga runda) ─────────
    //
    // Formuła jest ta sama, co w `QfLocatorItem` i `mainMenuBar`;
    // różni je tylko odstęp, czyli RZĄD:
    //
    //   +4  — pierwszy rząd, tuż pod belką: `mainMenuBar` (hamburger)
    //   +40 — drugi rząd: `QfLocatorItem` (lupa)
    //
    // Plakietka dostała najpierw +4 i dotykała dolnej krawędzi belki
    // (zgłoszenie Piotra: „zawadza o dolną belkę (...) Jak ikona
    // wyszukiwania”). Idzie więc do drugiego rzędu — dokładnie na
    // wysokość lupy, tylko przy prawej krawędzi.
    //
    // Równanie do czegoś, co już jest na ekranie, bije dobieranie
    // liczby na oko: gdy belka urośnie o wiersz, oba przesuną się
    // razem.
    anchors.top: parent ? parent.top : undefined
    anchors.right: parent ? parent.right : undefined
    // [WF-BAR-OFFSET] just under the real bottom edge of the top bar (on the phone
    // the badge hid behind the two-row bar)
    // [WF-SIDE-BUTTONS] w miejscu z prawej kolumny: bez odstępów
    parent: kontrola.badgeSlot ? kontrola.badgeSlot : kontrola
    anchors.topMargin: kontrola.badgeSlot ? 0 : (typeof mainWindow.dolBelki === "function" && mainWindow.dolBelkiZmiana >= 0 ? mainWindow.dolBelki(plakietka.parent) : mainWindow.sceneTopMargin) + 8
    anchors.rightMargin: kontrola.badgeSlot ? 0 : mainWindow.sceneRightMargin + 4

    width: Theme.toolButtonSize
    height: Theme.toolButtonSize
    radius: width / 2
    color: Theme.warningColor
    visible: kontrola.badgeShown // [WF-SIDE-BUTTONS] było: !kontrola.czysto
    opacity: obszarPlakietki.pressed ? 0.7 : 1.0

    Image {
      id: znakPlakietki
      anchors.centerIn: parent
      width: parent.width * 0.55
      height: width
      fillMode: Image.PreserveAspectFit
      sourceSize.width: width
      sourceSize.height: width
      source: Theme.getThemeVectorIcon("ic_alert_black_24dp")
    }

    // Gdyby ikony zabrakło, plakietka nie może zostać pustym kółkiem.
    Text {
      anchors.centerIn: parent
      visible: znakPlakietki.status !== Image.Ready
      text: "!"
      color: "black"
      font.bold: true
      font.pixelSize: parent.height * 0.6
    }

    MouseArea {
      id: obszarPlakietki
      anchors.fill: parent
      // [WF-NO-BANNER] The badge leads straight to the solution.
      onClicked: kontrola.pokazRozwiazanie()
    }
  }

  Timer {
    id: opozniona
    interval: 1500
    repeat: false
    onTriggered: {
      kontrola.sprawdz();
      // [WF-NO-BANNER] Piotr 23.10.2026: the banner after loading repeated what the
      // "could not load" page and Wyposażenie already say — removed. What can be
      // repaired is repaired first (QfBadLayerItem); the rest waits behind the badge
      // (top right), which opens the solution directly.
    }
  }
}

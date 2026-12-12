# WorkFieldGIS 12.12.2026 — wybór palet z paletteera do aplikacji [WF-RAMPS]
#
# Piotr 19:50: „To wybierz i podziel na rodziny, podobnie jak w QGIS jest cpt-city.”
#
# Wyciąga z pakietu R paletteer wybrane palety (rodzina → paleta), z nazwą
# pakietu źródłowego i jego licencją z CRAN, do jednego pliku JSON. Z tego
# pliku Claude zrobi palety wbudowane w aplikację. Na telefonie R nie jest
# potrzebne.
#
# Uruchomienie:
#   Rscript /home/piotr/Pobrane/2026-12-12_eksport_palet_paletteer.R
# Wynik:
#   /home/piotr/Pobrane/palety_paletteer.json  (i podsumowanie na ekranie)

wynik <- "/home/piotr/Pobrane/palety_paletteer.json"

# scico: palety Crameri są w paletteerze tylko jako odwołanie do pakietu scico
for (p in c("paletteer", "jsonlite", "scico")) {
  if (!requireNamespace(p, quietly = TRUE)) {
    message("Instaluję pakiet ", p, " …")
    install.packages(p, repos = "https://cloud.r-project.org")
  }
}

# rodzina, pakiet::paleta, rodzaj: "d" = gotowa lista barw, "c" = ciągła (11 barw)
wybor <- list(
  list("Tol (khroma) — dla daltonistów", c("khroma::bright", "khroma::vibrant", "khroma::muted", "khroma::light", "khroma::high_contrast"), "d"),
  list("CARTOColors — kategorie", c("rcartocolor::Bold", "rcartocolor::Prism", "rcartocolor::Safe", "rcartocolor::Vivid", "rcartocolor::Pastel", "rcartocolor::Antique"), "d"),
  list("CARTOColors — sekwencyjne", c("rcartocolor::Teal", "rcartocolor::Emrld", "rcartocolor::BluYl", "rcartocolor::Sunset", "rcartocolor::Peach", "rcartocolor::BurgYl"), "d"),
  list("CARTOColors — rozbieżne", c("rcartocolor::Earth", "rcartocolor::Geyser", "rcartocolor::Temps", "rcartocolor::TealRose", "rcartocolor::Fall", "rcartocolor::ArmyRose"), "d"),
  list("Crameri (scico) — naukowe", c("scico::batlow", "scico::hawaii", "scico::imola", "scico::bamako", "scico::lapaz", "scico::oslo", "scico::davos", "scico::lajolla"), "c"),
  list("Crameri (scico) — rozbieżne", c("scico::roma", "scico::vik", "scico::berlin", "scico::broc", "scico::cork", "scico::bam"), "c"),
  list("MetBrewer — malarstwo", c("MetBrewer::Hiroshige", "MetBrewer::Hokusai1", "MetBrewer::Hokusai3", "MetBrewer::Cassatt2", "MetBrewer::Johnson", "MetBrewer::Archambault", "MetBrewer::Renoir", "MetBrewer::VanGogh2", "MetBrewer::Signac", "MetBrewer::Egypt"), "d"),
  list("Nord — stonowane", c("nord::aurora", "nord::frost", "nord::polarnight", "nord::snowstorm"), "d"),
  list("Teren i woda", c("grDevices::terrain.colors", "grDevices::topo.colors"), "c")
)

# licencje pakietów źródłowych z CRAN (gdy jest internet)
licencje <- tryCatch({
  db <- tools::CRAN_package_db()
  setNames(db$License, db$Package)
}, error = function(e) character(0))

palety <- list()
brak <- character(0)
for (r in wybor) {
  rodzina <- r[[1]]
  rodzaj <- r[[3]]
  for (nazwa in r[[2]]) {
    # nazwy w paletteerze bywają zapisane inaczej (high_contrast / highcontrast)
    if (rodzaj == "d") {
      klucz <- function(x) tolower(gsub("[ _.-]", "", x))
      tabela <- paletteer::palettes_d_names
      pelne <- paste0(tabela$package, "::", tabela$palette)
      trafienie <- pelne[klucz(pelne) == klucz(nazwa)]
      if (length(trafienie) > 0)
        nazwa <- trafienie[1]
    }
    barwy <- tryCatch({
      if (rodzaj == "d") paletteer::paletteer_d(nazwa) else paletteer::paletteer_c(nazwa, n = 11)
    }, error = function(e) NULL)
    if (is.null(barwy)) {
      brak <- c(brak, nazwa)
      next
    }
    hex <- substr(toupper(as.character(barwy)), 1, 7)  # bez kanału alfa
    pakiet <- sub("::.*", "", nazwa)
    palety[[length(palety) + 1]] <- list(
      family = rodzina,
      name = sub(".*::", "", nazwa),
      package = pakiet,
      type = rodzaj,
      license = if (pakiet %in% names(licencje)) unname(licencje[pakiet]) else "",
      colors = hex
    )
  }
}

jsonlite::write_json(list(
  source = paste("paletteer", as.character(utils::packageVersion("paletteer"))),
  created = format(Sys.time(), "%Y-%m-%d %H:%M"),
  palettes = palety
), wynik, auto_unbox = TRUE, pretty = TRUE)

cat("Zapisano:", wynik, "\n")
cat("Palet:", length(palety), "\n")
if (length(brak) > 0)
  cat("Nie znalazłem (pominięte):", paste(brak, collapse = ", "), "\n")
cat("md5:", unname(tools::md5sum(wynik)), "\n")

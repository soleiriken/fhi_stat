# Hjelpefunksjoner for å gjøre fhi_dimensjoner() oversiktlig.
# Krever at fhi_statistikk.R er lastet (source("fhi_statistikk.R")).

library(data.table)

# ---- 1. Flat tabell --------------------------------------------------------
# Én rad per kategori, med kolonner for dimensjon, nivå i hierarkiet og
# foreldrekategori. Kolonnen `verdi` er koden du bruker i filter i fhi_data().
fhi_dimensjoner_tabell <- function(kilde, tabell_id) {
  dims <- fhi_dimensjoner(kilde, tabell_id)$dimensions

  # Går rekursivt gjennom kategorier og deres barn. Hver kategori blir en
  # liten data.table, og rbindlist() slår dem sammen til én.
  gaa_gjennom <- function(kategorier, niva = 1, forelder = NA_character_) {
    rader <- list()
    for (k in kategorier) {
      rader[[length(rader) + 1]] <- data.table(
        niva = niva,
        forelder = forelder,
        verdi = as.character(k$value),
        label = as.character(k$label)
      )
      if (length(k$children) > 0) {
        rader <- c(rader, list(gaa_gjennom(k$children, niva + 1, k$value)))
      }
    }
    rbindlist(rader)
  }

  per_dimensjon <- lapply(dims, function(d) {
    kat <- gaa_gjennom(d$categories)
    if (nrow(kat) == 0) return(NULL)
    # := legger til kolonner direkte i kat
    kat[, `:=`(dimensjon = d$code, dimensjon_label = d$label)]
    kat
  })

  res <- rbindlist(per_dimensjon)   # NULL-elementer hoppes over
  setcolorder(res, c("dimensjon", "dimensjon_label", "niva", "forelder",
                     "verdi", "label"))
  res[]
}

# ---- 2. Tre i konsollen ----------------------------------------------------
# Skriver ut dimensjonene med innrykk etter nivå. Dette jobber direkte på den
# nøstede listen fra API-et (ikke en tabell), så her trengs ikke data.table.
# maks_niva begrenser hvor dypt treet vises (nyttig for store dimensjoner
# som geografi). dimensjon kan settes til én kode, f.eks. "kjoenn".
fhi_dimensjoner_tre <- function(kilde, tabell_id,
                                dimensjon = NULL, maks_niva = Inf) {
  dims <- fhi_dimensjoner(kilde, tabell_id)$dimensions

  skriv <- function(kategorier, niva) {
    for (k in kategorier) {
      cat(strrep("  ", niva), "- ", k$label, "  [", k$value, "]\n", sep = "")
      if (niva < maks_niva && length(k$children) > 0) {
        skriv(k$children, niva + 1)
      }
    }
  }

  for (d in dims) {
    if (!is.null(dimensjon) && d$code != dimensjon) next
    cat(d$label, "  (kode: ", d$code, ")\n", sep = "")
    skriv(d$categories, 1)
    cat("\n")
  }
  invisible(NULL)
}

# ---- Eksempler -------------------------------------------------------------
if (FALSE) {
  tab <- fhi_dimensjoner_tabell("msis", 892)
  View(tab)

  # Rader for én dimensjon (i-posisjonen, ingen komma nødvendig):
  tab[dimensjon == "kjoenn"]

  # Bare verdi og label, for øverste nivå:
  tab[niva == 1, .(dimensjon, verdi, label)]

  # Antall kategorier per dimensjon:
  tab[, .N, by = dimensjon]

  # Treet i konsollen:
  fhi_dimensjoner_tre("msis", 892)
  fhi_dimensjoner_tre("msis", 892, dimensjon = "kjoenn")
  fhi_dimensjoner_tre("msis", 892, maks_niva = 1)   # bare øverste nivå
}

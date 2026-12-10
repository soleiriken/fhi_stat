
source("fhi_statistikk.R")
source("fhi_dimensjoner_oversikt.R")



# ---- Eksempler på henting (kjør linje for linje) ---------------------------
if (FALSE) {
  fhi_kilder()                      # finn kilde-id
  fhi_tabeller("msis")              # finn tabell-id
  fhi_dimensjoner_tabell("msis", 892)  # se dimensjoner (fhi_dimensjoner_oversikt.R)
  
  # Hele tabellen:
  d <- fhi_data("nokkel", 175)
  
  # Utvalg: to år, de to første geografiene, og bestemte måltall
  d <- fhi_data(
    "nokkel", 175,
    filter = list(
      AAR = c("2020_2020", "2021_2021"),
      GEO = list(filter = "top", values = 2),
      MEASURE_TYPE = c("TELLER", "RATE")
    )
  )
  
  # Koder i stedet for labels
  d <- fhi_data("nokkel", 175, format = "csv3")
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

# ---- Litt data.table (øv på tabelloversikten fra fhi_tabeller) --------------
#
# Grunnsyntaks:   DT[i, j, by]
#   i   hvilke RADER    (filtrer og sorter)
#   j   hva du gjør med KOLONNENE (velg, regn ut, lag nye)
#   by  gruppér etter disse kolonnene
#
# Inni [ ] kan du skrive kolonnenavn direkte, uten DT$ foran.
if (FALSE) {
  tabeller <- fhi_tabeller("msis")
  
  tabeller[grepl("virale", title)]                  # i: rader der tittelen inneholder "virale"
  tabeller[, .(tableId, title)]                     # j: velg kolonner (.() betyr list())
  tabeller[order(-tableId)]                         # i: sorter synkende på tableId
  tabeller[grepl("_år$", title), .(tableId, title)] # i og j sammen
  
  # := lager (eller endrer) en kolonne. Den endrer tabellen DIREKTE ("ved
  # referanse") og skriver ikke ut noe. Vil du beholde originalen, bruk
  # copy(tabeller) først.
  tabeller[, dato := as.IDate(substr(publishedAt, 1, 10))]
  
  # .N = antall rader. Sammen med by får du antall per gruppe:
  tabeller[, .N, by = dato]
}

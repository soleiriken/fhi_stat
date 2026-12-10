# Utkast: R-funksjoner for FHI Statistikk Open API
# Dokumentasjon: https://github.com/folkehelseinstituttet/Fhi.Statistikk.OpenAPI
#
# Pakker som trengs (installeres en gang):
#   install.packages(c("httr2", "data.table"))
# Valgfritt, bare for format = "parquet":
#   install.packages("arrow")

library(httr2)
library(data.table)

fhi_base_url <- "https://statistikk-data.fhi.no/api/open/v1"

# ---- Intern hjelper --------------------------------------------------------

fhi_req <- function(sti) {
  request(paste0(fhi_base_url, "/", sti)) |>
    req_user_agent("R-fhi-statistikk-klient (utkast)") |>
    req_retry(max_tries = 3) |>
    # Vis feilmeldingen fra API-et ved 400/404
    req_error(body = function(resp) {
      tryCatch(
        paste("API-melding:", resp_body_string(resp)),
        error = function(e) NULL
      )
    })
}

# ---- Utforsk API-et --------------------------------------------------------

# Liste over kilder (Id-en brukes som `kilde` i de andre funksjonene)
fhi_kilder <- function() {
  fhi_req("Common/source") |>
    req_perform() |>
    resp_body_json(simplifyVector = TRUE) |>
    as.data.table()
}

# Tabeller i en kilde. `endret_etter` kan være f.eks. "2024-01-01".
fhi_tabeller <- function(kilde, endret_etter = NULL) {
  req <- fhi_req(paste0(kilde, "/table"))
  if (!is.null(endret_etter)) {
    req <- req_url_query(req, modifiedAfter = endret_etter)
  }
  req |>
    req_perform() |>
    resp_body_json(simplifyVector = TRUE) |>
    as.data.table()
}

# Informasjon om én tabell (returnerer en liste)
fhi_tabell <- function(kilde, tabell_id) {
  fhi_req(paste0(kilde, "/table/", tabell_id)) |>
    req_perform() |>
    resp_body_json(simplifyVector = TRUE)
}

# Dimensjoner og kategorier for en tabell (nøstet liste).
# Bruk fhi_dimensjoner_tabell() eller fhi_dimensjoner_tre() i
# fhi_dimensjoner_oversikt.R for en mer oversiktlig visning.
fhi_dimensjoner <- function(kilde, tabell_id) {
  fhi_req(paste0(kilde, "/Table/", tabell_id, "/dimension")) |>
    req_perform() |>
    resp_body_json(simplifyVector = FALSE)
}

# Metadata for en tabell (nøstet liste)
fhi_metadata <- function(kilde, tabell_id) {
  fhi_req(paste0(kilde, "/Table/", tabell_id, "/metadata")) |>
    req_perform() |>
    resp_body_json(simplifyVector = FALSE)
}

# Ferdig spørrings-body for hele tabellen (alle dimensjoner og måltall).
# Brukes som utgangspunkt av fhi_data().
fhi_sporring <- function(kilde, tabell_id) {
  fhi_req(paste0(kilde, "/Table/", tabell_id, "/query")) |>
    req_perform() |>
    resp_body_json(simplifyVector = FALSE)
}

# ---- Hent data -------------------------------------------------------------

# Hent data fra en tabell.
#
# kilde       Kilde-id, f.eks. "nokkel"
# tabell_id   Tabell-id, f.eks. 175
# filter      Navngitt liste med filtre per dimensjon (se eksempler under).
#             Dimensjoner du ikke nevner, hentes med alle kategorier.
#             - en tekstvektor tolkes som filter "item" (eksakte koder)
#             - eller list(filter = "item"/"top"/"bottom"/"all", values = ...)
# format      "csv2" (lesbare labels), "csv3" (koder), "json-stat2" eller "parquet"
# max_rader   Maks antall rader API-et skal returnere (NULL = ingen grense)
# dec         Desimaltegn i csv-filen. Sett til "," hvis tall leses inn som tekst.
#
# Returnerer en data.table for csv2/csv3/parquet, og en liste for json-stat2.
fhi_data <- function(kilde,
                     tabell_id,
                     filter = list(),
                     format = c("csv2", "csv3", "json-stat2", "parquet"),
                     max_rader = 50000,
                     dec = ".") {
  format <- match.arg(format)

  # Start med full spørring slik at alle dimensjoner får et gyldig filter
  body <- fhi_sporring(kilde, tabell_id)
  koder <- vapply(body$dimensions, function(d) d$code, character(1))

  ukjente <- setdiff(names(filter), koder)
  if (length(ukjente) > 0) {
    stop(
      "Ukjente dimensjoner: ", paste(ukjente, collapse = ", "),
      "\nGyldige dimensjoner: ", paste(koder, collapse = ", "),
      call. = FALSE
    )
  }

  # Bytt ut filtre for dimensjonene brukeren har spesifisert
  for (kode in names(filter)) {
    f <- filter[[kode]]
    if (!is.list(f)) f <- list(filter = "item", values = f)
    ny <- list(
      code = kode,
      filter = f$filter,
      values = as.list(as.character(f$values))
    )
    body$dimensions[[match(kode, koder)]] <- ny
  }

  body$response <- list(format = format)
  if (!is.null(max_rader)) body$response$maxRowCount <- max_rader

  resp <- fhi_req(paste0(kilde, "/Table/", tabell_id, "/data")) |>
    req_body_json(body) |>
    req_perform()

  if (format == "json-stat2") {
    return(resp_body_json(resp, simplifyVector = FALSE))
  }

  if (format == "parquet") {
    if (!requireNamespace("arrow", quietly = TRUE)) {
      stop("Installer pakken 'arrow' for å lese parquet.", call. = FALSE)
    }
    return(as.data.table(arrow::read_parquet(resp_body_raw(resp))))
  }

  # csv2 / csv3: fread() gjetter skilletegn (semikolon/komma) selv
  fread(text = resp_body_string(resp, encoding = "UTF-8"), dec = dec)
}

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

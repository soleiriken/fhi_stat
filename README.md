# FHI Statistikk i R

Et lite læringsprosjekt for å hente data fra [FHI Statistikk Open API](https://github.com/folkehelseinstituttet/Fhi.Statistikk.OpenAPI) med R og `data.table`.

> **Status:** utkast. Funksjonene er skrevet etter API-dokumentasjonen, men ikke grundig testet mot alle tabeller. Meld fra eller juster om noe ikke stemmer.

## Innhold

| Fil | Beskrivelse |
|---|---|
| `fhi_statistikk.R` | Kjernefunksjoner: utforske API-et og hente data. Inneholder også en liten data.table-innføring nederst. |
| `fhi_dimensjoner_oversikt.R` | Hjelpefunksjoner som gjør den nøstede dimensjonslisten oversiktlig (tabell og tre). |
| `README.md` | Denne filen. |

## Oppsett

### R og RStudio på Ubuntu

Installer R (`sudo apt install r-base`) og RStudio Desktop fra [posit.co](https://posit.co/download/rstudio-desktop/).

### Systembibliotek

Pakken `httr2` bygger på `curl`, som må kompileres mot systembibliotek. Installer disse i en vanlig terminal før du installerer R-pakkene:

```bash
sudo apt update
sudo apt install libcurl4-openssl-dev libssl-dev libxml2-dev
```

### R-pakker

```r
install.packages(c("httr2", "data.table"))

# Valgfritt, bare hvis du vil hente data som parquet:
install.packages("arrow")
```

`jsonlite` installeres automatisk sammen med `httr2`.

### Last inn prosjektet

Sett arbeidsmappen til prosjektmappen (i RStudio: Session → Set Working Directory), og kjør:

```r
source("fhi_statistikk.R")
source("fhi_dimensjoner_oversikt.R")
```

## Slik bruker du det

Typisk arbeidsflyt er å finne kilde, finne tabell, se på dimensjonene, og så hente data.

```r
# 1. Hvilke kilder finnes?
fhi_kilder()

# 2. Hvilke tabeller finnes i en kilde?
tabeller <- fhi_tabeller("msis")
View(tabeller)

# 3. Hvilke dimensjoner og kategorier har en tabell?
tab <- fhi_dimensjoner_tabell("msis", 892)
View(tab)
fhi_dimensjoner_tre("msis", 892)

# 4. Hent data
d <- fhi_data("msis", 892)
```

## Funksjonsreferanse

### Utforske API-et (`fhi_statistikk.R`)

| Funksjon | Returnerer | Beskrivelse |
|---|---|---|
| `fhi_kilder()` | data.table | Alle kilder. `Id` brukes som `kilde` i de andre funksjonene. |
| `fhi_tabeller(kilde, endret_etter = NULL)` | data.table | Tabeller i en kilde. `endret_etter` kan være f.eks. `"2024-01-01"`. |
| `fhi_tabell(kilde, tabell_id)` | liste | Informasjon om én tabell. |
| `fhi_dimensjoner(kilde, tabell_id)` | nøstet liste | Rådata om dimensjoner og kategorier. Se under for penere visning. |
| `fhi_metadata(kilde, tabell_id)` | nøstet liste | Metadata for en tabell. |
| `fhi_sporring(kilde, tabell_id)` | nøstet liste | Ferdig spørring for hele tabellen. Brukes internt av `fhi_data()`. |

### Hente data: `fhi_data()`

```r
fhi_data(kilde, tabell_id, filter = list(),
         format = "csv2", max_rader = 50000, dec = ".")
```

| Argument | Beskrivelse |
|---|---|
| `kilde` | Kilde-id, f.eks. `"msis"` eller `"nokkel"`. |
| `tabell_id` | Tabell-id, f.eks. `892`. |
| `filter` | Navngitt liste med filtre per dimensjon. Dimensjoner du ikke nevner, hentes med alle kategorier. |
| `format` | `"csv2"` (lesbare labels), `"csv3"` (koder), `"json-stat2"` eller `"parquet"`. |
| `max_rader` | Maks antall rader API-et returnerer. `NULL` betyr ingen grense. |
| `dec` | Desimaltegn i csv. Sett til `","` hvis tall leses inn som tekst. |

Returnerer en data.table for `csv2`, `csv3` og `parquet`, og en liste for `json-stat2`.

**Filtre** kan skrives på to måter:

```r
d <- fhi_data(
  "nokkel", 175,
  filter = list(
    AAR = c("2020_2020", "2021_2021"),          # tekstvektor = eksakte koder ("item")
    GEO = list(filter = "top", values = 2),     # "item", "top", "bottom" eller "all"
    MEASURE_TYPE = c("TELLER", "RATE")
  )
)
```

Kodene du skal bruke i `filter` står i kolonnen `verdi` i `fhi_dimensjoner_tabell()`. Dimensjonsnavnene (`AAR`, `GEO`, ...) står i kolonnen `dimensjon`. Bruker du et ukjent dimensjonsnavn, får du en feilmelding som lister de gyldige.

> Kilde-id `nokkel` og tabell 175 i eksemplene stammer fra eksempelet i API-dokumentasjonen. Tabeller og koder kan endre seg, så sjekk med `fhi_tabeller()` og `fhi_dimensjoner_tabell()`.

### Oversikt over dimensjoner (`fhi_dimensjoner_oversikt.R`)

| Funksjon | Beskrivelse |
|---|---|
| `fhi_dimensjoner_tabell(kilde, tabell_id)` | Flat data.table med én rad per kategori. Kolonner: `dimensjon`, `dimensjon_label`, `niva`, `forelder`, `verdi`, `label`. |
| `fhi_dimensjoner_tre(kilde, tabell_id, dimensjon = NULL, maks_niva = Inf)` | Skriver ut dimensjonene som et tre med innrykk i konsollen. `dimensjon` viser bare én dimensjon, `maks_niva` begrenser dybden (nyttig for geografi). |

```r
tab <- fhi_dimensjoner_tabell("msis", 892)
tab[dimensjon == "kjoenn"]                    # rader for én dimensjon
tab[niva == 1, .(dimensjon, verdi, label)]    # øverste nivå
tab[, .N, by = dimensjon]                     # antall kategorier per dimensjon

fhi_dimensjoner_tre("msis", 892, dimensjon = "kjoenn")
fhi_dimensjoner_tre("msis", 892, maks_niva = 1)
```

## data.table i korte trekk

Prosjektet er også ment som øvelse i `data.table`. Grunnsyntaksen er:

```
DT[i, j, by]
```

| Del | Betydning |
|---|---|
| `i` | Hvilke **rader** (filtrer og sorter) |
| `j` | Hva du gjør med **kolonnene** (velg, regn ut, lag nye) |
| `by` | Grupper etter disse kolonnene |

Inni `[ ]` skriver du kolonnenavn direkte, uten `DT$` foran.

```r
tabeller <- fhi_tabeller("msis")

tabeller[grepl("virale", title)]            # filtrer rader
tabeller[, .(tableId, title)]               # velg kolonner
tabeller[order(-tableId)]                   # sorter synkende
tabeller[, dato := as.IDate(substr(publishedAt, 1, 10))]   # lag ny kolonne
tabeller[, .N, by = dato]                   # antall rader per gruppe
```

To ting å huske:

- `:=` endrer tabellen **direkte** (ved referanse) og skriver ikke ut noe. Bruk `copy(tabell)` hvis du vil beholde originalen.
- `.N` er antall rader, og `.()` er en kortform for `list()`.

Mer: [Introduction to data.table](https://rdatatable.gitlab.io/data.table/articles/datatable-intro.html).

## Om `|>`

Koden bruker pipe-operatoren `|>` (R 4.1 eller nyere). `x |> f(y)` er det samme som `f(x, y)`, og gjør lange kall lesbare fra venstre mot høyre.

## Feilsøking

| Problem | Løsning |
|---|---|
| `install.packages("httr2")` feiler med «non-zero exit status» for `curl` | Installer systembibliotekene (se Oppsett) og prøv igjen. |
| Feilmelding fra API-et (400/404) | Funksjonene skriver ut API-ets egen melding. Sjekk at `kilde` og `tabell_id` er riktige. |
| Tall i `d` er tekst, ikke tall | Prøv `fhi_data(..., dec = ",")`. |
| Svaret er for stort | Øk `max_rader`, eller begrens utvalget med `filter`. |
| `format = "parquet"` feiler | Installer pakken `arrow`. |
| Bare 10 rader vises i konsollen | Bruk `print(tabell, nrows = Inf)`, eller `View(tabell)` i RStudio. |
| Pakker havner på uventet sted | Se `.libPaths()`. Unngå `sudo` ved installasjon av R-pakker. |

## Kilder

- API-dokumentasjon: <https://github.com/folkehelseinstituttet/Fhi.Statistikk.OpenAPI>
- Base-URL i koden: `https://statistikk-data.fhi.no/api/open/v1`

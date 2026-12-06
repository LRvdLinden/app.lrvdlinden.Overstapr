# Overstapr

Al je vaste lasten op één plek: energie, zorgverzekering, internet & tv en mobiel. Zie wat je betaalt, wanneer je kunt overstappen en waar je kunt besparen.

- **Bundle ID:** `app.lrvdlinden.overstapr` (widget: `app.lrvdlinden.overstapr.widget`)
- **Platform:** iPhone en iPad, iOS 17+
- **Taal:** Nederlands
- **Website:** https://overstapr.lrvdlinden.app

## Functies

- Overzicht van je vaste lasten met ringgrafiek en aftellers voor aflopende contracten
- Energie vergelijken op basis van je eigen verbruik (Daisycon-tarieven), per contractsoort
- Internet & tv, sim-only en zorgverzekering via de vergelijkers (vooraf ingevuld met je adres)
- Overstap volgen: stappen afvinken, startdatum in je agenda
- Licht en donker (Automatisch / Licht / Donker in Instellingen)
- iCloud-sync (SwiftData + CloudKit), Face ID-vergrendeling, lokale meldingen, widget

## Data: Daisycon → GitHub Action → `data/overstapr.json`

De app bevat **geen** API-sleutels. Een GitHub Action haalt elke nacht de gegevens op bij Daisycon en zet ze in `data/overstapr.json`. De app leest dat bestand. Zolang er geen echte data is, toont de app "binnenkort", nooit voorbeelddata.

### Eenmalig instellen

1. **Daisycon-app** — redirect-URI: `https://login.daisycon.com/oauth/cli`.
2. **Secrets in deze repo** (Settings → Secrets and variables → Actions):
   - `DAISYCON_CLIENT_ID` ✅
   - `DAISYCON_CLIENT_SECRET` ✅
   - `DAISYCON_REFRESH_TOKEN` — haal je één keer op je Mac op:
     ```bash
     npx -p @daisycon/oauth-cli-client daisycon-oauth-cli \
       --clientId="JOUW_CLIENT_ID" --clientSecret="JOUW_CLIENT_SECRET" --outputFile="tokens.json"
     ```
     Log in bij Daisycon in de browser die opent, en kopieer daarna `refresh_token` uit `tokens.json` naar het secret. Verwijder `tokens.json` daarna.
   - `DAISYCON_MEDIA_ID` — het ID van je media (website/app) in MyDaisycon; komt in de affiliate-links.
   - `GH_PAT` *(aanbevolen)* — fine-grained token met **Secrets: read & write** op deze repo. Daisycon kan bij elke verversing een nieuw refresh-token geven; de Action slaat dat dan automatisch op.
3. **Toegang tot energietarieven aanvragen** — Actions → *Daisycon-data verversen* → *Run workflow* → vink *request_energy_access* aan. Dit vraagt bij Daisycon toegang tot de dienst `energy_rates` aan.
4. **Na goedkeuring** — zet onder Settings → Variables de variabele `DAISYCON_ENERGY_RATES_PATH` op het pad dat Daisycon je geeft (bijvoorbeeld `/publishers/{publisher_id}/…`). De ruwe respons komt in `data/raw/energy-rates.json`; controleer daarmee de veldkoppeling in `scripts/daisycon/fetch.mjs` (`normalizeRates`).
5. **Vergelijkers** — vul in `scripts/daisycon/comparators.json` de URL's in van de Daisycon-vergelijkers (internet, mobiel, zorg, energie). `{postcode}` en `{huisnummer}` worden door de app ingevuld.

### Aanbieders en logo's

De Action leest je Daisycon-programma's (naam, logo, affiliate-link) en deelt ze in op naam. Klopt een indeling niet, zet dan in `scripts/daisycon/categories.json` een correctie: `{ "12345": "energie" }` (programma-ID → `energie`, `zorg`, `internet` of `mobiel`).

## Zorgverzekering

Overstapr geeft geen advies over verzekeringen en bemiddelt niet: de app informeert en verwijst door naar een onafhankelijke vergelijker met AFM-vergunning.

## Projectstructuur

```
Overstapr/            App (SwiftUI, SwiftData)
  App/                App-entry, root, router, splash, vergrendeling
  Core/               Thema, data, modellen, meldingen, review-prompt
  Shared/             Gedeeld met de widget
  Views/              Schermen
  Resources/          Assets, string catalogs, privacy manifest
OverstaprWidget/      WidgetKit-extensie
scripts/daisycon/     Data-script voor de GitHub Action
data/                 Gegenereerde data die de app leest
```

Xcode: open `Overstapr.xcodeproj`. Team `EU3UY476T6`, signing Automatic. Capabilities: iCloud (CloudKit, `iCloud.app.lrvdlinden.overstapr`), Push Notifications, App Groups (`group.app.lrvdlinden.overstapr`), Background Modes (remote notifications).

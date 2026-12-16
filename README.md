# Roundly (codebase: Interval)

Simpele, betrouwbare interval-timer voor iOS (work/rest/rounds) met stem-cues,
haptics en sync tussen iPhone en iPad via iCloud, zonder account. De timer is
volledig gratis; favorieten en trainingskleuren zitten achter een eenmalige
"Roundly Pro"-aankoop (€4,99, non-consumable via StoreKit 2).

In de App Store en op het beginscherm heet de app **Roundly** (volledige App Store-naam: **Roundly: Interval timer**). Het Xcode-project,
de targets en de bundle-ID (`com.superapp.interval`) heten bewust nog "Interval":
die zijn onzichtbaar voor gebruikers, en de bundle-ID en het IAP-product-ID
kunnen na registratie niet meer wijzigen.

## Project opzetten (verse clone)

1. **Vereisten:** Xcode 16+, [XcodeGen](https://github.com/yonaskolb/XcodeGen)
   (`brew install xcodegen`).

2. **Project genereren en openen:**

   ```bash
   xcodegen generate
   open "Interval.xcodeproj"
   ```

   `project.pbxproj` wordt gegenereerd uit `project.yml` — nieuwe bestanden
   toevoegen = opnieuw `xcodegen generate` draaien.

3. **Tests:** Cmd+U, of:

   ```bash
   xcodebuild test -project "Interval.xcodeproj" -scheme "Interval" \
     -destination 'platform=iOS Simulator,name=iPhone 17'
   ```

## iCloud-sync

Favorieten staan in SwiftData en worden door CloudKit gespiegeld naar de
privé-database van de gebruiker (`FavoritesStore.swift`, container
`iCloud.com.superapp.interval`). Er is geen eigen backend.

- Elke eigenschap van `WorkoutEntity` heeft een standaardwaarde nodig en
  `.unique` kan niet: eisen van CloudKit.
- **Vóór TestFlight/App Store:** bewaar een favoriet op een echt toestel met
  een debug-build (dat maakt het schema aan) en klik dan in de
  [CloudKit Console](https://icloud.developer.apple.com) op *Deploy Schema
  Changes* naar Production. Zonder die stap synchroniseert de
  App Store-versie niet.

## Docs

Zie `docs/` — o.a. `HANDOVER.md` (architectuur), `AUDIO_ARCHITECTURE.md`
(cue-systeem), `IAP_AND_TESTFLIGHT.md` (Pro-unlock in App Store Connect
en TestFlight), `APP_STORE_COPY.md` (store-listing in NL/EN/FR) en
`PRIVACY.md` (privacybeleid — publiek hosten vóór submissie).

De Pro-unlock is actief: `StoreManager.freeForEveryone` staat op `false`.
Terug naar volledig gratis shippen = die ene vlag op `true` zetten.

Het iOS 26-icoon is `Interval/AppIcon.icon` (Icon Composer, Liquid Glass).
De platte 1024 PNG in `Assets.xcassets` blijft de fallback voor iOS 18.
Open het `.icon`-bestand in Icon Composer om glass, dark en tinted te tunen.

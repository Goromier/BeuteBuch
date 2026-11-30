# BeuteBuch auf CurseForge veröffentlichen

> **Stand:** Das Projekt ist bereits angelegt – **Projekt-ID 1838888** (https://authors.curseforge.com/#/projects/1838888).
> Name, Logo, Zusammenfassung, Kategorien, Beschreibung (Englisch + Deutsch) und MIT-Lizenz sind eingetragen.
> Es fehlt nur noch die Prüfung durch CurseForge und das Hochladen der ersten Datei (Weg A, Schritt 4).

## Weg A – manuell hochladen (am einfachsten)
1. Auf https://authors.curseforge.com einloggen → **Create Project** → Spiel **World of Warcraft**.
2. Projektdaten:
   - **Name:** BeuteBuch
   - **Zusammenfassung:** „Raid-Loot-Protokoll mit Punktesystem und Versteigerungen für WoW: Forever“
   - **Hauptkategorie:** Raid · weitere: Bags & Inventory / Data Export (nach Wunsch)
   - **Lizenz:** MIT (Datei `LICENSE` liegt bei – trage dort deinen Namen ein)
   - **Beschreibung:** Inhalt von `CURSEFORGE.md` einfügen (Markdown wird unterstützt).
   - **Projekt-Logo:** `media/logo-400.png`
3. Unter **Images** die Bilder aus `media/` hochladen (Screenshots 1–6).
4. Unter **Files → Upload File** die Datei `BeuteBuch-1.5.0.zip` hochladen:
   - **Game Version:** die aktuelle *WoW Forever*-Version (1.60.x) auswählen
   - **Release Type:** zuerst *Beta*, nach ein paar Raids *Release*
   - **Changelog:** Abschnitt „1.5.0“ aus `CHANGELOG.md`
5. CurseForge prüft das Projekt (meist wenige Stunden bis Tage), dann ist es öffentlich.

## Weg B – automatisch über GitHub (für spätere Updates)
1. Ordner als GitHub-Repository hochladen.
2. Projekt-ID von CurseForge (rechts auf der Projektseite) in `BeuteBuch.toc` eintragen:
   `## X-Curse-Project-ID: 123456`
3. API-Token erstellen (CurseForge → Account → API Tokens) und im Repository als Secret `CF_API_KEY` hinterlegen.
4. Neue Version: Version in `BeuteBuch.toc` und `CHANGELOG.md` erhöhen, dann
   `git tag v1.1.1 && git push --tags` – der Workflow in `.github/workflows/release.yml` baut und lädt hoch.

## Vor jedem Upload prüfen
- `## Interface:` in `BeuteBuch.toc` passt zur aktuellen Forever-Version (im Spiel: `/dump (select(4, GetBuildInfo()))`).
- Mit `/bb test` und `/bb testbieten` kurz testen, keine Lua-Fehler (BugSack/BugGrabber hilft).
- In der Zip liegt genau **ein** Ordner `BeuteBuch` mit der `.toc` direkt darin.

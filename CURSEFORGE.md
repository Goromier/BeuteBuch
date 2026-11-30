# BeuteBuch – Raid Loot, Points & Bidding for WoW: Forever

**Fair loot distribution for your raids.** BeuteBuch ("loot book") automatically records every boss kill, every drop and who received it – and keeps loot fair with a DKP-style points system and in-raid bidding. *The interface follows your game language: German on German clients, English on all others.*

## Features
- **Loot log** – boss kills with attendees, boss drops (including still *open* items), who got what and when. Everything can be corrected afterwards.
- **Points system (DKP style)** – points for every boss kill attended, items cost points, ranking with fewest-items tie-break, full points ledger.
- **Bidding** – the raid leader auctions an item with one click. Raiders bid in a popup with countdown – players **without the addon can bid by whispering a number**. Blind or open bids, first price or second price (+1).
- **Raid history** – every raid night saved (e.g. "Sat 12.12.26 – Molten Core"), with bosses, loot and each player's points balance for that night. Rename raids and add notes.
- **Sync** – the raid leader keeps the book, everyone else with the addon gets a live read-only copy.
- **Guild sync** – optional shared guild book across raid nights; always up to date at login; only officers can edit outside of raids.
- **Weekly point decay & point cap** – configurable percentage and weekday; missed weeks are caught up, never applied twice.
- **Export** – points, loot and raids as CSV for Google Sheets/Excel, standings as a ready-to-post Discord message.
- **Settings page** under Esc → Options → AddOns → BeuteBuch.
- **German & English** – switches automatically with the game language; all commands work in both languages (e.g. `/bb bid`, `/bb guild on`).

## Quick start
- `/bb` – open the window (or use the addon button at the minimap)
- `/bb bid [item]` – start an auction (shift-click the item)
- `/bb guild start` – officers: create the shared guild book
- `/bb test` / `/bb testbieten` – try everything solo
- `/bb help` – list all commands

---

# Deutsch

**Faire Beuteverteilung für eure Schlachtzüge.** BeuteBuch merkt sich automatisch jeden Boss-Kill, jeden Drop und wer ihn bekommen hat – und sorgt mit einem Punktesystem und Versteigerungen dafür, dass Beute gerecht verteilt wird.

## Funktionen
- **Loot-Protokoll:** Boss-Kills mit Anwesenden, Boss-Drops (auch noch offene), wer was wann bekommen hat – nachträglich korrigierbar.
- **Punktesystem (DKP-Stil):** Punkte für jede Anwesenheit bei einem Boss-Kill, Gegenstände kosten Punkte, Rangliste, lückenloses Punkte-Protokoll.
- **Bietsystem:** Der Raidleiter versteigert mit einem Klick. Bietfenster mit Countdown – Spieler **ohne Addon bieten einfach per Flüstern**. Verdeckt oder offen, Höchstpreis oder Zweitpreis (+1). Gleichstand: weniger Items gewinnt, dann Würfelwurf.
- **Raid-Verlauf:** Jeder Raidabend gespeichert, z. B. „Sa 12.12.26 – Geschmolzener Kern“, mit Bossen, Beute und Punkte-Bilanz jedes Teilnehmers. Raids umbenennen (z. B. „UBRS“) und Notizen anlegen.
- **Synchronisierung:** Der Raidleiter führt das BeuteBuch, alle anderen mit Addon sehen eine schreibgeschützte Live-Kopie.
- **Gilden-Synchronisierung:** Optional ein gemeinsames Gilden-BeuteBuch – auch zwischen den Raidabenden, beim Einloggen automatisch aktuell, außerhalb des Raids nur von Offizieren änderbar.
- **Punkteverfall & Obergrenze:** Wöchentlicher Verfall in Prozent an einem wählbaren Tag – verpasste Wochen werden nachgeholt, nie doppelt.
- **Export:** Punkte, Loot und Raids als CSV für Google Sheets/Excel, Rangliste als fertige Discord-Nachricht.
- **Einstellungen** unter Esc → Optionen → AddOns → BeuteBuch.
- **Deutsch & Englisch:** passt sich automatisch der Spielsprache an.

## Schnellstart
- `/bb` – Fenster öffnen (oder Addon-Knopf an der Minimap)
- `/bb bieten [Gegenstand]` – Versteigerung starten
- `/bb gilde start` – Offiziere: Gilden-BeuteBuch anlegen
- `/bb test` / `/bb testbieten` – alles allein ausprobieren
- `/bb hilfe` – alle Befehle

## Hinweise
- Zum Mitbieten braucht man das Addon nicht – mit Addon gibt es Bietfenster und die synchronisierte Punkteliste.
- WoW: Forever schützt manche Daten im Kampf („Secret Values“). BeuteBuch arbeitet nach dem Kampf und überspringt geschützte Werte.
- Fehler gefunden? Bitte mit der vollständigen Lua-Fehlermeldung (z. B. via BugSack) in den Kommentaren melden.

# BeuteBuch – Raid-Loot, Punkte & Versteigerungen für WoW: Forever

**Faire Beuteverteilung für eure Schlachtzüge.** BeuteBuch merkt sich automatisch jeden Boss-Kill, jeden Drop und wer ihn bekommen hat – und sorgt mit einem Punktesystem und Versteigerungen dafür, dass Beute gerecht verteilt wird.

<!-- Nach dem Hochladen unter "Images" hier den Bild-Link einfügen: ![Hauptfenster](BILD-URL) -->

## Funktionen

### Loot-Protokoll
- Boss-Kills mit allen Anwesenden
- Boss-Drops – auch noch **offene** (nicht vergebene) Gegenstände
- Wer welchen Gegenstand wann von welchem Boss bekommen hat
- Nachträglich korrigierbar: Empfänger, Kosten, löschen, ignorieren
- **Raid-Verlauf:** jeder Raidabend mit Datum, Bossen, Beute und Punkte-Bilanz jedes Teilnehmers – umbenennbar und mit Notiz

### Punktesystem (DKP-Stil)
- Punkte für jede Anwesenheit bei einem Boss-Kill (Standard +10)
- Gegenstände kosten Punkte (Standard 20 bzw. der Versteigerungspreis)
- Rangliste: wer am längsten nichts bekommen hat, steht oben
- Bonuspunkte für die ganze Gruppe mit einem Klick
- Lückenloses Punkte-Protokoll für volle Transparenz
- Punktestand per Knopfdruck in den Raid-Chat

### Punkteverfall & Obergrenze
- Wöchentlicher Verfall in Prozent an einem wählbaren Tag – Veteranen horten nicht endlos, Neue holen auf
- Verpasste Wochen werden nachgeholt, nie doppelt
- Optionale Punkte-Obergrenze

### Synchronisierung
- Der Raidleiter (oder ein Assistent per `/bb leiten`) führt das BeuteBuch
- Alle anderen mit BeuteBuch bekommen Punkte, Verlauf und Boss-Drops automatisch – als schreibgeschützte Kopie
- Ein gültiger Punktestand für alle, kein Streit über Zahlen
- Wer später dazukommt, erhält den aktuellen Stand automatisch
- **Gilden-Synchronisierung:** ein gemeinsames Gilden-BeuteBuch, auch zwischen den Raidabenden – beim Einloggen automatisch aktuell, außerhalb des Raids nur von Offizieren änderbar

### Export
- Punkte, Loot und Raids als CSV für Google Sheets/Excel
- Rangliste als fertige Discord-Nachricht
- `/bb check`: Wer in der Gruppe hat BeuteBuch?

### Bietsystem
- Raidleiter/Assistenten versteigern Beute mit einem Klick
- Bietfenster mit Countdown für alle Addon-Nutzer
- Spieler **ohne Addon** bieten einfach per Flüstern
- Verdeckte oder offene Gebote, Höchstpreis oder Zweitpreis (+1)
- Gleichstand: weniger erhaltene Items gewinnt, dann Würfelwurf
- Gewinner wird automatisch mit Preis eingetragen

<!-- ![Versteigerung](BILD-URL) -->

## Schnellstart
- `/bb` – Fenster öffnen (oder Addon-Knopf an der Minimap)
- Einstellungen: Esc → Optionen → AddOns → BeuteBuch (oder `/bb optionen`)
- `/bb bieten [Gegenstand]` – Versteigerung starten
- `/bb test` / `/bb testbieten` – alles allein ausprobieren
- `/bb hilfe` – alle Befehle

## Hinweise
- Zum Mitbieten braucht man das Addon nicht (Flüstern reicht) – mit Addon gibt es Bietfenster und die synchronisierte Punkteliste.
- WoW: Forever schützt manche Daten im Kampf („Secret Values“). BeuteBuch arbeitet nach dem Kampf und überspringt geschützte Werte.
- Fehler gefunden? Bitte mit der Lua-Fehlermeldung (z. B. via BugSack) melden.

---

## English summary
BeuteBuch ("loot book") tracks raid boss kills, boss drops and who received which item, runs a DKP-style points system (points for attendance, items cost points) syncs everything from the raid leader to all group members running the addon (read-only copy), optionally keeps one shared guild book across raids, supports weekly point decay and a point cap, exports CSV/Discord, and includes a bidding system: raid leaders auction items, players bid via a popup or by whispering a number. Blind or open bids, first or second price, tie-break by fewer items received, then a roll. Interface is currently German. Commands: `/bb`, `/bb bieten [item]`, `/bb hilfe`.

# BeuteBuch – Changelog

## 1.6.0
- **Neu: Deutsch und Englisch.** BeuteBuch spricht automatisch die Sprache des Spiels: Deutsch bei deutschem Client, Englisch bei allen anderen Sprachen. Fenster, Einstellungen, Chatmeldungen, Hilfe, Datumsformat und Export sind übersetzt.
- Englische Befehle zusätzlich zu den deutschen: `/bb help`, `/bb points`, `/bb bid`, `/bb offer`, `/bb pass`, `/bb end`, `/bb cancel`, `/bb guild on|off|start`, `/bb decay`, `/bb cap`, `/bb lead`, `/bb sync full` u. a.
- `/bb bid 25` (Zahl statt Gegenstand) gibt direkt ein Gebot ab.
- **New: German and English.** BeuteBuch follows your game language automatically (German client → German, all other languages → English).
- Der Discord-Teil aus 1.5.1 (`/bb discord`, Abschnitt „Community“ in den Einstellungen) ist ebenfalls übersetzt.

## 1.5.1
- **Neu: Discord-Server.** `/bb discord` zeigt den Link zu unserem Discord (Hilfe, Bugs & Ideen) zum Kopieren an.
- Neuer Abschnitt „Community“ auf der Einstellungsseite mit Discord-Knopf.
- Nach einem Update erscheint einmalig ein kurzer Hinweis auf den Discord im Chat.

## 1.5.0
- **Neu: Gilden-Synchronisierung.** Ein gemeinsames Gilden-BeuteBuch für alle Gildenmitglieder mit BeuteBuch – auch außerhalb des Raids. Ein Offizier legt es einmalig an (`/bb gilde start`), alle anderen schalten die Gilden-Synchronisierung ein (`/bb gilde an`) und erhalten beim Einloggen automatisch den neuesten Stand. Änderungen werden live über den Gildenkanal verteilt. Außerhalb des Raids können nur Offiziere ändern.
- **Neu: Punkteverfall.** Wöchentlicher Verfall in Prozent an einem wählbaren Wochentag (Standard: aus, Mittwoch). Verpasste Wochen werden nachgeholt, der Zeitpunkt wird synchronisiert, damit nie doppelt abgezogen wird. Manuell: `/bb verfall <Prozent>`.
- **Neu: Punkte-Obergrenze** (`/bb obergrenze <Zahl>`).
- **Neu: Export** von Punkten, Loot und Raids als CSV für Google Sheets/Excel sowie als fertige Discord-Nachricht (`/bb export`).
- **Neu: `/bb check`** zeigt, wer in der Gruppe BeuteBuch hat (und welche Version).
- Einstellungsseite um Verfall, Obergrenze, Gilde, Export und Addon-Check erweitert.

## 1.4.0
- **Neu: Reiter „Raids“** – gespeicherter Verlauf aller Raidabende, z. B. „Sa 12.12.26 – Geschmolzener Kern“, „Mo 14.12.26 – UBRS“.
- Klick auf einen Raid zeigt die Details: Bosse in Reihenfolge, Drops mit Empfängern, weitere Beute und alle Teilnehmer mit verdienten und ausgegebenen Punkten, Items und Boss-Anwesenheit (z. B. 4/5).
- Raids lassen sich umbenennen (z. B. „UBRS“ statt „Schwarzfelsspitze“) und mit einer Notiz versehen.
- Raid-Verlauf, Namen, Notizen und Teilnehmer-Statistik werden mit der Gruppe synchronisiert.
- Raids aus älteren Versionen werden automatisch nachberechnet.

## 1.3.0
- **Neu: Einstellungsseite** unter Esc → Optionen → AddOns → BeuteBuch: Boss-Punkte, Kosten, Startpunkte, Mindestqualität, Bietzeit, Mindestgebot, Preis-Modus, sichtbare Gebote, Minus-Gebote und Flüster-Gebote per Regler, Auswahl und Haken.
- Knöpfe auf der Einstellungsseite: Fenster öffnen, Probe-Versteigerung, Daten zurücksetzen.
- `/bb optionen`, Zahnrad im Hauptfenster und Rechtsklick auf den Addon-Knopf an der Minimap öffnen die Einstellungen.

## 1.2.0
- **Neu: Synchronisierung.** Wer das BeuteBuch führt (automatisch der Raidleiter oder per `/bb leiten` ein Assistent), verteilt Punkte, Loot-Verlauf und Boss-Drops automatisch an alle in der Gruppe, die BeuteBuch haben.
- Alle anderen sehen eine schreibgeschützte Kopie – so gibt es nur einen gültigen Punktestand.
- Wer neu dazukommt oder `/reload` macht, erhält automatisch den aktuellen Stand (Punkte zuerst, dann die letzten 80 Loot-Einträge). `/bb sync voll` holt den kompletten Verlauf.
- Verlässt die führende Person die Gruppe, übernimmt der neue Raidleiter nahtlos mit dem synchronisierten Stand.
- Eine bisherige eigene Liste wird vor dem ersten Abgleich gesichert, nicht gelöscht.
- Sync-Status unten rechts im Fenster.

## 1.1.0
- **Neu: Bietsystem.** Raidleiter und Assistenten versteigern Beute per `/bb bieten [Gegenstand]`, per Klick auf einen offenen Drop oder über das Menü eines Verlauf-Eintrags.
- Bietfenster für alle Addon-Nutzer mit eigenem Punktestand, Countdown und Gebot/Passen.
- Spieler ohne Addon bieten per Flüstern (nur die Zahl, oder „passe“).
- Verdeckte oder offene Gebote, „Höchstgebot zahlt“ oder Zweitpreis (+1), Mindestgebot, einstellbare Bietzeit, +15 Sekunden.
- Gleichstand: weniger erhaltene Items gewinnt, danach Würfelwurf.
- Gewinner wird automatisch mit dem Gebotspreis eingetragen; die spätere Loot-Meldung wird nicht doppelt gezählt.
- Probe-Versteigerung allein spielbar: `/bb testbieten`.

## 1.0.0
- Erste Version: Boss-Kills mit Anwesenden, Boss-Drops, Loot-Verlauf, Punktesystem (DKP-Stil), Punkte-Protokoll, Raid-Ansage.

# BeuteBuch – Raid-Loot, Punkte & Versteigerungen für WoW: Forever

[![Discord](https://img.shields.io/badge/Discord-Forever--Addons-5865F2?logo=discord&logoColor=white)](https://discord.gg/uEaAeNwx8R)

> 💬 **Hilfe, Bugs & Ideen:** Komm auf unseren Discord-Server **[Forever-Addons](https://discord.gg/uEaAeNwx8R)** – dort gibt es Support, Updates und ein Forum für Fehlerberichte und Feature-Wünsche. Im Spiel zeigt `/bb discord` den Link an.

BeuteBuch sorgt für **faire Beuteverteilung im Schlachtzug**. Das Addon merkt sich automatisch, welche Bosse ihr getötet habt, was sie gedroppt haben und wer welchen Gegenstand bekommen hat. Mit einem Punktesystem und Versteigerungen bekommt jeder mit der Zeit seinen gerechten Anteil.

**Sprache:** BeuteBuch spricht automatisch die Sprache deines Spiels – Deutsch bei deutschem Client, Englisch bei allen anderen. Alle Befehle gibt es auf Deutsch und Englisch (z. B. `/bb bieten` = `/bb bid`, `/bb gilde an` = `/bb guild on`).

---

## Inhalt
1. [Installation](#1-installation)
2. [Das Prinzip in 30 Sekunden](#2-das-prinzip-in-30-sekunden)
3. [Ein Raidabend mit BeuteBuch](#3-ein-raidabend-mit-beutebuch)
4. [Das Fenster](#4-das-fenster)
5. [Das Punktesystem](#5-das-punktesystem)
6. [Das Bietsystem](#6-das-bietsystem)
7. [Die Synchronisierung](#7-die-synchronisierung)
8. [Alle Befehle & Einstellungen](#8-alle-befehle--einstellungen)
9. [Häufige Fragen](#9-häufige-fragen)
10. [Für Entwickler: Veröffentlichen](#10-für-entwickler-veröffentlichen)
11. [Hilfe & Community](#11-hilfe--community)

---

## 1. Installation

**Über die CurseForge-App (empfohlen):** Nach „BeuteBuch“ suchen, Spielversion *WoW Forever* wählen, installieren.

**Von Hand:**
1. Die Zip-Datei entpacken.
2. Den Ordner `BeuteBuch` kopieren nach
   `World of Warcraft\_forever_\Interface\AddOns\`
3. Spiel starten. In der Charakterauswahl unter **AddOns** prüfen, dass BeuteBuch aktiv ist.

Richtig installiert sieht es so aus:
```
_forever_\Interface\AddOns\BeuteBuch\BeuteBuch.toc
_forever_\Interface\AddOns\BeuteBuch\Core.lua
...
```

> Wird das Addon als „veraltet“ angezeigt, im Spiel `/dump (select(4, GetBuildInfo()))` eingeben und die angezeigte Zahl in `BeuteBuch.toc` bei `## Interface:` eintragen.

---

## 2. Das Prinzip in 30 Sekunden

- **Anwesenheit bringt Punkte:** Jeder Boss-Kill gibt allen Anwesenden Punkte (Standard: +10).
- **Beute kostet Punkte:** Wer einen Gegenstand bekommt, zahlt Punkte (Standard: 20 oder der Preis aus der Versteigerung).
- **Wer lange nichts bekommen hat, hat die meisten Punkte** und damit die besten Chancen bei der nächsten Versteigerung.
- **Eine Person führt das BeuteBuch** (normalerweise der Raidleiter). Alle anderen mit dem Addon sehen automatisch denselben Stand.
- **Mitbieten geht auch ohne Addon**: einfach dem Raidleiter eine Zahl flüstern.

---

## 3. Ein Raidabend mit BeuteBuch

**Vorher (Raidleiter):**
- Gruppe bilden. Als Raidleiter führst du das BeuteBuch automatisch. Ein Assistent kann mit `/bb leiten` übernehmen.
- Optional Bonuspunkte für Pünktlichkeit: Knopf **„Gruppe +Punkte“** oder `/bb raid 5 Pünktlich`.

**Während des Raids – läuft von selbst:**
1. Ihr tötet einen Boss → BeuteBuch notiert den Kill und alle Anwesenden und vergibt die Boss-Punkte.
2. Jemand öffnet die Beute → BeuteBuch merkt sich die Drops.
3. Ein Gegenstand wird verteilt → BeuteBuch trägt Empfänger und Kosten ein.

**Beute versteigern (Raidleiter):**
1. Reiter **Boss-Drops** öffnen und auf einen „(offen)“-Drop klicken, oder `/bb bieten [Gegenstand]` eingeben.
2. Alle bieten 30 Sekunden lang.
3. BeuteBuch verkündet den Gewinner und trägt ihn mit dem Preis ein.
4. Du gibst den Gegenstand wie gewohnt weiter (Plündermeister oder Handel). Das wird nicht doppelt gezählt.

**Nachher:**
- **„Punkte ansagen“** postet die Rangliste in den Raid-Chat.
- Fehler korrigieren: im **Verlauf** auf den Eintrag klicken → Empfänger oder Kosten ändern bzw. löschen. Die Punkte werden automatisch richtig verrechnet.

---

## 4. Das Fenster

Öffnen mit `/bb` oder über den Addon-Knopf an der Minimap.

| Reiter | Zeigt | Klick auf eine Zeile |
|---|---|---|
| **Verlauf** | Alle vergebenen Gegenstände: Datum, Boss, Gegenstand, Empfänger, Kosten | Versteigern, Kosten/Empfänger ändern, ignorieren, löschen |
| **Boss-Drops** | Jeder Boss-Kill mit Anwesenden und Drops; nicht vergebene Drops als „(offen)“ | Offener Drop → Versteigerung starten |
| **Punkte** | Rangliste: Punkte, erhaltene Items, Boss-Kills, letztes Item | Punkte von Hand ändern |
| **Raids** | Alle Raidabende: Datum, Raid, Bosse, Items, Spieler | Linksklick: Details des Abends · Rechtsklick: Name/Notiz |

**Raid-Verlauf:** Jeder Raidabend wird gespeichert, z. B. „Sa 12.12.26 – Geschmolzener Kern“ und „Mo 14.12.26 – UBRS“. In den Details siehst du:
- die Bosse in Reihenfolge, mit Drops und Empfängern,
- weitere Beute (Trash),
- alle Teilnehmer mit verdienten und ausgegebenen Punkten, erhaltenen Items und Boss-Anwesenheit (z. B. 4/5).

Ein neuer Raidabend beginnt automatisch, wenn ihr eine andere Instanz betretet oder mehr als 6 Stunden seit der letzten Aktivität vergangen sind. Den Namen übernimmt BeuteBuch aus dem Spiel. Unterscheidet das Spiel nicht genau genug (Obere und Untere Schwarzfelsspitze haben denselben Namen), benenne den Raid per Rechtsklick um, z. B. in „UBRS“. Name und Notiz werden mit der Gruppe synchronisiert.

- **Maus über einen Gegenstand** zeigt den Tooltip. **Shift-Klick** verlinkt ihn im Chat.
- **„Nur aktuelle Gruppe“** (Reiter Punkte) blendet alle aus, die gerade nicht dabei sind.
- **Unten rechts** steht der Sync-Status und ob gerade mitgeschrieben wird.

---

## 5. Das Punktesystem

| Ereignis | Punkte | Einstellen mit |
|---|---|---|
| Boss-Kill (alle Anwesenden) | +10 | `/bb bosspunkte <Zahl>` |
| Gegenstand ohne Versteigerung | −20 | `/bb kosten <Zahl>` |
| Gegenstand per Versteigerung | − Gebotspreis | – |
| Bonus für die Gruppe | beliebig | `/bb raid <Zahl> [Grund]` |
| Einzelner Spieler | beliebig | `/bb punkte <Name> <+/-Zahl> [Grund]` |

- **Erfasste Gegenstände:** Standardmäßig nur epische und bessere. Ändern mit `/bb qualitaet <2-5>` (2 = grün, 3 = blau, 4 = episch, 5 = legendär).
- **Ignorieren:** Gegenstände wie Quest-Items lassen sich über das Klick-Menü im Verlauf dauerhaft ignorieren.
- **Protokoll:** Jede Punkteänderung wird mit Zeit und Grund gespeichert.
- **Punkteverfall:** Optional verlieren alle jede Woche einen Prozentsatz ihrer Punkte (z. B. 10 % jeden Mittwoch). So können Veteranen nicht endlos horten und Neue holen auf. Verpasste Wochen werden nachgeholt, nie doppelt. Einstellen in den Optionen, sofort anwenden mit `/bb verfall <Prozent>`.
- **Obergrenze:** Optional kann niemand mehr als X Punkte sammeln (`/bb obergrenze <Zahl>`).
- **Wo mitgeschrieben wird:** Nur in Schlachtzügen. Mit `/bb dungeons` auch in 5er-Dungeons, zum Beispiel zum Testen.

---

## 6. Das Bietsystem

**Starten** kann die Person, die das BeuteBuch führt (Raidleiter oder Assistent):
- `/bb bieten ` eingeben und den Gegenstand per Shift-Klick einfügen, oder
- im Reiter **Boss-Drops** auf einen offenen Drop klicken, oder
- im **Verlauf** einen Eintrag anklicken → „Versteigern (neu vergeben)“.

**Bieten mit Addon:** Es öffnet sich ein Bietfenster mit Gegenstand, deinem Punktestand und Countdown. Zahl eingeben → **Bieten**, oder **Passen**. Bis zum Ende darfst du dein Gebot ändern.

**Bieten ohne Addon:** Dem Raidleiter nur die Zahl flüstern, z. B. `25`, oder `passe`. Du bekommst eine Bestätigung zurückgeflüstert.

**Regeln:**
| Regel | Standard | Umschalten |
|---|---|---|
| Bietzeit | 30 Sekunden | `/bb bietzeit <Sek.>`, im Fenster „+15 Sek.“ |
| Mindestgebot | 1 | `/bb mindestgebot <Zahl>` |
| Gebote sichtbar? | verdeckt | `/bb offen` |
| Preis | Höchstgebot zahlt | `/bb modus` → Zweitpreis (zweithöchstes Gebot + 1) |
| Mehr bieten als man hat? | nein | `/bb minus` |

**Gleichstand:** Wer weniger Gegenstände bekommen hat, gewinnt. Ist auch das gleich, entscheidet ein Würfelwurf (1–100).

**Ausprobieren ohne Gruppe:** `/bb testbieten` startet eine Probe mit zwei erfundenen Mitbietern.

---

## 7. Die Synchronisierung

Damit alle denselben Punktestand sehen, **führt eine Person das BeuteBuch**. Alle anderen bekommen eine **schreibgeschützte Kopie**.

| Situation | Was passiert |
|---|---|
| Gruppe wird gebildet | Der Raidleiter führt automatisch. |
| Leiter hat das Addon nicht | Ein Assistent gibt `/bb leiten` ein. |
| Boss-Kill, Vergabe, Korrektur | Wird nach etwa 1 Sekunde an alle verteilt. |
| Jemand kommt neu dazu / `/reload` | Erhält den Stand automatisch: Punkte zuerst, dann die letzten 80 Loot-Einträge. |
| Ganzen Verlauf holen | `/bb sync voll` |
| Führende Person verlässt die Gruppe | Der neue Raidleiter übernimmt mit dem synchronisierten Stand. |
| Mitspieler versucht etwas zu ändern | Hinweis: „… führt das BeuteBuch“. Nichts wird verändert. |

- **Deine alte Liste geht nicht verloren:** Hattest du vorher eine eigene Liste, wird sie vor dem ersten Abgleich gesichert.
- **Status:** steht unten rechts im Fenster. Ein Klick darauf fordert den Stand neu an.
- **Drosselung durch WoW:** Kleine Änderungen sind sofort da, ein kompletter Abgleich kann bis zu einer Minute dauern. Während Bosskämpfen wird nichts übertragen.

### Gilden-Synchronisierung (auch außerhalb des Raids)

Mit der Gilden-Synchronisierung teilt sich die ganze Gilde **ein gemeinsames BeuteBuch**, auch zwischen den Raidabenden.

1. **Einmalig:** Ein Offizier gibt `/bb gilde start` ein (oder Knopf „Gilden-BeuteBuch anlegen“ in den Einstellungen). Sein Stand wird zum Gilden-Buch.
2. **Alle anderen:** In den Einstellungen „Gilden-Synchronisierung“ einschalten oder `/bb gilde an`. Beim Einloggen holt sich BeuteBuch automatisch den neuesten Stand von einem Gildenmitglied, das gerade online ist.
3. **Im Raid:** Der Raidleiter führt wie gewohnt. Seine Änderungen gehen an die Gruppe **und** über den Gildenkanal an alle Gildenmitglieder.
4. **Außerhalb des Raids:** Nur Offiziere (Recht auf Offiziersnotizen) können Punkte ändern.

So hat am nächsten Raidabend jeder Raidleiter automatisch den aktuellen Stand, auch wenn der Leiter wechselt.

> Es sollte pro Gilde nur **ein** Gilden-Buch geben. Laufen zwei Raidgruppen gleichzeitig, sollte nur eine davon mitschreiben.

### Export

`/bb export` (oder Einstellungen → „Exportieren“) öffnet ein Fenster mit vier Ansichten:
- **Punkte**, **Loot** und **Raids** als CSV-Tabelle zum Einfügen in Google Sheets oder Excel (Trennzeichen Semikolon)
- **Discord** als fertige Nachricht mit der Rangliste

Der Text ist bereits markiert: einfach **Strg+C** drücken.

### Wer hat BeuteBuch?

`/bb check` zeigt im Chat, wer in der Gruppe BeuteBuch hat und welche Version. Wer es nicht hat, kann trotzdem per Flüstern bieten.

---

## 8. Alle Befehle & Einstellungen

**Einstellungsseite:** Esc → Optionen → AddOns → **BeuteBuch**. Alternativ `/bb optionen`, das Zahnrad im Fenster oder ein Rechtsklick auf den Addon-Knopf an der Minimap. Dort stellst du alles per Regler, Auswahl und Haken ein: Boss-Punkte, Kosten, Startpunkte, Mindestqualität, Dungeons, Bietzeit, Mindestgebot, Preis-Modus, sichtbare Gebote, Minus-Gebote und Flüster-Gebote. Die Befehle unten machen dasselbe per Chat.

`/bb` und `/beutebuch` funktionieren gleich. `/bb hilfe` zeigt alle Befehle im Spiel.

**Allgemein**
| Befehl | Wirkung |
|---|---|
| `/bb` | Fenster öffnen/schließen |
| `/bb optionen` | Einstellungsseite öffnen |
| `/bb ansage [Anzahl]` | Rangliste der Anwesenden in den Raid-Chat |
| `/bb test` | Testboss und Testgegenstand anlegen |
| `/bb reset` | Alle Daten löschen (mit Rückfrage) |

**Punkte**
| Befehl | Wirkung |
|---|---|
| `/bb punkte <Name> <+/-Zahl> [Grund]` | Punkte eines Spielers ändern |
| `/bb raid <Zahl> [Grund]` | Allen in der Gruppe Punkte geben |
| `/bb bosspunkte <Zahl>` | Punkte pro Boss-Kill |
| `/bb kosten <Zahl>` | Kosten pro Gegenstand ohne Versteigerung |
| `/bb auto` | Automatische Boss-Punkte an/aus |
| `/bb qualitaet <2-5>` | Mindestqualität der erfassten Beute |
| `/bb dungeons` | Auch in 5er-Dungeons mitschreiben |

**Bieten**
| Befehl | Wirkung |
|---|---|
| `/bb bieten [Gegenstand]` | Versteigerung starten |
| `/bb gebot <Zahl>` / `/bb passen` | Mitbieten / passen |
| `/bb ende` / `/bb abbrechen` | Versteigerung beenden / abbrechen |
| `/bb bietzeit <Sek.>` / `/bb mindestgebot <Zahl>` | Bietzeit / Mindestgebot |
| `/bb modus` / `/bb offen` / `/bb minus` | Preis-Modus / sichtbare Gebote / Minus-Gebote |
| `/bb testbieten` | Probe-Versteigerung allein |

**Synchronisierung**
| Befehl | Wirkung |
|---|---|
| `/bb leiten` | Du führst das BeuteBuch für die Gruppe |
| `/bb sync` | Status anzeigen bzw. Stand neu anfordern |
| `/bb sync voll` | Kompletten Verlauf holen |
| `/bb check` | Wer in der Gruppe hat BeuteBuch? |

**Gilde, Verfall & Export**
| Befehl | Wirkung |
|---|---|
| `/bb gilde` | Status der Gilden-Synchronisierung |
| `/bb gilde an` / `/bb gilde aus` | Gilden-Synchronisierung ein/aus |
| `/bb gilde start` | Gilden-BeuteBuch anlegen (nur Offiziere) |
| `/bb verfall` | Einstellung und nächsten Termin anzeigen |
| `/bb verfall <Prozent>` | Verfall sofort anwenden (mit Rückfrage) |
| `/bb obergrenze <Zahl>` | Punkte-Obergrenze (0 = keine) |
| `/bb export` | Export-Fenster (CSV/Discord) |
| `/bb discord` | Link zu unserem Discord-Server (Hilfe, Bugs & Ideen) |

---

## 9. Häufige Fragen

**Ich finde BeuteBuch nicht in der AddOn-Liste.**
In der Charakterauswahl steht es unter der Kategorie **„Loot“** als „BeuteBuch (Raid-Loot & Punkte)“. Im Spiel findest du die Einstellungen unter Esc → Optionen → AddOns → BeuteBuch.

**Muss jeder das Addon haben?**
Nein. Nur wer das BeuteBuch führt, braucht es. Ohne Addon bietet man per Flüstern. Mit Addon bekommt man das Bietfenster und sieht die Punkteliste.

**UBRS (oder ein anderer 10er) taucht nicht im Raid-Verlauf auf.**
BeuteBuch schreibt standardmäßig nur in Instanzen mit, die das Spiel als Schlachtzug führt. Zählt das Spiel die Instanz als Dungeon, aktiviere „Auch in 5er-Dungeons mitschreiben“ (Einstellungen oder `/bb dungeons`).

**Warum wurde ein Gegenstand nicht erfasst?**
Ist er unter der Mindestqualität (Standard: episch)? Bist du in einem Schlachtzug? Führt jemand anderes das BeuteBuch? Dann erfasst nur diese Person.

**Ein Gegenstand wurde falsch eingetragen.**
Im Verlauf anklicken → Empfänger oder Kosten ändern bzw. löschen. Die Punkte werden automatisch korrigiert.

**Wo werden die Daten gespeichert?**
In `_forever_\WTF\Account\<Account>\SavedVariables\BeuteBuch.lua`. Eine Kopie dieser Datei ist eine Sicherung.

**Das Bietfenster erscheint nicht.**
Versteigerungen kann nur die Person starten, die das BeuteBuch führt, und nur Raidleiter oder Assistenten. Während eines Bosskampfs werden keine Addon-Nachrichten verschickt.

**Ich sehe einen Lua-Fehler.**
Bitte mit der vollständigen Fehlermeldung im Forum **#bug-reports** auf unserem [Discord](https://discord.gg/uEaAeNwx8R) melden. Am besten mit den Addons BugGrabber und BugSack aufzeichnen.

---

## 10. Für Entwickler: Veröffentlichen

**Spieler brauchen dafür nichts – weder GitHub noch sonst etwas.** Dieser Abschnitt ist nur für den Autor.

**Weg A – manuell (empfohlen für den Anfang):**
Die fertige Datei `BeuteBuch-<Version>.zip` auf [authors.curseforge.com](https://authors.curseforge.com) im Projekt unter *Files → Upload File* hochladen. Details stehen in `UPLOAD_ANLEITUNG.md`.

**Weg B – automatisch über GitHub (optional):**
Die Dateien `.github/workflows/release.yml` und `.pkgmeta` sind nur für diesen Weg da. Liegt der Code in einem GitHub-Repository, baut GitHub bei jedem neuen Versions-Tag (z. B. `v1.2.1`) automatisch die Zip-Datei und lädt sie auf CurseForge hoch. Wer Weg A nutzt, kann diese Dateien einfach ignorieren.

**Projektaufbau:**
| Datei | Inhalt |
|---|---|
| `BeuteBuch.toc` | Addon-Beschreibung für WoW (Version, Dateien, gespeicherte Variablen) |
| `Locales.lua` | Übersetzungen (Deutsch ist der Schlüssel, Englisch die Übersetzung) |
| `Core.lua` | Datenhaltung, Punkte, Loot-Erfassung, Befehle |
| `UI.lua` | Hauptfenster mit den drei Reitern |
| `Auction.lua` / `AuctionUI.lua` | Bietsystem und seine Fenster |
| `Sync.lua` | Synchronisierung in der Gruppe und in der Gilde |
| `Options.lua` | Einstellungsseite (Esc → Optionen → AddOns) |
| `Export.lua` | Export als CSV und Discord-Text |
| `Discord.lua` | Link zum Discord-Server (`/bb discord`, Hinweis nach Updates) |
| `CHANGELOG.md` | Änderungen je Version |
| `CURSEFORGE.md` | Text für die CurseForge-Projektseite |
| `media/` | Logo und Vorschaubilder |

Lizenz: MIT (siehe `LICENSE`).

---

## 11. Hilfe & Community

Auf unserem Discord-Server **[Forever-Addons](https://discord.gg/uEaAeNwx8R)** findest du:

- **Hilfe** bei Fragen zur Bedienung (#hilfe-help)
- **Fehlerberichte** im Forum #bug-reports – bitte mit Addon-Version und vollständiger Lua-Fehlermeldung
- **Feature-Wünsche** im Forum #feature-wünsche-ideas, abgestimmt wird mit 👍
- **Updates & Changelogs** – mit der Rolle *Update-Ping* wirst du bei neuen Versionen benachrichtigt

Dort gibt es auch unsere anderen Addons für WoW: Forever, z. B. **Paladin Healer** und **Paladin Debuffer**.

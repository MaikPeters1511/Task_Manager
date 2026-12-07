# Task-Manager für macOS

Ein nativer macOS-Task-Manager im Stil des **Windows-11-Task-Managers**: aufgeräumte Navigationsleiste, gruppierte Prozessliste mit Heatmap, Statusleistenicon mit Live-Datenanzeige und 60-Sekunden-Live-Diagramme für CPU, Arbeitsspeicher, Datenträger, Netzwerk und GPU. Geschrieben in Swift 6 mit SwiftUI und AppKit, live umschaltbar zwischen **Deutsch** und **Englisch**.

![Startbildschirm](docs/screenshots/00-start-logo.png)

> Die Screenshots in dieser README zeigen **Demo-Daten**, keine echten Prozesse eines Rechners. Sie werden mit `scripts/capture_screenshots.sh` aus den echten Ansichten der App erzeugt.

## Inhalt

- [Funktionen](#funktionen)
- [Screenshots](#screenshots)
- [Installation](#installation)
- [Bedienung](#bedienung)
- [Aus dem Quellcode bauen](#aus-dem-quellcode-bauen)
- [CI/CD mit GitHub Actions](#cicd-mit-github-actions)
- [Projektstruktur](#projektstruktur)
- [Tests und Qualitätssicherung](#tests-und-qualitätssicherung)
- [Sicherheit und Datenschutz](#sicherheit-und-datenschutz)
- [Bekannte Einschränkungen](#bekannte-einschränkungen)
- [Changelog](#changelog)
- [Lizenz](#lizenz)

## Funktionen

| Bereich | Was die App zeigt |
| :--- | :--- |
| **Prozesse** | Gruppierte Liste „Apps“ und „Hintergrundprozesse“, aufklappbare Hilfsprozesse, Heatmap, Effizienzmodus, Task beenden |
| **Leistung** | CPU (Gesamtauslastung oder pro Kern), Arbeitsspeicher, Datenträger, Netzwerk, GPU als Live-Diagramme |
| **App-Verlauf** | CPU-Zeit, Netzwerkvolumen und Spitzen-Speicher je App seit dem Start |
| **Autostart von Apps** | LaunchAgents mit Auswirkung (Hoch, Mittel, Niedrig) und „Im Finder zeigen“ |
| **Benutzer** | Prozesse je Benutzerkonto mit Summen für CPU und Speicher |
| **Details** | Dichte, sortierbare Tabelle mit PID, Benutzer, Status, CPU, Speicher, Threads, Ports und Pfad |
| **Dienste** | Hintergrunddienste mit PID, Status, Domain und Beschreibung |
| **Einstellungen** | Sprache (Deutsch / Englisch), Statusleisten-Datenanzeige mit Live-Vorschau, Design, Standard-CPU-Ansicht, Aktualisierungsgeschwindigkeit, verschlüsselter Diagnose-Export |

Außerdem:

- **Statusleistenicon mit Live-Datenanzeige** in der macOS-Menüleiste (vier Modi: *CPU & Arbeitsspeicher*, *CPU, RAM & Netzwerk*, *Nur CPU*, *Nur Symbol*) inklusive Pegelbalken, 60-Sekunden-Mini-Sparklines und Top-3-CPU-Prozessen im Popover
- **Deutsch / Englisch Live-Umschalter** in den Einstellungen und in der Menüleiste – schaltet alle Ansichten, Menüs sowie Zahlen- und Einheitenformate (`1.032,4 MB`, `0,1 MBit/s` ↔ `1,032.4 MB`, `0.1 Mbps`) sofort um
- Suche nach Name, Herausgeber oder PID (`⌘F`)
- Hell, Dunkel oder Systemdarstellung
- Rücksicht auf „Bewegung reduzieren“ und „Transparenz reduzieren“

## Screenshots

### Prozesse

Gruppierte Apps und Hintergrundprozesse. Die Zellen färben sich mit steigender Auslastung blau, das grüne Blatt markiert den Effizienzmodus.

![Prozesse](docs/screenshots/01-prozesse.png)

### Leistung

CPU als Gesamtauslastung über 60 Sekunden, mit Kennzahlen zu Takt, Prozessen, Threads, Betriebszeit und Caches.

![CPU Gesamtauslastung](docs/screenshots/02-leistung-cpu.png)

Umschaltbar auf die Ansicht **Logische Prozessoren** mit einem Diagramm pro Kern.

![CPU pro Kern](docs/screenshots/03-leistung-cpu-kerne.png)

<table>
  <tr>
    <td><img src="docs/screenshots/04-leistung-arbeitsspeicher.png" alt="Arbeitsspeicher"><br><sub>Arbeitsspeicher mit Speicherzusammensetzung</sub></td>
    <td><img src="docs/screenshots/05-leistung-datentraeger.png" alt="Datenträger"><br><sub>Datenträger 0</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/06-leistung-netzwerk.png" alt="Netzwerk"><br><sub>Netzwerk: Senden gestrichelt, Empfangen durchgezogen</sub></td>
    <td><img src="docs/screenshots/07-leistung-gpu.png" alt="GPU"><br><sub>GPU 0</sub></td>
  </tr>
</table>

### Weitere Ansichten

<table>
  <tr>
    <td><img src="docs/screenshots/08-app-verlauf.png" alt="App-Verlauf"><br><sub>App-Verlauf</sub></td>
    <td><img src="docs/screenshots/09-autostart.png" alt="Autostart von Apps"><br><sub>Autostart von Apps</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/10-benutzer.png" alt="Benutzer"><br><sub>Benutzer</sub></td>
    <td><img src="docs/screenshots/11-details.png" alt="Details"><br><sub>Details</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/12-dienste.png" alt="Dienste"><br><sub>Dienste</sub></td>
    <td><img src="docs/screenshots/13-einstellungen.png" alt="Einstellungen"><br><sub>Einstellungen</sub></td>
  </tr>
</table>

### Erweiterte Navigation

Über das Hamburger-Menü (`⌃⌘S`) zeigt die Leiste die Namen der Bereiche.

![Erweiterte Navigation](docs/screenshots/14-navigation-erweitert.png)

### Statusleistenicon mit Live-Datenanzeige

Direkt in der macOS-Menüleiste zeigt das Retina-Template-Icon Live-Pegelbalken und Monospace-Messwerte (auch bei geschlossenem Hauptfenster). Zur Auswahl stehen vier Modi (*CPU & Arbeitsspeicher*, *CPU, RAM & Netzwerk*, *Nur CPU*, *Nur Symbol*); ein Klick öffnet das Dashboard-Popover mit CPU-/RAM-Sparklines und den Top-3-CPU-Prozessen.

![Statusleistenicon und Popover](docs/screenshots/15-statusleiste.png)

### Mehrsprachigkeit (Deutsch & Englisch)

Über den Umschalter in den Einstellungen (oder im Menü *Task-Manager → Sprache / Language*) wechselt die gesamte App samt Zahlen- und Einheitenformatierung live zwischen **Deutsch** (`de_DE`) und **English** (`en_US`).

<table>
  <tr>
    <td><img src="docs/screenshots/16-englisch-prozesse.png" alt="English Processes View"><br><sub>Englische Prozessansicht (en_US-Zahlenformate &amp; Navigation)</sub></td>
    <td><img src="docs/screenshots/17-englisch-einstellungen.png" alt="English Settings View"><br><sub>Sprachumschalter &amp; Statusleisten-Konfiguration auf Englisch</sub></td>
  </tr>
</table>

## Installation

### Voraussetzungen

- macOS 14 (Sonoma) oder neuer
- Apple Silicon oder Intel (Universal-Installer)

### Mit dem Installer (empfohlen)

1. Auf der Seite [Releases](https://github.com/MaikPeters1511/Task_Manager/releases) die gewünschte Version öffnen und `Task-Manager-<Version>.pkg` herunterladen.
2. Die Datei per Doppelklick öffnen und dem Assistenten folgen.
3. Die App liegt danach unter `/Applications/Task-Manager.app`.

Alternativ `Task-Manager-<Version>.dmg` öffnen und die App in den Ordner **Programme** ziehen. Die Datei `SHA256SUMS.txt` im Release enthält die Prüfsummen (`shasum -a 256 -c SHA256SUMS.txt`).

### Erster Start auf einem anderen Mac

Die App ist **nur ad hoc signiert und nicht notarisiert**, weil kein Apple-Developer-Zertifikat verwendet wird. Gatekeeper blockiert sie deshalb beim ersten Öffnen:

- Rechtsklick auf die App, **Öffnen** wählen und bestätigen. Alternativ unter *Systemeinstellungen → Datenschutz & Sicherheit* auf **Trotzdem öffnen** klicken.
- Oder im Terminal: `xattr -dr com.apple.quarantine /Applications/Task-Manager.app`

Eine Signatur ohne Warnung erfordert eine Developer-ID-Signatur mit Notarisierung (kostenpflichtiges Apple-Developer-Konto).

## Bedienung

### Tastaturkürzel

| Kürzel | Aktion |
| :--- | :--- |
| `⌘N` | Neuen Task ausführen |
| `⌘F` | Suche fokussieren |
| `⌘R` | Jetzt aktualisieren |
| `⌘E` | Effizienzmodus für die Auswahl umschalten |
| `⌘1` bis `⌘8` | Prozesse, Leistung, App-Verlauf, Autostart, Benutzer, Details, Dienste, Einstellungen |
| `⌃⌘S` | Navigationsleiste ein- oder ausklappen |
| `⌘,` | Einstellungen |
| `Esc` | Suche leeren oder Fehlermeldung schließen |

### Prozesse verwalten

- **Task beenden:** Zeile auswählen und *Task beenden* klicken. Im Kontextmenü gibt es zusätzlich *Task sofort beenden*.
- **Effizienzmodus:** senkt die Priorität des Prozesses (`nice 15`). Das grüne Blatt in der Spalte *Status* zeigt den Modus an.
- **Neuen Task ausführen:** nimmt einen App-Namen (`Rechner`, `Safari`) oder den Pfad einer `.app` entgegen. Skripte und Shells werden abgelehnt.
- Es lassen sich nur Prozesse des eigenen Benutzerkontos steuern.

### Diagnose exportieren

*Einstellungen → Verschlüsselten Diagnosebericht exportieren…* speichert eine `.tmvault`-Datei mit Systemkennzahlen (ohne Benutzernamen, Befehlszeilen oder IP-Adressen), verschlüsselt mit AES-256-GCM.

## Aus dem Quellcode bauen

Voraussetzungen: Xcode 16 oder neuer mit Swift 6.

```bash
# Tests ausführen
swift test --disable-sandbox

# App-Bundle bauen (nur die eigene Architektur): build/Task-Manager.app
bash scripts/build_app_bundle.sh release

# Universal-Binary (Apple Silicon + Intel)
UNIVERSAL=1 bash scripts/build_app_bundle.sh release

# Installer (.pkg) und Disk-Image (.dmg): dist/
bash scripts/build_installer.sh

# Screenshots für diese README neu erzeugen
bash scripts/capture_screenshots.sh
```

Hinweise:

- `build_installer.sh` ruft `hdiutil` auf. In eingeschränkten Umgebungen (zum Beispiel Sandboxen) kann dieser Schritt scheitern, weil er Zugriff auf Disk-Image-Geräte braucht.
- `capture_screenshots.sh` baut eine **separate Variante** mit dem Compiler-Flag `SCREENSHOT_EXPORT` in `.build/screenshots`. Diese Variante rendert die Ansichten mit Demo-Daten in PNG-Dateien. Die ausgelieferte App enthält diesen Code nicht. Für das Starten der Variante braucht es eine normale Benutzersitzung mit Fensterzugriff, aber keine Bildschirmaufnahme-Berechtigung.
- `build_app_bundle.sh` signiert ad hoc mit Hardened Runtime und **ohne** die Datei `Config/TaskManager.entitlements`. Das gebaute Bundle läuft daher nicht in der App Sandbox, was für prozessübergreifende Messungen und `kill` nötig ist.

## CI/CD mit GitHub Actions

| Workflow | Auslöser | Aufgabe |
| :--- | :--- | :--- |
| [`ci.yml`](.github/workflows/ci.yml) | Push auf `main`, Pull Requests | `swift test` und Release-Build des App-Bundles auf macOS |
| [`release.yml`](.github/workflows/release.yml) | Tag `vX.Y.Z` | Tests, Universal-Build, `.pkg` und `.dmg` mit der Tag-Version, Prüfsummen, GitHub-Release mit Notizen aus dem Changelog |

Neue Version veröffentlichen:

```bash
git tag v1.0.1
git push origin v1.0.1
```

Der Abschnitt `## [1.0.1]` aus `CHANGELOG.md` wird zu den Release-Notizen. Die Installer heißen dann `Task-Manager-1.0.1.pkg` und `Task-Manager-1.0.1.dmg`.

## Projektstruktur

```text
Sources/
  TaskManagerCore/      Domänenmodell, Metriken, Formatierung, Sicherheit
    DomainContracts.swift              Modelle, ViewModel, Ringpuffer, Formatter
    LiveMacSystemMetricsProvider.swift Messwerte über Mach, BSD, sysctl, Metal
    SecurityAndProcessControl.swift    Validierung, Prozesssteuerung, Verschlüsselung
  TaskManagerApp/       SwiftUI- und AppKit-Oberfläche
    RootWorkspaceView.swift            Rahmen, Navigation, Suche
    MenuBarStatusViews.swift           Statusleistenicon (Retina-Template) und Popover
    ProcessesPageView.swift            Prozesse
    PerformancePageView.swift          Leistung
    SecondaryPagesView.swift           Weitere Bereiche und Dialoge
    SparklineAndAreaChartView.swift    60-Sekunden-Diagramme
    SplashView.swift                   Animierter Startbildschirm
Tests/TaskManagerTests/ Swift-Testing-Spezifikationen
Config/                 Info.plist, Entitlements, PrivacyInfo, Installer-Texte
Assets/                 App-Icon und Logo
scripts/                Build-, Installer- und Screenshot-Skripte
docs/screenshots/       Bilder für diese README
.agents/                Projekt-Skills und Agenten (TDD, Frontend, Security)
```

## Tests und Qualitätssicherung

Die Entwicklung folgt **Test-Driven Development** (Red → Green → Refactor) mit Swift Testing. Die Suite hat 42 Tests in 7 Suites und deckt ab:

- Ringpuffer für die 60-Sekunden-Verläufe und Heatmap-Berechnung
- Zweisprachige Formatierung aller Kennzahlen (`de_DE` und `en_US`) sowie Sprachumschaltung mit `UserDefaults`-Persistenz
- Statusleisten-Telemetrie in allen vier Anzeigemodi, Persistenz und Top-CPU-Prozessauswahl
- Pfadvalidierung (Shell-Zeichen, `..`, Interpreter, Skriptdateien) und Signalfreigabe
- Verschlüsselung (Round-Trip, zufällige Nonces, Manipulationserkennung, Schlüssellänge)
- ViewModel: Aktualisierung, Gruppierung, Suche, Sortierung und Aktionen mit Fehlerfällen

Zusätzlich gibt es Prüfskripte unter `.agents/skills/`:

```bash
bash .agents/skills/macos-swift-tdd/scripts/check_tdd_coverage.sh
bash .agents/skills/macos-ui-polish-and-verification/scripts/check_frontend_patterns.sh
bash .agents/skills/macos-security-audit/scripts/scan_macos_security.sh Sources
```

Die Tests prüfen die Logik, nicht die Darstellung der Oberfläche. Für die Views gibt es `#Preview`-Makros und die Screenshots.

## Sicherheit und Datenschutz

- **Keine Netzwerkzugriffe:** Die App sendet keine Daten und enthält keine Telemetrie. Sie liest nur lokale Systeminformationen.
- **Neuer Task:** Eingaben werden auf Shell-Zeichen, `..`, Interpreter und Skriptendungen geprüft. Gestartet werden nur `.app`-Bundles über `NSWorkspace`, nie über eine Shell.
- **Prozesssteuerung:** Nur eigene Prozesse, nie `pid <= 1`.
- **Verschlüsselung:** CryptoKit (AES-256-GCM) mit zufälliger Nonce je Export. Der Schlüssel liegt im Data-Protection-Schlüsselbund und nie in `UserDefaults` oder Dateien.
- **Logging:** `os.Logger` mit `privacy: .private` für Pfade und Eingaben.
- **Manifest:** `PrivacyInfo.xcprivacy` deklariert die genutzten Required-Reason-APIs, kein Tracking.

Ein unabhängiges Audit ergab „PASS WITH WARNINGS“. Die Befunde zu Interpreter-Denylist, Dateiauswahl und Schlüsselbund-Fallback sind umgesetzt. Offen sind zwei Punkte mit niedriger Schwere: der Schlüsselbund-Zugriff direkt aus der Ansicht (statt über ein Protokoll im ViewModel, was Tests erschwert) und die Absicherung gegen wiederverwendete PIDs beim Beenden.

## Bekannte Einschränkungen

- Datenträger-Auslastung, GPU-Auslastung und Netzwerkwerte pro Prozess sind **Näherungen**, weil macOS dafür keine exakten öffentlichen Schnittstellen bietet.
- Der Effizienzmodus nutzt `nice`. Ohne Administratorrechte lässt sich die Priorität nicht immer wieder erhöhen.
- Ohne Apple-Zertifikat funktioniert der Data-Protection-Schlüsselbund nicht. Ad hoc signierte Builds verwenden dann einen flüchtigen Schlüssel im Arbeitsspeicher, sodass exportierte Berichte nach einem Neustart der App nicht mehr entschlüsselt werden können.
- Die App ist weder notarisiert noch für den Mac App Store vorbereitet.

## Changelog

Siehe [CHANGELOG.md](CHANGELOG.md).

## Lizenz

Dieses Projekt steht unter der [MIT-Lizenz](LICENSE).

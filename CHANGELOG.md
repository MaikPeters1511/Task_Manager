# Changelog

Alle nennenswerten Änderungen an **Task-Manager** werden in dieser Datei festgehalten.
Das Format orientiert sich an [Keep a Changelog](https://keepachangelog.com/de/1.1.0/),
die Versionierung folgt [Semantic Versioning](https://semver.org/lang/de/).

## [1.1.0] – 2026-12-07

### Hinzugefügt

- **Deutsch / Englisch Sprachumschalter:** Live-Umschaltung der gesamten Oberfläche zwischen **Deutsch** (`de_DE`) und **English** (`en_US`) direkt in den Einstellungen sowie im macOS-Menü (*Task-Manager → Sprache / Language*), persistent gespeichert in `UserDefaults`.
- **Zweisprachige Zahlen- und Einheitenformate:** Automatische Anpassung aller Messwerte, Zeitstempel und Durchsatzangaben an die gewählte Sprache (`1.032,4 MB`, `0,1 MBit/s`, `4,05 GHz` auf Deutsch bzw. `1,032.4 MB`, `0.1 Mbps`, `4.05 GHz` auf Englisch) sowie lokalisierte Sicherheits- und Fehlermeldungen.
- **Statusleistenicon mit Live-Datenanzeige (`MenuBarExtra`):** Natives Retina-Template-Icon in der macOS-Menüleiste mit vertikalen CPU-/RAM-Pegelbalken und jitterfreien Monospace-Werten in vier wählbaren Modi:
  - *CPU & Arbeitsspeicher* (Standard)
  - *CPU, RAM & Netzwerk* (inkl. Live-Durchsatz `↓` / `↑`)
  - *Nur CPU*
  - *Nur Symbol*
- **Erweitertes Statusleisten-Popover & Einstellungssektion:** Popover-Dashboard mit 60-Sekunden-Mini-Sparklines für CPU und RAM, Live-Kennzahlen für Datenträger, Netzwerk und GPU, Top-3-CPU-Prozessen mit Direktklick in die Prozessliste sowie Modusauswahl; eigene Einstellungssektion *Statusleiste (Menüleiste)* mit Ein-/Aus-Schalter und Live-Vorschau.

### Geändert

- **Hintergrund-Aktualisierung:** Die periodische Messwerterfassung läuft jetzt zentral im `TaskManagerViewModel`, sodass das Statusleistenicon auch bei geschlossenem Hauptfenster kontinuierlich aktualisiert wird.
- **Tests:** Erweiterung der Swift-Testing-Suite auf **42 Tests in 7 Suites** für Sprachumschaltung, zweisprachige Formatierung und Statusleisten-Telemetrie.

## [1.0.0] – 2026-12-02

Erste Veröffentlichung: ein nativer macOS-Task-Manager im Stil des Windows-11-Task-Managers.

### Hinzugefügt

**Oberfläche (SwiftUI + AppKit)**
- Windows-11-Layout mit Titelleiste, zentrierter Suche, einklappbarer Navigationsleiste (Hamburger-Menü) und Statusanzeige der Aktualisierungsgeschwindigkeit.
- **Prozesse:** gruppierte Ansicht „Apps“ und „Hintergrundprozesse“ mit aufklappbaren Kindprozessen, App-Icons, Sortierung nach Name, Status, CPU, Arbeitsspeicher, Datenträger und Netzwerk, blaue Heatmap-Zellen, Live-Summen in den Spaltenköpfen.
- **Aktionen:** Neuen Task ausführen, Task beenden (sanft oder sofort), Effizienzmodus (grünes Blatt), Kontextmenü, Suche nach Name, Herausgeber oder PID.
- **Leistung:** 60-Sekunden-Live-Diagramme für CPU (Gesamtauslastung und Logische Prozessoren), Arbeitsspeicher (inkl. Speicherzusammensetzung), Datenträger, Netzwerk (Senden gestrichelt, Empfangen durchgezogen) und GPU, jeweils mit deutschen Kennzahlen.
- Weitere Bereiche: **App-Verlauf**, **Autostart von Apps**, **Benutzer**, **Details**, **Dienste** und **Einstellungen**.
- Menüleisten-Extra mit CPU-, RAM-, Datenträger- und Netzwerk-Kurzübersicht.
- Tastaturkürzel: `⌘N`, `⌘F`, `⌘R`, `⌘E`, `⌘1`–`⌘8`, `⌃⌘S`.
- Hell-, Dunkel- und Systemdarstellung; Unterstützung für „Bewegung reduzieren“ und „Transparenz reduzieren“; VoiceOver-Beschriftungen für Icon-Schaltflächen.
- Animierter Startbildschirm und neues App-Icon.

**Systemdaten (`TaskManagerCore`)**
- Echte Messwerte über Mach, BSD (`proc_pidinfo`, `proc_pid_rusage`), `sysctl`, `getifaddrs`, `statfs` und Metal: CPU pro Kern, Arbeitsspeicher, Prozesse, Threads, Netzwerkdurchsatz, Laufzeit, Cache-Größen.
- Deutsche Formatierung (`de_DE`) für Prozent, MB, GB, MB/s, MBit/s, GHz und Betriebszeit.

**Sicherheit**
- Pfadvalidierung für „Neuen Task ausführen“: lehnt leere Eingaben, Shell-Sonderzeichen, `..`, Shells und Interpreter, Skriptdateien und Nicht-`.app`-Ziele ab.
- Prozesssteuerung nur für eigene Prozesse; `pid <= 1` und fremde Benutzer sind geschützt.
- Verschlüsselter Diagnose-Export mit AES-256-GCM (CryptoKit); Schlüssel im Data-Protection-Schlüsselbund.
- Datenschutzfreundliches Logging mit `os.Logger`, kein `print()` oder `NSLog()`.
- App Sandbox-Entitlements, Hardened Runtime und `PrivacyInfo.xcprivacy` im Projekt.

**Entwicklung und Verteilung**
- Swift 6 mit strikter Nebenläufigkeit, `@Observable` und `@MainActor`.
- Testgetriebene Entwicklung (Red → Green → Refactor) mit Swift Testing: 33 Tests in 5 Suites.
- Eigene Projekt-Skills und Agenten für TDD, Frontend und Security (`.agents/`).
- Skripte für App-Bundle, Universal-Installer (`.pkg`), Disk-Image (`.dmg`) und README-Screenshots.
- Installer für Apple Silicon und Intel, macOS 14 oder neuer.
- MIT-Lizenz (`LICENSE`).
- GitHub Actions: `ci.yml` (Tests und Build) und `release.yml` (Installer als Download unter der Versionsnummer im GitHub-Release).

### Bekannte Einschränkungen
- Die App ist nur ad hoc signiert und nicht notarisiert. Beim ersten Start auf einem anderen Mac muss Gatekeeper umgangen werden (siehe README).
- Die Datenträger-Auslastung, die GPU-Auslastung und die Netzwerkwerte pro Prozess sind Näherungswerte, da macOS dafür keine exakten öffentlichen Schnittstellen bietet.
- Der Effizienzmodus senkt die Priorität über `nice`. Ein Zurücksetzen auf Normalpriorität ist ohne Administratorrechte nicht immer möglich.
- Der Schlüsselbund-Export benötigt für den Data-Protection-Schlüsselbund eine Signatur mit Apple-Zertifikat. In ad hoc signierten Builds nutzt die App einen flüchtigen Schlüssel im Arbeitsspeicher.

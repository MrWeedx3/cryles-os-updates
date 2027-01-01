# Cryles OS – Updates

Installationsdateien für den Update-Knopf von Cryles OS, einer einfachen Oberfläche für OpenWrt.

- `latest.txt`: aktuelle Version, unterschrieben in `latest.txt.sig`
- `cryles-os-VERSION.tar.gz`: die Installationsdatei

Neue Version: `cryles-os-VERSION.tar.gz` auf `main` legen. GitHub Actions prüft die Datei, unterschreibt `latest.txt` mit dem Secret `UPDATE_KEY` und lädt beides hoch. Erst dann bieten Router das Update an. Dateien, die schon samt `latest.txt` unterschrieben sind, bleiben unverändert.

Alle Rechte vorbehalten, siehe `LICENSE`. Teile auf Basis von LuCI stehen unter der Apache License 2.0, siehe `LICENSE-Apache-2.0`.
Cryles OS ist kein Produkt des OpenWrt-Projekts und wird nicht von ihm unterstützt.

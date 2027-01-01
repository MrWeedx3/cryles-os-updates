#!/bin/bash
# veroeffentlichen.sh pruefen|unterschreiben   Läuft in GitHub Actions, siehe workflows/veroeffentlichen.yml
# pruefen         sucht die höchste Version und lehnt Dateien ab, die auf Routern Schaden anrichten könnten
# unterschreiben  schreibt latest.txt und latest.txt.sig; der Schlüssel kommt aus UPDATE_KEY
# Gibt es keine höhere Version als in latest.txt, wird nur der Schlüssel getestet.
set -euo pipefail
cd "$(dirname "$0")/.."
# Öffentlicher Teil des Schlüssels, derselbe wie /usr/share/klar/update.pub auf den Routern
PUB=${PUB:-RWS8BIfvA4jdryXgpAPDCB78/OV6lH7YU1CNrQDZCEVN9CaCavNpi73E}
die() { echo "::error::$*"; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; umask 077

ALT=$(sed -n 's/^version=//p' latest.txt)
NEU=$(ls | sed -nE 's/^cryles-os-([0-9]+\.[0-9]+\.[0-9]+)\.tar\.gz$/\1/p' | sort -V | tail -1)
[ -n "$ALT" ] && [ -n "$NEU" ] || die "latest.txt oder Installationsdatei fehlt"
NEUER=
[ "$NEU" = "$ALT" ] || [ "$(printf '%s\n' "$ALT" "$NEU" | sort -V | tail -1)" != "$NEU" ] || NEUER=1
F=cryles-os-$NEU.tar.gz

case "${1:-}" in
pruefen)
	[ -n "$NEUER" ] || { echo "Keine höhere Version als $ALT vorhanden."; exit 0; }
	tar -tzf "$F" > "$T/liste" || die "$F ist beschädigt"
	# Gleiche Sperren wie update.sh, dazu nur die Ordner, in die Cryles OS gehört. Hält auch versehentlich eingepackte Archive auf.
	if grep -vE '^\./(www|usr|etc|lib)/' "$T/liste" || grep -E '(^|/)\.\.(/|$)|^\./etc/(config|passwd|shadow)|\.(tar\.gz|tgz|sec)$' "$T/liste"; then
		die "$F enthält Dateien, die nicht hineingehören (siehe oben)"
	fi
	if tar -tvzf "$F" | grep -v '^-'; then die "$F enthält etwas anderes als normale Dateien (siehe oben)"; fi
	for d in release update.pub update.sh selftest.sh setup.sh; do
		tar -xzOf "$F" "./usr/share/klar/$d" > "$T/$d" 2>/dev/null && [ -s "$T/$d" ] || die "In $F fehlt $d"
	done
	grep -qx "VERSION=$NEU" "$T/release" || die "Die Version im Archiv ist nicht $NEU"
	# Mit einem anderen Schlüssel im Archiv nähmen die Router danach nie wieder ein Update an.
	[ "$(sed -n 2p "$T/update.pub")" = "$PUB" ] || die "Im Archiv steckt ein anderer Update-Schlüssel"
	echo "$F ist in Ordnung (bisher veröffentlicht: $ALT)."
	;;
unterschreiben)
	# Vom Inhalt der Schlüsseldatei zählt nur der Schlüssel selbst (104 Byte, beginnt immer mit RWRCSw).
	# Leerzeichen, Umbrüche und ein fehlendes = am Ende entstehen leicht beim Einfügen am Handy und schaden nicht.
	R=$(printf '%s' "${UPDATE_KEY:-}" | LC_ALL=C tr -cd 'A-Za-z0-9+/=:')
	K=$(grep -oE 'RWRCSw[A-Za-z0-9+/]{133}' <<<"$R" | head -1) || true
	if [ -z "$K" ]; then
		[ -n "$R" ] || die "Das Secret UPDATE_KEY fehlt oder ist leer"
		case "$R" in
		*RWRCSw*) die "Der Schlüssel in UPDATE_KEY ist unvollständig, am Ende fehlen Zeichen";;
		*"${PUB:0:20}"*) die "In UPDATE_KEY steht der öffentliche Schlüssel (update.pub), gebraucht wird der geheime (update.sec)";;
		*) die "In UPDATE_KEY steht kein Update-Schlüssel, die lange Zeile beginnt mit RWRCSw";;
		esac
	fi
	K="$K="
	printf 'untrusted comment: Cryles OS Updates\n%s\n' "$K" > "$T/update.sec"
	printf 'untrusted comment: Cryles OS Updates\n%s\n' "$PUB" > "$T/update.pub"
	if [ -n "$NEUER" ]; then
		printf 'version=%s\nfile=%s\nsha256=%s\n' "$NEU" "$F" "$(sha256sum "$F" | cut -d' ' -f1)" > "$T/latest.txt"
	else
		echo Schluesseltest > "$T/latest.txt"
	fi
	signify-openbsd -S -s "$T/update.sec" -m "$T/latest.txt" -x "$T/latest.txt.sig" || die "Unterschreiben fehlgeschlagen"
	signify-openbsd -V -q -p "$T/update.pub" -m "$T/latest.txt" -x "$T/latest.txt.sig" || die "UPDATE_KEY ist nicht der Schlüssel, den die Router kennen"
	[ -n "$NEUER" ] || { echo "Der Schlüssel passt. Es gibt nichts Neues zu veröffentlichen."; exit 0; }
	cat "$T/latest.txt" > latest.txt; cat "$T/latest.txt.sig" > latest.txt.sig
	echo "$NEU ist unterschrieben."
	;;
*) die "Aufruf: $0 pruefen|unterschreiben";;
esac

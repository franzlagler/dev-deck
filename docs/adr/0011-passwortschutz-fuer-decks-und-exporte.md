---
status: zurückgestellt – Decks (Scheibe 21) und Exporte (Scheibe 22) gebaut und vorerst herausgenommen
---

# Passwortschutz für Decks und Exporte

**Decks** lassen sich wie in Keynote mit einem Passwort schützen (Ablage ▸ Passwort festlegen …), optional mit Touch ID zum Öffnen. Das Package wird dann verschlüsselt gespeichert (AES-256-GCM, Schlüssel aus dem Passwort per PBKDF2 mit 600.000 Durchläufen); ohne Passwort sind Folien, Notizen, Medien und Theme nicht lesbar. Solange ein Deck gesperrt ist, erreicht es auch der Agent nicht. Touch ID nutzt ein Schlüsselbund-Element, das nur nach Benutzerbestätigung freigegeben wird.

**Exporte** bekommen im Export-Dialog „Mit Passwort schützen“. Der HTML-Export und die Textfassung werden dann zu je **einer verschlüsselten HTML-Datei**: Im Quelltext steht nur der verschlüsselte Inhalt (inklusive CSS, Skript und Bildern); ein kleines Skript entschlüsselt ihn im Browser mit dem eingegebenen Passwort (Web Crypto, AES-256-GCM, PBKDF2 600.000). Das PDF bekommt ein Passwort zum Öffnen, aber **keine Rechte-Einschränkungen** – Sperren wie „Kopieren verboten“ blockieren auch Screenreader.

Barrierefreiheit der Passwortabfrage: sichtbar beschriftetes Feld mit Fokus beim Öffnen; Einfügen und Passwort-Manager erlaubt (WCAG 2.2, 3.3.8); Fehlermeldungen werden angesagt; kein Zeitlimit, keine Sperre nach Fehlversuchen; nach dem Entsperren Fokus auf den Titel und Ansage. Nach dem Entschlüsseln ist der Inhalt identisch mit dem ungeschützten Export.

Verworfen: verschlüsselte ZIP-Dateien – ZipCrypto (von macOS eingebaut) gilt als gebrochen; AES-ZIPs brauchen bei Empfängern oft ein Zusatzprogramm, dessen Bedienung wir nicht in der Hand haben. Ebenfalls verworfen: Passwort nur für PDFs ohne Textfassung (widerspricht ADR 0008).

**Touch ID** braucht einen Schlüsselbund-Eintrag, den macOS nur nach Benutzerbestätigung freigibt; das erlaubt macOS nur Apps, die mit einem Apple-Entwicklerteam signiert sind. Solange Access Deck nur lokal („ad hoc“) signiert ist, ginge nur das Passwort.

**Stand:** Beides ist gebaut und geprüft, aber vorerst herausgenommen – Decks im Commit `0398b4f` (per Revert entfernt), Exporte im Git-Stash „Scheibe 22 Geschützte Exporte (zurückgestellt)“.

## Consequences

Geschützte HTML-Exporte und Textfassungen brauchen JavaScript; die Zusage „ohne JavaScript nutzbar“ gilt nur für ungeschützte Exporte. Die Stärke hängt am Passwort – der Export-Dialog weist auf zu kurze Passwörter hin. Ein vergessenes Deck-Passwort lässt sich nicht wiederherstellen.

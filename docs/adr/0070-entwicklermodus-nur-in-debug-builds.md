# 0070 – Entwicklermodus nur in Debug-Builds

Status: angenommen. Ändert ADR 0060.

## Entscheidung

Der Entwicklermodus der Themes (ADR 0060) ist nur in Debug-Builds möglich. In der ausgelieferten App (Release) ist er weder sichtbar noch wirksam, auch wenn `themesEntsperrt` per `defaults write` gesetzt ist, und gespeicherte Änderungen an den mitgelieferten Themes werden beim Start ignoriert.

## Warum

Er ist ein Werkzeug für die Entwicklung. Wer die App nutzt, soll mitgelieferte Themes nicht versehentlich verändern, und gespeicherte Unterschiede sollen nie das Aussehen der Themes verfälschen.

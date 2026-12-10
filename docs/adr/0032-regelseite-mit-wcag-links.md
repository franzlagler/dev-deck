---
status: accepted
---

# Regelseite mit WCAG-Links im Browser

Ergänzt ADR 0031. Berührt die Grenze „keine Netzwerkzugriffe nach außen“ aus CLAUDE.md.

Die App zeigt alle Regeln des Regelwerks auf einer eigenen Seite (Hilfe ▸ Regeln, auch aus dem Reiter „Befunde“): Titel, was geprüft wird, wie man einen Befund behebt und welche WCAG-2.1-Kriterien dahinterstehen. Der Inhalt liegt in der Fachlogik (`RegelID.info`), ist zweisprachig und offline vorhanden.

Jedes Kriterium verweist auf die Erläuterung des W3C (`https://www.w3.org/WAI/WCAG21/Understanding/…`). Der Link öffnet **nur auf Klick im Standardbrowser des Nutzers**. Die App selbst lädt nichts, bindet nichts ein und verbindet sich nicht; sie öffnet keine Seite von selbst. Alle Links gehen auf `www.w3.org` über https, ein Test prüft das.

Das ist keine Ausnahme von der Regel, dass die App nicht ins Netz geht, sondern die Übergabe an den Browser. Weil CLAUDE.md die Grenze eng formuliert, steht sie dort ausdrücklich.

Regeln, die die App selbst vorgibt und die auf kein WCAG-Kriterium zurückgehen (heute die Folienart), zeigen das offen an, statt ein Kriterium zu erfinden.

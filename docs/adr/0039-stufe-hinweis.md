# 0039 – Stufe „Hinweis“ statt „Zu prüfen“

**Entscheidung:** Die zweite Stufe eines Befunds heißt „Hinweis“ (englisch „Notice“), nicht mehr „Zu prüfen“. Ersetzt den Namen aus ADR 0031; dessen Inhalt gilt weiter: Ein Hinweis sperrt den Agent nicht und warnt vor Präsentieren und Export nicht, bleibt aber sichtbar.

**Warum:** „Zu prüfen“ war doppeldeutig, weil es auch Regeln gibt, die nur der Nutzer prüfen kann (Prüfart „Selbst prüfen“). „Warnung“ steht im Glossar unter `_Avoid_` und meint schon die Warnung vor Präsentieren und Export. „Verdacht“ und „Vorsicht“ klangen nicht gut.

**Unverändert:** Kennung `zu_pruefen` im JSON des Agenten, der Enum-Fall `Befund.Stufe.zuPruefen`, orange Farbe und Warndreieck. Die Prüfart „Selbst prüfen“ behält ihren Namen. „Hinweisbalken“ im Theme ist ein anderes Ding.

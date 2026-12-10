---
status: accepted
---

# Größenstufen statt Überschriftengrößen

Ersetzt ADR 0010 in der Benennung der Größen und in den Titelgrößen der Gestaltung; das Rechenmodell aus Grundgröße und Verhältnis bleibt.

**Größenstufen:** Die Typo-Skala liefert Stufen in T-Shirt-Größen mit je mindestens zwei Zeichen, nicht mehr Größen für Überschriftenebenen. Eine Größe gehört zu keinem HTML-Element: Eine kleine `<h2>` oder eine große Zahl in einem `<p>` sind gleichermaßen richtig.

| Stufe | Rechnung | Standard-Theme |
|---|---|---|
| `sm` | Grundgröße ÷ Verhältnis, nie unter 24 px | 30 px |
| `md` | Grundgröße | 40 px |
| `lg` | × Verhältnis | 53 px |
| `xl` | × Verhältnis² | 71 px |
| `2xl` | × Verhältnis³ | 95 px |
| `3xl` | × Verhältnis⁴ | 126 px |
| `4xl` | × Verhältnis⁵ | 169 px |

Slides verwenden die Klasse `size-<stufe>`; das Token `--size-<stufe>` dahinter ist intern (ADR 0019). Die Klasse setzt Schriftgröße und Zeilenhöhe (ab `lg` die der Überschriften). Eine Stufe unter `sm` gibt es nicht: Text auf Folien bleibt aus Entfernung lesbar. Welche Stufe ein Element bekommt (Fließtext `md`, `<h3>` `lg`, `<h2>` `xl`, `<h1>` `2xl`), legt das Gerüst fest, nicht das Theme.

Eine Größenklasse ändert nur das Aussehen, nie die Struktur: Ein `<p class="size-2xl">` ist für Screenreader keine Überschrift. Struktur kommt aus `<h1>`–`<h3>` (WCAG 1.3.1); das steht in den Vorgaben des Agents.

**Verhältnis:** Die Auswahl heißt nach ihrer Wirkung statt nach musikalischen Intervallen: Dezent 1,2 · Ausgewogen 1,25 · Deutlich 1,333 · Kräftig 1,5.

**Titelgrößen der Gestaltung:** Titelfolie, Titel + Inhalt, Section und Statement wählen ihre Titelgröße als Stufe `2xl`, `3xl` oder `4xl` statt als Faktor auf den Folientitel. `4xl` gibt es, damit „sehr groß“ auf der Skala bleibt. Untertitel und Dachzeile wachsen stufenweise mit.

**Übernahme:** `--size-text`, `--size-h3`, `--size-h2` und `--size-h1` entfallen ohne Alias. Beim Öffnen eines Decks werden sie in Slides (in Tags und `<style>`) zu `--size-md`, `--size-lg`, `--size-xl` und `--size-2xl`; Titelgrößen `m`, `l`, `xl` in Themes zu `2xl`, `3xl`, `4xl`.

## Consequences

Titel mit Größe „Groß“ oder „Sehr groß“ verschieben sich leicht, weil sie auf der Skala liegen statt bei × 1,3 und × 1,6; bei Verhältnis 1,5 wird `4xl` deutlich größer als bisher „Sehr groß“. Abstände bleiben vorerst, wie sie sind (`--space-slide`, `--space-block`, `--space-gap`).

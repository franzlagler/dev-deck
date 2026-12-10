---
status: accepted
---

# iPhone als Fernbedienung über eine Seite im lokalen Netz

Präzisiert die Netzwerkregel in CLAUDE.md („Keine Netzwerkzugriffe nach außen“).

**Was:** Während des Präsentierens kann ein iPhone (oder jedes Gerät mit Browser) den Vortrag steuern. Die App liefert dafür selbst eine Seite im lokalen Netz aus; eine eigene iPhone-App gibt es vorerst nicht. Die Seite ist bewusst kompakt: Position („Folie 3 von 12“), vergangene und – mit Zielzeit – verbleibende Zeit, dazu Zurück und Weiter (Schritte der Code-Hervorhebung eingeschlossen), die den übrigen Bildschirm füllen. Keine Folienbilder und keine Speaker Notes: Dafür gibt es die Presenter-Ansicht, und vom Inhalt geht nur der Folientitel übers Netz (für die Ansage mit VoiceOver). Die Seite ist in der Sprache der App, mit VoiceOver bedienbar, folgt der Textgröße des Geräts, passt ohne Scrollen auf jedes iPhone und iPad, hoch und quer, und sagt jeden Wechsel an.

**Netz:** Die App lauscht nur, sie verbindet sich nie nach außen. Der Server läuft nur, solange präsentiert wird und die Einstellung „iPhone als Fernbedienung“ an ist (standardmäßig aus); mit dem Ende des Vortrags schließt er. macOS fragt beim ersten Mal nach dem Zugriff aufs lokale Netzwerk. Aktualisierungen kommen als Server-Sent Events, Befehle als POST – reines HTTP/1.1 über Network.framework, ohne Abhängigkeit.

**Kopplung mit PIN:** Die Fernbedienung braucht eine vierstellige PIN. Die App erzeugt sie selbst und zeigt sie in den Einstellungen, wo sie sich jederzeit neu erzeugen lässt. Sie liegt bei den übrigen Einstellungen, nicht im Schlüsselbund: Sie schützt nur die Steuerung eines Vortrags, und die Sperre nach zehn Fehlversuchen begrenzt das Raten. Die Presenter-Ansicht zeigt einen QR-Code und die Adresse als Text; beide öffnen nur die Seite. Dort wird zuerst die PIN eingegeben – vier Kästen wie bei Apple, darunter ein einziges echtes Eingabefeld für VoiceOver und Einfügen; nach der vierten Ziffer verbindet die Seite selbst –, dann bekommt das Gerät ein zufälliges Token (128 Bit), das für diesen einen Vortrag gilt. Nach zehn falschen PINs nimmt der Vortrag keine weiteren an – wer rät, trifft also mit höchstens 0,1 % Wahrscheinlichkeit. Ohne gültiges Token beantwortet der Server nichts außer der Seite selbst und der PIN-Eingabe.

Die Presenter-Ansicht zeigt die PIN unter dem QR-Code, damit man sie nicht in den Einstellungen nachsehen muss. Bei nur einem Bildschirm kann die Presenter-Ansicht auf dem Beamer landen; deshalb verschwinden QR-Code und PIN, sobald ein Gerät verbunden ist, und es bleibt nur „iPhone verbunden“ stehen.

**Verschlüsselung:** Die Verbindung ist nicht verschlüsselt. Ein selbst signiertes Zertifikat würde Safari mit einer Warnung quittieren, die man nicht wegklicken lernen soll. Wer im selben offenen WLAN mitliest, sieht nur Position, Folientitel, Zeit und die Befehle – keine Notizen und keine Folien. Ausweg im fremden WLAN, und wenn Geräte sich dort nicht sehen: den Mac mit dem persönlichen Hotspot des iPhones verbinden.

Verworfen: eine eigene iPhone-App mit direkter Verbindung (wie Keynote Remote) – sie bräuchte kein gemeinsames Netz, aber ein zweites Produkt samt Verteilung. Die Seite und das Protokoll lassen sich später für eine App weiterverwenden.

## Consequences

Die App braucht `NSLocalNetworkUsageDescription` und lauscht im Sandbox mit `com.apple.security.network.server` (bereits vorhanden). In der Presenter-Ansicht kommt ein Bereich „iPhone verbinden“ hinzu.

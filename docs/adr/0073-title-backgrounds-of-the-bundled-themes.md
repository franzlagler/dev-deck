---
status: accepted
---

# Title backgrounds of the bundled themes

Supplements ADR 0028 and 0053: bundled themes bring their own background image.

**Decision:** Terminal, Studio and Soft have their own background on title slide and section; section has the same one as the title slide. Statement and agenda stay with the background color. Paper stays without an image.

- **Terminal:** Image with green lines of code and a cursor on the dark ground, on the right, away from the title.
- **Studio:** Image of four shapes (square, circle, quarter circle, frame) in blue and black in the upper right corner.
- **Soft:** No image, but a diagonal gradient from accent to info in the colors of the theme. The app chooses the text on it according to ADR 0012; the kicker of the section is therefore set in the text color instead of the accent.

**Images in the package:** The two images are stored as JPEG (1920 × 1080) in `Core/Sources/Resources/theme-images` and are loaded into `Theme.images` at startup, like the images of a custom theme (ADR 0028). "Soften image" is off, the text color automatic.

**Contrast:** A test checks for title slide and section that the chosen text color in the text area reaches 4.5 : 1 against the image. The note "Check yourself" (ADR 0029) remains for every unchanged image.

**Version:** The versions stay 1; the themes were never published.

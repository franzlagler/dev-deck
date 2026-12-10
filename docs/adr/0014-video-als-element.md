---
status: accepted
---

# Video as an element, exactly per WCAG 2.1 AA

Videos exist as an element in the content of a slide, not as a background. A background video (still planned for later in ADR 0009) is rejected: motion behind text makes reading harder, and the benefit does not justify the effort.

We fulfill what WCAG 2.1 AA requires, and no more. Rule 13 "Video" checks every `<video>`:

- Always `controls` – the browser's controls are operable by keyboard and screen reader and allow pausing (2.1.1, 2.2.2).
- `autoplay` only together with `muted` – nothing starts by itself with sound (1.4.2).
- **With sound:** captions as `<track kind="captions" src="medien/….vtt">` (1.2.2). A transcript does not replace them. Plus the statement about audio description (Audiodeskription, 1.2.5) as `data-audio-description`: `not-needed` (the picture shows nothing that is not heard) or `included` (contained in the sound). Whether the statement is true the app cannot check; it only requires that it be made consciously.
- **Without sound (`muted`):** a description of what is visible – `<figcaption>` in the surrounding `<figure>` or `aria-describedby` (1.2.1).

No transcript as an addition, no editor for captions: you bring the `.vtt` file yourself.

Videos (MP4, MOV, M4V) are media of the deck. Poster frame (Standbild) and captions (WebVTT) **belong to their video**: the deck keeps the association in the manifest (`zubehoer`), and the files live in `medien/` like all media. In the media list they do not appear separately, only in the video's details; deleting and renaming the video takes them along. When a video is added, the app creates the poster frame from the first frame; in the video's details it can be replaced by an image of your own (as JPEG under the same name, so slides keep their reference) or created from the first frame again; it is set in the `poster` attribute and appears in the PDF, in preview images and as long as the video is not playing. Captions are added in the video's details or in the "Video" dialog; a `.vtt` added loose belongs to the video of the same name (`demo.vtt`, `demo.de.vtt` → `demo.mp4`). While presenting, the V key starts and stops the video of the current slide; the space bar advances. The HTML export takes videos and captions along and runs offline.

## Consequences

The app's media scheme serves byte ranges, because WebKit loads videos piecewise. The text version (Textfassung) contains the video's caption instead of the video. Packages get large with videos; there is no size limit for now.

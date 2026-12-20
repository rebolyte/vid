# Clean clipboard text

Collapse repeated spaces, tabs and line breaks in copied text.

Run from the project root:

```sh
./examples/build.sh clipboard
.build/examples/clipboard/app
```

**Try it:** Copy some untidy text, click Paste, check the preview, then click Copy cleaned.

**How it works:** SDL2 provides the clipboard. `react` recomputes the preview when the source changes. Nothing is read or written until you click.

**Limits:** Up to 255 printable ASCII characters. The automated test covers the cleanup but leaves your clipboard alone, so Paste and Copy are untested.

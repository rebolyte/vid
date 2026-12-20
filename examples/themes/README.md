# Theme gallery

Every VID element in six very different looks. The sixth is drawn by hand.

![The gallery in six themes](themes.png)

```sh
./examples/build.sh themes
.build/examples/themes/app
```

**Try it:** Type a name, move the slider, then switch themes. Everything you entered stays. The boxes at the bottom keep their own themes while the rest changes.

## How it works

- [app.zig](app.zig) declares the elements once. Choosing a theme calls `ui.useTheme`. "Own style" is a button style defined by the app, and takes its colors from the current theme.
- [sketch.zig](sketch.zig) is a theme that belongs to this app. It paints its own buttons, boxes and checkboxes over a paper texture.
- The other themes are in [themes.zig](../../vid-components/themes.zig), so any app can use them. REBOL 2 uses colors and sizes measured from the screenshots in the [REBOL/View guide](https://www.rebol.com/docs/view-guide.html).

[How to write a theme](../../docs/themes.md)

## Limits

The fonts come from macOS. REBOL 2 and Windows 95 text is smoother than the originals, which had no antialiasing.

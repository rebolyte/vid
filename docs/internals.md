# Testing and internals

## Testing an app

`probe.zig` drives the app the way a person would, by what is on screen. The build runs it in a hidden window with a temporary data folder.

```sh
./examples/build.sh greeting
```

| Helper | What it does |
| --- | --- |
| `try ui.expect("Saved")` | Fails unless an element shows exactly this text. Prints what is visible. |
| `ui.shows("Saved")` | Returns whether an element shows it. |
| `try ui.press("Save")` | Clicks a button. Fails if the pointer couldn't reach it. |
| `try ui.pressNth("Delete", 2)` | Clicks one of several buttons with the same caption, counting from 0. |
| `ui.typeText("milk")` | Types into the focused input. |
| `ui.submit()` | Presses Return. |
| `ui.nextInput(false)` | Presses Tab. Pass `true` for Shift-Tab. |
| `try ui.choose("Join Channel…")` | Chooses a menu item. |
| `ui.isChecked("People")` | Returns whether a menu item has a check mark. |
| `try ui.hover("Save", false)` | Moves the pointer over a button. Pass `true` to hold it down. |
| `try ui.colorOf("Save")` | Reads a button's background color in its current state. |
| `ui.wait(200)` | Lets time pass, in milliseconds. [Animations](motion.md#testing) only move when told to. |
| `ui.sliderValue(0)` | Reads a slider's position. |

Helpers look through every open window, newest first. Hidden elements, such as those in another tab, are ignored. After the probe, the build resizes the main window to its minimum width and 1000 pixels and fails if anything overflows sideways.

To run a built app's test again, and optionally save screenshots:

```sh
VID_EXAMPLE_DIR=$(mktemp -d) VID_SNAPSHOT_END=after.bmp .build/examples/todo/app --test
```

`VID_SNAPSHOT_START` saves the first view, and `VID_SNAPSHOT_WIDE` the view at 1000 pixels. Set `VID_THEME` to test in another [theme](themes.md#use-a-theme).

Tests draw at one pixel per point so that results match on every Mac. Set `VID_SCALE=2` to test and take screenshots as on a Retina screen. Text can be a little wider or narrower there, so check tight layouts at both.

`./docs/check.sh` builds and runs every complete app in these pages.

## Source map

| File | Responsibility |
| --- | --- |
| [signals.zig](../reactive/signals.zig) | Signals, computed values and effects. Adapted from Preact Signals. |
| [collection.zig](../vid-components/collection.zig) | Lists, pages and saving. |
| [layout.zig](../vid-components/layout.zig) | Ownership, containers, components, dynamic regions and tab panes. |
| [forms.zig](../vid-components/forms.zig) | Elements and test helpers. This is what apps import as `ui`. |
| [theme.zig](../vid-components/theme.zig), [paint.c](../vid-components/paint.c) | What a theme is, the default one, and drawing. |
| [motion.zig](../vid-components/motion.zig) | The clock, easing, moving and fading. |
| [themes.zig](../vid-components/themes.zig) | The other built-in themes. |
| [window.zig](../vid-components/window.zig) | System windows, input and drawing. |
| [menu.zig](../vid-components/menu.zig), [menu.m](../vid-components/menu.m) | The macOS menu bar. |
| [main.zig](../vid-components/main.zig) | App startup, the event loop and tests. |
| [build-app.sh](../vid-components/build-app.sh) | Compiles one app against the library. |
| [vid.zig](../vid-components/vid.zig) | Text values and widget bindings. Also holds the earlier fixed layout used by the [signal grid](../vid-grid/README.md). |

The first two don't depend on the interface, and their tests run without a window. LVGL provides widgets, layout and drawing. SDL2 provides the window, input and clipboard.

## From event to screen

1. SDL2 delivers an event. VID starts a batch and passes it to LVGL.
2. LVGL finds the widget, and its handler changes signals.
3. The batch ends. Effects whose signals changed run, oldest first.
4. Widgets bound directly to a changed signal update.
5. LVGL works out the layout and redraws the changed regions.
6. VID uploads those regions to a texture and presents it. Then the app sleeps, or draws the next frame if something is still moving.

Batching matters for safety as well as speed. A button may remove itself by rebuilding its region, and that can't happen until LVGL has finished with the click.

## How themes work

Each theme is compiled into LVGL styles that widgets share: one for each element and state. Switching rewrites those styles and redraws, so no widget is rebuilt and no view runs again. Bevels, text shadows and painters are custom LVGL style properties, which lets them follow states and inheritance like built-in ones.

Looks set on one widget, such as `.pad = 8`, override the theme and stay when it changes.

## Points and pixels

Apps and themes measure in points. [vid.zig](../vid-components/vid.zig) has `px`, which converts them where they are handed to LVGL, so everything after that is in real pixels. The scale is chosen once, from the sharpest connected screen. On an ordinary screen beside a Retina one, SDL2 scales the finished window down.

Fonts are opened at their real size. Montserrat is built in at both. Images in themes are enlarged.

## Ownership

Each window and `ui.dynamic` region has a scope holding an arena and a list of cleanups. Disposing a scope unsubscribes everything newest first, deletes the LVGL objects, then frees the memory. Nested regions are disposed with their parent.

Effects run oldest first so that a parent can remove a child before the child runs with data that no longer exists.

## Fixed limits

| Limit | Value |
| --- | --- |
| Signals read directly by one function | 16 |
| Open nested containers | 48 |
| Text value | 255 bytes |

Going over the first two stops the app with a message. Longer text is cut short, and a longer `ui.fmt` result becomes "Result too long".

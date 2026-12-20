# VID example apps

Sixteen small native apps built with [VID forms](../vid-components/forms.zig). Each view runs once. After that, signals update only the widgets that read them.

![The sixteen example windows](gallery.png)

| App | What it does | Integration | Build name |
| --- | --- | --- | --- |
| [My tasks](todo/README.md) | Add, complete, filter, page and delete tasks. Changes save automatically. | JSON file | `todo` |
| [Temperature](temperature/README.md) | Convert Celsius to Fahrenheit and Kelvin while you type. | None | `temperature` |
| [Split a bill](bill/README.md) | Work out each person’s share, including the tip. | None | `bill` |
| [Writing meter](words/README.md) | Count words and the characters left in a 140-character post. | None | `words` |
| [Color mixer](colors/README.md) | Mix red, green and blue and read the hex value. | None | `colors` |
| [Clean clipboard text](clipboard/README.md) | Collapse repeated spaces, tabs and line breaks in copied text. | SDL2 clipboard | `clipboard` |
| [Pocket note](notes/README.md) | Keep one short note in a plain text file. | Zig standard library | `notes` |
| [System snapshot](system/README.md) | Show the kernel, architecture, CPU count and installed memory. | macOS system calls | `system` |
| [Contact directory](contacts/README.md) | Save and look up email addresses by name. | SQLite | `contacts` |
| [Compression lab](compression/README.md) | Compare the size of some text before and after zlib compression. | zlib | `compression` |
| [HTTP preview](http/README.md) | Fetch a URL without freezing the window. | libcurl | `http` |
| [Stopwatch](stopwatch/README.md) | Time something to a tenth of a second. | None | `stopwatch` |
| [Coffee shop database](database/README.md) | Browse three tables in tabs, built from nested components. | SQLite | `database` |
| [Local Chat](chat/README.md) | Talk between copies of the app, with channels, menus and a settings window. | ZeroMQ | `chat` |
| [Theme gallery](themes/README.md) | Switch every element between seven looks, including one drawn by hand. | macOS fonts | `themes` |
| [Dashboard](shadcn/README.md) | Explore sales figures in the style of shadcn/ui, with animated charts, dialogs and dark mode. | Inter and Lucide fonts | `shadcn` |

## Build and run

You need Apple Silicon macOS, Xcode Command Line Tools, Python 3 for the HTTP test, and SDL2 with its static library and `sdl2-config` (`brew install sdl2`). Run from the project root:

```sh
./examples/build.sh          # build and test all 16
./examples/build.sh colors   # or just one
.build/examples/colors/app
```

Tests use hidden windows and temporary data directories. Set `VID_EXAMPLE_DIR` to keep an app's data somewhere else. Press Command-Q to quit. To see an app in another [theme](../docs/themes.md), set `VID_THEME` to `Dark`, `Terminal`, `Bloomberg`, `Windows 95` or `REBOL`. The dashboard has its own dark mode, and Local Chat and the gallery have their own theme setting instead.

## Write your own

Start with the [VID guide](../docs/README.md). It covers a first app, [layout](../docs/layout.md), [components](../docs/components.md), [themes](../docs/themes.md), [motion](../docs/motion.md), [collections](../docs/collections.md) and [testing](../docs/internals.md#testing-an-app).

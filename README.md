# VID

**Small, native applications for people and their agents.**

VID is a Zig toolkit for building lightweight desktop applications that are easy to create, share, update and collaborate through.

Inspired by REBOL's Visual Interface Dialect, VID explores what application development looks like when writing custom software becomes almost free.

> **Today** you can try [16 examples](examples/README.md) on Apple Silicon macOS, from a reactive color mixer to a local chat app. The sections below describe the project’s goals. See [VID experiments](#vid-experiments) for what runs now.

## Why VID?

The browser made software extraordinarily easy to distribute. Native applications have capabilities that remain difficult to reproduce in a browser. VID aims to bring these advantages together.

| What browsers do well | What browsers restrict |
| --- | --- |
| • Instant distribution through links<br>• Automatic updates<br>• Real-time collaboration<br>• Rich, interactive interfaces<br>• Sandboxed execution | • Unrestricted filesystem access<br>• Arbitrary network protocols<br>• Launching and supervising processes<br>• Persistent background operation<br>• Deep operating system integration |
| **What VID brings to native software** | **What VID enables beyond the browser** |
| • Simple publishing and automatic updates<br>• Shared rooms and peer-to-peer collaboration<br>• Reactive, declarative interfaces<br>• Automatic session restoration<br>• Compact, standalone executables | • Live views of local files and databases<br>• Direct interaction with devices and processes<br>• Persistent utilities and system notifications<br>• Shared state between humans and agents<br>• Collaborative applications without provisioning a server |

- **Cross-platform collaboration.** Build from a single codebase and distribute native applications for macOS and Windows. Everyone can join the same live sessions, share data and work together regardless of operating system.

## Built for agents

VID applications are ordinary Zig programs with a concise UI API, reactive signals, reusable components and a batteries-included standard library.

Agents can generate applications, inspect running interfaces, invoke named actions, test behavior and rebuild applications without losing the user's working context.

The planned CLI workflow looks like this.

```sh
vid new dashboard
vid dev
vid publish
```

## What would you build?

- A custom visualization of an Excel workbook that updates whenever the file changes.
- A collaborative whiteboard anyone on your team can join with a room ID.
- A lightweight alternative to Airtable using locally replicated SQLite databases.
- An RTS-style command center for managing autonomous agents.

## A shared workspace for humans and agents

VID lets you and your agents build persistent controls, visualizations and communication channels that live outside a conversation.

- **Control.** Adjust parameters, assign tasks, pause execution and approve decisions through purpose-built interfaces.
- **Visibility.** Watch progress, inspect intermediate results and monitor multiple agents in real time.
- **Shared context.** Agents can understand what you've selected, observe application state and respond to your interactions.
- **Communication.** Receive notifications, answer questions and route requests between people and agents.
- **Local intelligence.** Connect directly to on-device models, inference engines and local agent processes.
- **In-app inference.** Call local or remote LLMs directly from the application without a separate chat window.
- **Continuous adaptation.** Ask an agent to modify the interface itself as your workflow evolves.

### First-class MCP integration

VID applications can act as both MCP servers and clients.

- **Expose capabilities to agents.** Make application data, selections and named actions available to authorized agents through MCP.
- **Build interfaces for existing tools.** Consume MCP servers to create custom native dashboards, controls and workflows over existing services.

Humans and agents can operate on the same underlying data and invoke the same application logic through their respective interfaces.

Build the knobs, levers and instruments you need to work alongside your agents. Keep them running long after the conversation ends.

## Non-goals

VID deliberately leaves some of the advantages of browsers and hosted SaaS outside its scope.

- **Sandboxed execution.** VID applications are trusted native executables with ordinary operating system permissions.
- **Centralized administration.** No built-in enterprise identity management, organizational hierarchies or provisioning.
- **Fine-grained access control.** No universal system of roles, ACLs or server-enforced restrictions on shared data.
- **Centralized data ownership.** Participants may retain independent local copies of shared information.
- **A universal runtime.** Applications compile to standalone binaries without requiring a VID installation.
- **A mandatory cloud platform.** Hosting, synchronization and distribution services are optional.

VID is designed for individuals and small groups operating within a network of trust.

## Philosophy

VID targets trusted native software shared among individuals and small teams. It assumes you trust the applications you run.

The goal is simple. **Make software tailored to your particular needs as easy to create, distribute and maintain as possible.**

---

# VID experiments

These prototypes explore small native applications with a high-level UI API. The current library is VID. Read the [guide](docs/README.md), then try the [16 example apps](examples/README.md), including the latest [todo view](examples/todo/app.zig). See the [signal grid](vid-grid/app.zig) for update performance or the [shared counter view](vid-counter/app.zig) to compare two renderers with identical application code.

## Experiment index

Run commands from the project root on Apple Silicon macOS with Xcode Command Line Tools and a graphical session. The first build downloads pinned dependencies into `.build/`.

| Experiment | What it tests | Build | Launch |
| --- | --- | --- | --- |
| [Perry native package](main.ts) | Static [C bridge](vid/vid.c), Clay layout and Raylib pixel checks | `./test.sh` | `.build/app/render` |
| [Perry dynamic FFI](dyn.ts) | Direct system SQLite call | `./test.sh` | `.build/app/sqlite` |
| [1. Perry UI](counter.ts) | TypeScript with native AppKit widgets | `./test.sh` | `open .build/app/counter.app` |
| [2. Perry + Clay](raylib-counter/counter.ts) | TypeScript state and [C rendering](raylib-counter/native/counter.c) | `./test.sh` | `.build/raylib-counter/counter` |
| [3. Zig + Clay](zig-counter/main.zig) | Standalone Zig baseline with Raylib | `./zig-counter/build.sh` | `.build/zig-counter/counter` |
| [4. Option D + Clay](vid-counter/app.zig) | Framework-managed view with immediate-mode controls | `./vid-counter/build.sh` | `.build/vid-counter/counter` |
| [5. Zig + LVGL](lvgl-counter/main.zig) | Retained widgets and partial texture uploads | `./lvgl-counter/build.sh` | `.build/lvgl-counter/counter` |
| [6. Option D + LVGL](vid-lvgl-counter/README.md) | Counter 4's view with a retained backend | `./vid-lvgl-counter/build.sh` | `.build/vid-lvgl-counter/counter` |
| [Persistent todo app](vid-todo/README.md) | Bound input, keyed task rows, filters and atomic JSON saves | `./vid-todo/build.sh` | `.build/vid-todo/todo` |
| [Todo • Raylib + Clay](vid-todo-clay/vid.zig) | Immediate-mode controls and full-frame rendering | `./vid-todo-clay/build.sh` | `.build/vid-todo-clay/todo` |
| [Todo • LVGL + SDL2](vid-todo-lvgl/vid.zig) | Retained widgets and dirty-region texture updates | `./vid-todo-lvgl/build.sh` | `.build/vid-todo-lvgl/todo` |
| [Zig signals • both backends](reactive/README.md) | Lazy computed state and batched persistence | `./reactive/build.sh` | `.build/vid-todo-reactive-clay/todo` or `.build/vid-todo-reactive-lvgl/todo` |
| [LVGL widget subscriptions](reactive-lvgl/README.md) | Direct count and row updates on the retained backend | `./reactive-lvgl/build.sh` | `.build/vid-todo-subscribed-lvgl/todo` |
| [Signal grid • reusable components](vid-grid/README.md) | 20 inputs, 180 bound copies, full vs partial rendering | `./vid-grid/build.sh` | `.build/vid-grid/grid` |
| [VID example apps](examples/README.md) | 15 reactive apps with flexible layout, components, themes, menus and windows, using ZeroMQ, SQLite, libcurl, zlib, files and system APIs | `./examples/build.sh` | `.build/examples/<name>/app` |

### Example apps

Build one with `./examples/build.sh <name>` and launch `.build/examples/<name>/app`.

| App | What it does | Integration | Build name |
| --- | --- | --- | --- |
| [My tasks](examples/todo/README.md) | Add, complete, filter, page and delete tasks. Changes save automatically. | JSON file | `todo` |
| [Temperature](examples/temperature/README.md) | Convert Celsius to Fahrenheit and Kelvin while you type. | None | `temperature` |
| [Split a bill](examples/bill/README.md) | Work out each person’s share, including the tip. | None | `bill` |
| [Writing meter](examples/words/README.md) | Count words and the characters left in a 140-character post. | None | `words` |
| [Color mixer](examples/colors/README.md) | Mix red, green and blue and read the hex value. | None | `colors` |
| [Clean clipboard text](examples/clipboard/README.md) | Collapse repeated spaces, tabs and line breaks in copied text. | SDL2 clipboard | `clipboard` |
| [Pocket note](examples/notes/README.md) | Keep one short note in a plain text file. | Zig standard library | `notes` |
| [System snapshot](examples/system/README.md) | Show the kernel, architecture, CPU count and installed memory. | macOS system calls | `system` |
| [Contact directory](examples/contacts/README.md) | Save and look up email addresses by name. | SQLite | `contacts` |
| [Compression lab](examples/compression/README.md) | Compare the size of some text before and after zlib compression. | zlib | `compression` |
| [HTTP preview](examples/http/README.md) | Fetch a URL without freezing the window. | libcurl | `http` |
| [Stopwatch](examples/stopwatch/README.md) | Time something to a tenth of a second. | None | `stopwatch` |
| [Coffee shop database](examples/database/README.md) | Browse three tables in tabs, built from nested components. | SQLite | `database` |
| [Local Chat](examples/chat/README.md) | Talk between copies of the app, with channels, menus and a settings window. | ZeroMQ | `chat` |
| [Theme gallery](examples/themes/README.md) | Switch every element between seven looks, including one drawn by hand. | macOS fonts | `themes` |
| [Dashboard](examples/shadcn/README.md) | Explore sales figures in the style of shadcn/ui, with animated charts, dialogs and dark mode. | Inter and Lucide fonts | `shadcn` |

The [database viewer](examples/database/README.md) shows [rows, columns and grids](docs/layout.md) and [components](docs/components.md) working together. LVGL's flex and grid layouts do the positioning.

The [theme gallery](examples/themes/README.md) shows the same window as the default look, dark mode, a terminal, a Bloomberg Terminal, Windows 95, REBOL and a pencil sketch. See [how to write a theme](docs/themes.md).

[![The dashboard example in motion](examples/shadcn/dashboard.gif)](examples/shadcn/README.md)

The [dashboard](examples/shadcn/README.md) goes further, with its own design and [animation](docs/motion.md).

The todo app uses a [reactive collection](vid-components/collection.zig) for its task list, filtering, paging and saving. See [how to use one](docs/collections.md).

### Compare grid updates

Press F1 for full redraw, F2 for all bindings with partial redraw or F3 for direct subscriptions with partial redraw. Run `.build/vid-grid/grid --bench` for the [grid test and measurements](vid-grid/README.md). The [view](vid-grid/app.zig) uses the [component library](vid-components/vid.zig).

### Compare todo backends

Both compile the original [todo view](vid-todo/app.zig). Run `./todo-comparison/build.sh` and `./todo-comparison/compare.py`. The LVGL version requires SDL2 with `sdl2-config` and its static library. See the [method and results](todo-comparison/README.md).

For the [subscription comparison](reactive-lvgl/README.md), build `./reactive/build.sh lvgl` and `./reactive-lvgl/build.sh`, then run `./reactive/compare.py --subscriptions`. This measures full view calls, widget writes and timing against the reactive LVGL baseline.

### Compare counters

Build the listed counters first. Each script opens its own windows, samples idle resource use and closes them.

- `./compare.sh` compares counters 1–4.
- `./lvgl-counter/compare.sh` compares counters 1–5.
- `./vid-lvgl-counter/compare.sh` compares counters 4 and 6 to isolate the backend change.

### What each layer owns

Raylib supplies the window and OS input in counters 2–6, the original todo and the Clay todo. In the Clay versions, Clay computes layout and Raylib draws the resulting commands. In the LVGL versions, LVGL retains widgets, handles interactions and rasterizes changed regions. Raylib (SDL2 in the new retained todo) uploads those regions and presents the cached texture.

The todo app reruns the view on input and reconciles widgets by key. It tracks unsaved changes explicitly. The [signals experiment](reactive/README.md) adds automatic dependency tracking for derived values and persistence on both backends. Run `./reactive/build.sh` after building the baselines, then `./reactive/compare.py` to compare all four.

## Perry integration probes

`./test.sh` builds the two probes and counters 1–4. It uses Perry 0.5.1665, Raylib 6.2, Clay and Zig 0.14.1. No global Perry, Bun or npm install is needed.

- `main.ts` imports the local `vid` package. Perry links the C implementation in `vid/vid.c` with Raylib and system SQLite using `vid/package.json`. Clay lays out a red rectangle at 50% width on an 800 × 320 canvas. Raylib uses a hidden window and renders to a texture. The test checks red at x=399, black at x=400 and a reported width of 400.
- `dyn.ts` loads system SQLite directly through Perry's `bun:ffi` and prints its version number. The test expects SQLite 3 or newer.

Edit the sources here and rerun `./test.sh`. The script stages a disposable package under `.build/app` and refreshes its Perry lock entry for the locally built archive. Run `.build/app/render` or `.build/app/sqlite` separately after building. Removing `.build` clears the dependency cache and all generated files.

The render probe is a single-frame integration check. The interactive examples below are separate executables.

## Native widget comparison

The same script also builds [counter.ts](counter.ts) using [Perry UI](https://github.com/PerryTS/perry/blob/main/docs/src/ui/overview.md). Launch it with `open .build/app/counter.app`. Click Increment twice and Reset to check that the label goes from 0 to 2 and back to 0. This is a separate AppKit example with its own event loop. It does not use Clay or Raylib.

## Raylib + Clay counter

Run `./test.sh` to build the first four counters. Launch them in separate windows from the project root with:

```sh
open .build/app/counter.app
.build/raylib-counter/counter
```

For just the Raylib version, run `./raylib-counter/build.sh` after setup. The script runs a hidden test with synthetic pointer presses and releases at the centers of the Clay buttons and checks that TypeScript returns counts 0, 1, 2, 0. This exercises layout, hit testing and state updates without testing OS mouse delivery. In either window, click Increment twice, then Reset to reproduce the sequence.

The Perry UI version uses AppKit controls. The Raylib version keeps the count in TypeScript and implements the specific layout, drawing and pointer handling in C. Raylib waits for events between redraws. This loop is designed for a synchronous counter and does not integrate Perry timers or promises.

## Standalone Zig counter and comparison

Run `./zig-counter/build.sh` to build and test the Zig counter independently, then launch `.build/zig-counter/counter`. The script downloads Zig 0.14.1 and the shared graphics dependencies without installing Perry. Zig owns state, input, layout and the event loop. The C translation unit compiles upstream Clay and its Raylib renderer and exposes the text measurement hook. Apple Clang links the final executable.

Run `./test.sh` to build the first four counters, then `./compare.sh` to launch them together. Leave the windows idle. The script prints executable bytes, cumulative CPU time, resident memory in KiB and CPU percentage at 3, 8 and 13 seconds, then closes its own instances. RSS includes shared pages. These samples do not measure interactive performance or isolate runtime overhead from build and linker settings.

## Option D — framework-managed Zig

Run `./vid-counter/build.sh` and then `.build/vid-counter/counter`. This uses the same Zig toolchain, Clay renderer, font, window dimensions and event waiting as the standalone Zig example. No Perry dependency.

- [app.zig](vid-counter/app.zig) contains the entire application state and view.
- [vid.zig](vid-counter/vid.zig) manages the window, input, layout scopes, formatted text storage and drawing. The root layout fills the window. Nested rows and columns fit their contents.
- [main.zig](vid-counter/main.zig) connects the view to the runner and supplies the hidden test's click sequence. The test checks the first text command after each simulated release.

Button labels are IDs and must be unique in this prototype. Keep mutations inside button conditions. The runner calls the view again immediately after activation so labels declared before the button update before the window waits for another event. Text formatting uses an arena reused across layouts.

# Local Chat

An IRC-style chat between copies of the app on one Mac. It has channels, a list of people, menus and separate windows for settings.

```sh
./examples/build.sh chat
.build/examples/chat/app &
.build/examples/chat/app &
```

The first build also downloads and compiles ZeroMQ, which takes about a minute. Nothing is installed on your system.

**Try it:** The two copies find each other within a few seconds. Both start with your macOS username, so the later one adds `_`. Change it in **Local Chat > Settings** (Command-comma), where you can also pick a theme, join a channel with Command-J, and type `/help` for commands.

## How it works

| File | Responsibility |
| --- | --- |
| [app.zig](app.zig) | Menus and the main window |
| [dialogs.zig](dialogs.zig) | Settings and Join windows |
| [chat.zig](chat.zig) | Channels, people, messages and the rules between peers |
| [net.zig](net.zig) | ZeroMQ sockets and the receiving thread |

There is no server. Each copy publishes on the first free port from 47700 to 47715 and subscribes to the rest, so copies can start and stop in any order.

Every second, each copy announces its name and channels. The others work out who joined, left or changed name by comparing that with the last announcement. Someone who vanishes is dropped after five seconds.

A background thread waits for messages and calls `ui.wake()`, so the app sleeps while nothing is happening.

## Limits

- Up to 16 copies, on this Mac only. Messages aren't encrypted or signed, and any program on this Mac can read or send them.
- You only see messages sent while you are connected. History isn't saved.
- The newest 1,000 messages are kept.
- One line of printable ASCII, up to 255 characters.
- Copies share one settings file, in `~/Library/Application Support/VID Examples/Local Chat/`, and the last save wins. Set `VID_EXAMPLE_DIR` to give a copy its own.

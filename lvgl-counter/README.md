# Zig + LVGL + Raylib

From the project root on Apple Silicon macOS with Xcode Command Line Tools and a graphical login, run

```sh
./lvgl-counter/build.sh
.build/lvgl-counter/counter
```

The build uses Zig 0.14.1, Raylib 6.2 and LVGL 9.4.0. The shared dependency script also fetches Clay, which this binary does not link. The hidden test checks texture colors, an unchanged refresh, partial uploads and the label sequence 0 → 1 → 2 → 0 via synthetic LVGL pointer events.

LVGL owns the persistent labels and buttons. It software-renders dirty regions into a partial buffer. Zig converts those pixels to RGBA and updates a persistent Raylib texture. Raylib still presents the full texture when woken. Event waiting suits this static example. Timers and animation would need scheduled wakeups.

To sample all five counters, first build the other four with `./test.sh`, then run `./lvgl-counter/compare.sh`. The script opens five windows for 13 seconds, prints executable bytes and three process samples, then closes its instances. RSS is in KiB and includes shared pages. Idle measurements do not establish interactive throughput.

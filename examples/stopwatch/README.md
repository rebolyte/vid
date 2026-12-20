# Stopwatch

Time something to a tenth of a second.

Run from the project root:

```sh
./examples/build.sh stopwatch
.build/examples/stopwatch/app
```

**Try it:** Click Start, Pause, Start again, then Reset.

**How it works:** `tick` updates a signal and the clock label follows it. The app wakes every 50 ms only while running.

**Limits:** Time is not saved when you quit.

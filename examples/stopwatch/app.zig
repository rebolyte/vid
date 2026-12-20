const ui = @import("forms.zig");
pub const title = "Stopwatch";
var startTime: ?u64 = null;
var elapsed: u64 = 0;
var tenths = ui.rx.signal(u64, 0);
pub fn view() void {
    ui.derived("Time", clock);
    ui.buttons(.{ .Start = start, .Pause = pause, .Reset = reset });
}
fn start() void {
    if (startTime == null) startTime = ui.c.SDL_GetTicks64();
}
fn pause() void {
    if (startTime) |t| elapsed += ui.c.SDL_GetTicks64() - t;
    startTime = null;
    tenths.set(elapsed / 100);
}
fn reset() void {
    startTime = null;
    elapsed = 0;
    tenths.set(0);
}
pub fn tick() void {
    if (startTime) |t| tenths.set((elapsed + ui.c.SDL_GetTicks64() - t) / 100);
}
fn clock() ui.Text {
    const n = tenths.get();
    return ui.fmt("{d:0>2}:{d:0>2}.{d}", .{ n / 600, n / 10 % 60, n % 10 });
}
pub fn running() bool {
    return startTime != null;
}

const ui = @import("forms.zig");
pub fn run() !void {
    try ui.press("Start");
    ui.c.SDL_Delay(120);
    @import("app.zig").tick();
    try ui.press("Pause");
    if (ui.shows("00:00.0")) return error.TimerStopped;
    try ui.press("Reset");
    try ui.expect("00:00.0");
}

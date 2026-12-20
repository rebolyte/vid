const ui = @import("forms.zig");
pub fn run() !void {
    ui.click(0);
    ui.c.SDL_Delay(120);
    @import("app.zig").tick();
    ui.click(1);
    if (@import("vid.zig").valueAt(1)[6] == '0') return error.TimerStopped;
    ui.click(2);
    try ui.expect(1, "00:00.0");
}

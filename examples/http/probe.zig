const ui = @import("forms.zig");
const app = @import("app.zig");
pub fn run() !void {
    ui.set(&app.url, @import("std").posix.getenv("VID_TEST_URL") orelse return error.NoFixture);
    try ui.press("Fetch");
    try ui.press("Cancel");
    try ui.expect("Cancelled");
    try ui.press("Fetch");
    for (0..300) |_| {
        app.tick();
        if (!app.loading) break;
        ui.c.SDL_Delay(10);
    }
    try ui.expect("HTTP 200\nHello from VID");
}

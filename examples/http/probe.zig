const ui = @import("forms.zig");
const app = @import("app.zig");
pub fn run() !void {
    ui.set(&app.url, @import("std").posix.getenv("VID_TEST_URL") orelse return error.NoFixture);
    ui.click(0);
    ui.click(1);
    try ui.expect(2, "Cancelled");
    ui.click(0);
    for (0..300) |_| {
        app.tick();
        if (!app.loading) break;
        ui.c.SDL_Delay(10);
    }
    try ui.expect(2, "HTTP 200\nHello from VID");
}

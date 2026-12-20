const ui = @import("forms.zig");
pub fn run() !void {
    try ui.expect(1, "#2080C0");
    @import("app.zig").red.set(255);
    try ui.expect(1, "#FF80C0");
    if (ui.sliderValue(0) != 255) return error.SliderStale;
}

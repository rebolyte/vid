const ui = @import("vid.zig");

var count: usize = 0;

pub fn view() void {
    ui.column(.{ .gap = 16, .center = true });
    defer ui.end();

    ui.text("Count: {d}", .{count});

    ui.row(.{ .gap = 8 });
    defer ui.end();

    if (ui.button("Increment")) count += 1;
    if (ui.button("Reset")) count = 0;
}

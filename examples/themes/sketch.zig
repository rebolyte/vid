// A theme that paints its own shapes, over a paper texture.
const ui = @import("forms.zig");
const pencil = 0x3b3a3f;
const comic = ui.fonts.comic;

pub const theme = ui.Theme{
    .colors = .{
        .window = 0xfbf7ea,
        .surface = 0xfffdf5,
        .side = 0xfffdf5,
        .bar = 0xf3ecd6,
        .ink = pencil,
        .muted = 0x7d7a80,
        .accent = 0x2f6fb0,
        .soft = 0xf3ecd6,
        .line = 0xb5b0a5,
    },
    .window = .{ .image = .{ .data = @embedFile("paper.png") }, .font = comic, .size = 14 },
    .group = .{ .draw = card },
    .side = .{ .draw = card },
    .page = .{ .draw = card },
    .heading = .{ .font = ui.fonts.comic_bold, .size = 24 },
    .button = .{ .draw = button, .color = pencil, .height = 34 },
    .quiet = .{ .pad_x = 14 },
    .tab = .{ .checked = .{ .color = 0xffffff } },
    .option = .{ .draw = option, .checked = .{ .color = pencil } },
    .check = .{ .draw = box, .width = 26, .height = 26 },
    .mark = .{ .text_opacity = 0 },
    .input = .{ .draw = input, .height = 32, .background_opacity = 0, .border = .{ .width = 0 }, .focused = .{ .border = .{ .width = 0 } } },
    .slider = .{ .draw = slider, .height = 22 },
};

// Two overlapping strokes with different wobbles look drawn by hand.
fn stroke(d: *ui.Draw, x1: i32, y1: i32, x2: i32, y2: i32, color: ui.Color) void {
    d.line(x1, y1 + 1, x2, y2 - 1, color, 1);
    d.line(x1 + 1, y1 - 1, x2 - 2, y2 + 1, color, 1);
}
fn outline(d: *ui.Draw, color: ui.Color) void {
    const w = d.width - 3;
    const h = d.height - 3;
    stroke(d, 1, 2, w + 1, 2, color);
    stroke(d, 1, h, w, h, color);
    d.line(2, 0, 3, h + 2, color, 1);
    d.line(3, 2, 1, h, color, 1);
    d.line(w, 1, w - 1, h + 1, color, 1);
    d.line(w - 1, 0, w + 1, h, color, 1);
}
// Diagonal pencil shading.
fn shade(d: *ui.Draw, width: i32, color: ui.Color) void {
    const h = d.height - 8;
    var x: i32 = 5;
    while (x + h < width - 2) : (x += 5) d.line(x, d.height - 4, x + h, 4, color, 1);
}
fn card(d: *ui.Draw) void {
    d.fill(2, 2, d.width - 4, d.height - 4, ui.colors.surface);
    outline(d, pencil);
}
fn button(d: *ui.Draw) void {
    const solid = d.checked or d.pressed;
    d.fill(2, 2, d.width - 4, d.height - 4, if (solid) ui.colors.accent else ui.colors.surface);
    if (d.hovered and !solid) shade(d, d.width, 0xcfe0f0);
    outline(d, pencil);
}
fn option(d: *ui.Draw) void {
    if (d.checked) shade(d, d.width, 0xf2c14e) else if (d.hovered) shade(d, d.width, 0xe6e1d3);
}
fn box(d: *ui.Draw) void {
    d.fill(2, 2, d.width - 4, d.height - 4, ui.colors.surface);
    outline(d, pencil);
    if (!d.checked) return;
    d.line(6, 13, 11, 19, 0xc0392b, 3);
    d.line(11, 19, 22, 3, 0xc0392b, 3);
}
fn input(d: *ui.Draw) void {
    d.original(); // Keep the hint shown in an empty input.
    stroke(d, 1, d.height - 3, d.width - 2, d.height - 3, if (d.focused) ui.colors.accent else pencil);
}
fn slider(d: *ui.Draw) void {
    const middle = @divTrunc(d.height, 2);
    stroke(d, 0, middle, d.width, middle, pencil);
    const x: i32 = @intFromFloat(d.value * @as(f32, @floatFromInt(d.width - 20)));
    d.box(x, middle - 9, 18, 18, .{ .background = 0xf2c14e, .radius = 9, .border = .{ .width = 2, .color = pencil } });
}

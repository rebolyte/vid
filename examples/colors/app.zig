const ui = @import("forms.zig");
pub const title = "Color mixer";
pub var red = ui.rx.signal(u8, 32);
var green = ui.rx.signal(u8, 128);
var blue = ui.rx.signal(u8, 192);
pub fn view() void {
    ui.slider("Red", &red);
    ui.slider("Green", &green);
    ui.slider("Blue", &blue);
    ui.swatch(rgb);
    ui.derived("Hex", hex);
}
fn rgb() u32 {
    return @as(u32, red.get()) << 16 | @as(u32, green.get()) << 8 | blue.get();
}
fn hex() ui.Text {
    return ui.fmt("#{X:0>6}", .{rgb()});
}

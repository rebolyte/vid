const ui = @import("forms.zig");
pub const title = "Compression lab";
var sample = ui.state("abcabcabcabcabcabcabcabcabcabcabcabc");
extern fn compress2(dst: [*]u8, size: *c_ulong, src: [*]const u8, len: c_ulong, level: c_int) c_int;

pub fn view() void {
    ui.hint("Compare a short string with its zlib stream, including the header.");
    ui.field("Sample", &sample);
    ui.derived("Original", original);
    ui.derived("Compressed", compressed);
    ui.buttons(.{ .Repeating = repeat, .Sentence = sentence });
}
fn original() ui.Text {
    return ui.fmt("{d} bytes", .{ui.read(&sample).len});
}
fn compressed() ui.Text {
    const bytes = ui.read(&sample);
    var dst: [320]u8 = undefined;
    var size: c_ulong = dst.len;
    if (compress2(&dst, &size, bytes.ptr, bytes.len, 6) != 0) return ui.Text.from("Compression failed");
    return ui.fmt("{d} bytes", .{size});
}
fn repeat() void {
    ui.set(&sample, "a" ** 120);
}
fn sentence() void {
    ui.set(&sample, "The quick brown fox jumps over the lazy dog.");
}

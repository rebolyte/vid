const ui = @import("forms.zig");
pub const title = "System snapshot";
pub var report = ui.state("");
extern fn host_summary(out: [*]u8, capacity: usize) c_int;
pub fn view() void {
    ui.hint("Local hardware and kernel information.");
    ui.panel(&report);
    ui.buttons(.{ .Refresh = refresh });
    refresh();
}
fn refresh() void {
    var buf: [255]u8 = undefined;
    const n = host_summary(&buf, buf.len);
    if (n < 0 or n >= buf.len) return ui.message("Unable to read hardware information");
    ui.set(&report, buf[0..@intCast(n)]);
}

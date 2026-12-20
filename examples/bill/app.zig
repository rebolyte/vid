const std = @import("std");
const ui = @import("forms.zig");
pub const title = "Split a bill";
pub var bill = ui.state("80");
pub var tip = ui.state("20");
pub var people = ui.state("4");
pub fn view() void {
    ui.field("Bill ($)", &bill);
    ui.field("Tip (%)", &tip);
    ui.field("People", &people);
    ui.derived("Per person", share);
}
fn share() ui.Text {
    const amount = ui.number(&bill) orelse return ui.Text.from("Check the amount");
    const pct = ui.number(&tip) orelse return ui.Text.from("Check the tip");
    const n = std.fmt.parseInt(u16, ui.read(&people), 10) catch return ui.Text.from("Use a whole number");
    if (amount < 0 or pct < 0 or n == 0) return ui.Text.from("Check amounts and party size");
    return ui.fmt("${d:.2}", .{amount * (1 + pct / 100) / @as(f64, @floatFromInt(n))});
}

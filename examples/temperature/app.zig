const ui = @import("forms.zig");
pub const title = "Temperature";
pub var degrees = ui.state("20");

pub fn view() void {
    ui.hint("Edit Celsius to convert both readings.");
    ui.field("Celsius", &degrees);
    ui.derived("Fahrenheit", fahrenheit);
    ui.derived("Kelvin", kelvin);
}
fn fahrenheit() ui.Text {
    const c = ui.number(&degrees) orelse return ui.Text.from("Enter a number");
    return ui.fmt("{d:.2} F", .{c * 1.8 + 32});
}
fn kelvin() ui.Text {
    const c = ui.number(&degrees) orelse return ui.Text.from("Enter a number");
    if (c < -273.15) return ui.Text.from("Below absolute zero");
    return ui.fmt("{d:.2} K", .{c + 273.15});
}

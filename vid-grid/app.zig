const ui = @import("vid.zig");

var values = [_]ui.TextState{ui.textState("")} ** 20;

pub fn view() void {
    for (&values, 1..) |*value, number| {
        ui.row(number);
        ui.input(value);
        for (0..9) |_| ui.output(value);
        ui.button("Reset", ui.clear(value));
    }
}

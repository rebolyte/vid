const ui = @import("vid.zig");
const app = @import("app.zig");

export fn main() c_int {
    ui.run(app.view, &.{ "Increment", "Increment", "Reset" }) catch return 1;
    return 0;
}

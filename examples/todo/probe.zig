const ui = @import("forms.zig");
const list = @import("list.zig");
const db = @import("model.zig");
pub fn run() !void {
    if (db.tasks.items.len != 0) {
        try ui.expect(2, "All   /   0 left of 1   /   Page 1 of 1");
        if (!list.rows[0].peek().checked) return error.Restore;
        ui.click(4);
        try ui.expect(2, "All   /   0 left of 0   /   Page 1 of 1");
        for (0..7) |_| {
            ui.typeText("Task");
            ui.enter();
        }
        try ui.expect(2, "All   /   7 left of 7   /   Page 2 of 2");
        ui.click(6);
        try ui.expect(2, "All   /   6 left of 6   /   Page 1 of 1");
        return;
    }
    ui.typeText("Read");
    ui.enter();
    ui.typeText("Read");
    ui.click(0);
    ui.click(6);
    ui.click(5);
    ui.click(2);
    if (list.rows[0].peek().title.buf[0] != 0) return error.Filter;
    ui.click(3);
    try ui.expect(2, "Done   /   0 left of 1   /   Page 1 of 1");
}

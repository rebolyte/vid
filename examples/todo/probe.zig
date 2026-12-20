const ui = @import("forms.zig");
const app = @import("app.zig");
const add = 0;
const active = 2;
const done = 3;
const clear = 4;
const next = 18;
fn check(row: usize) usize {
    return 5 + row * 2;
}
fn delete(row: usize) usize {
    return 6 + row * 2;
}
fn id(row: usize) u64 {
    return app.visible.rows[row].peek().id;
}
pub fn run() !void {
    if (app.tasks.len() != 0) return reopened();
    ui.typeText("Read");
    ui.enter();
    ui.typeText("Read");
    ui.click(add);
    const second = id(1);
    ui.click(delete(0)); // Same title, so only the ID tells them apart.
    if (id(0) != second) return error.WrongRowDeleted;
    ui.click(check(0));
    ui.click(active);
    if (id(0) != 0) return error.Filter;
    ui.click(done);
    try ui.expect(2, "Done   /   0 left of 1   /   Page 1 of 1");
}
fn reopened() !void {
    try ui.expect(2, "All   /   0 left of 1   /   Page 1 of 1");
    if (!app.tasks.get(id(0)).?.done) return error.Restore;
    ui.click(clear);
    try ui.expect(2, "All   /   0 left of 0   /   Page 1 of 1");
    ui.click(active); // Adding returns to All and shows the new task.
    for (0..7) |_| {
        ui.typeText("Task");
        ui.enter();
    }
    try ui.expect(2, "All   /   7 left of 7   /   Page 2 of 2");
    ui.click(active);
    try ui.expect(2, "Active   /   7 left of 7   /   Page 1 of 2");
    ui.click(next);
    ui.click(delete(0));
    try ui.expect(2, "Active   /   6 left of 6   /   Page 1 of 1");
}

const ui = @import("forms.zig");
const app = @import("app.zig");
fn id(row: usize) u64 {
    return app.visible.rows[row].peek().id;
}
fn expect(summary: []const u8, page: []const u8) !void {
    try ui.expect(summary);
    try ui.expect(page);
}
pub fn run() !void {
    if (app.tasks.len() != 0) return reopened();
    ui.typeText("Read");
    ui.submit();
    ui.typeText("Read");
    try ui.press("Add");
    const second = id(1);
    try ui.press("Delete"); // Same title, so only the ID tells them apart.
    if (id(0) != second) return error.WrongRowDeleted;
    try ui.press(""); // The unchecked box.
    try ui.press("Active");
    if (id(0) != 0 or ui.shows("Read")) return error.Filter;
    try ui.press("Done");
    try expect("Done   /   0 left of 1", "Page 1 of 1");
    if (ui.shows("Retry save")) return error.RetryShown;
}
fn reopened() !void {
    try expect("All   /   0 left of 1", "Page 1 of 1");
    if (!app.tasks.get(id(0)).?.done) return error.Restore;
    try ui.press("Clear done");
    try expect("All   /   0 left of 0", "Page 1 of 1");
    try ui.press("Active"); // Adding returns to All and shows the new task.
    for (0..7) |_| {
        ui.typeText("Task");
        ui.submit();
    }
    try expect("All   /   7 left of 7", "Page 2 of 2");
    try ui.press("Active");
    try expect("Active   /   7 left of 7", "Page 1 of 2");
    try ui.press("Next");
    try ui.press("Delete");
    try expect("Active   /   6 left of 6", "Page 1 of 1");
}

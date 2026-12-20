const ui = @import("forms.zig");
const list = @import("list.zig");

pub const title = "My tasks";
pub const init = list.open;
pub const deinit = list.close;

pub fn view() void {
    ui.entry("  What needs doing?", "Add", list.add);
    ui.choices(&list.filter, list.select, "Clear done", list.clearDone);
    ui.result("Tasks", &list.summary);
    ui.checklist(&list.rows, list.toggle, list.remove);
    ui.buttons(.{ .Previous = list.previous, .Next = list.next });
    ui.retryOn(list.failed, list.retry);
}

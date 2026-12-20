// Only mounted rows have effects. The slot index is static, the task ID is not.
const app = @import("base.zig");
const ui = @import("vid.zig");
const rx = @import("signals.zig");
const tasks = @import("tasks.zig");

var mounted = false;
var countEffect = rx.Effect{ .callback = updateCount };
fn updateCount() void {
    ui.updateCount(app.remaining.get(), tasks.items().len);
}

fn Row(comptime slot: usize) type {
    return struct {
        var index: usize = undefined;
        var id: u64 = undefined;
        var done = rx.computed(bool, read);
        var binding = rx.Effect{ .callback = apply };

        fn read() bool {
            const task = tasks.items()[index];
            if (task.id != id) @panic("Stale row binding");
            return task.done;
        }
        fn apply() void {
            ui.updateDone(id, done.get());
        }
        fn attach(page: anytype) void {
            index = page.rows[slot];
            id = tasks.items()[index].id;
            // A page change can reassign a slot without a collection write.
            done = rx.computed(bool, read);
            binding.start();
        }
        fn matches(target: usize) bool {
            return binding.active and index == target;
        }
    };
}

pub fn mount() void {
    const page = app.visible.get();
    countEffect.start();
    inline for (0..app.per_page) |i| {
        if (i < page.len) Row(i).attach(page);
    }
    mounted = true;
}
pub fn dispose() void {
    countEffect.dispose();
    inline for (0..app.per_page) |i| Row(i).binding.dispose();
    mounted = false;
}

// The text area already updated its bound buffer. A checkbox can use its
// subscription while the unfiltered page keeps the same row identities.
pub fn dispatch() bool {
    if (!mounted or ui.submitting()) return false;
    if (!ui.hasClick()) return true;
    if (app.filter.peek() != .all or tasks.failed.peek()) return false;
    const page = app.visible.get();
    inline for (0..app.per_page) |i| {
        const row = Row(i);
        if (i < page.len and row.matches(page.rows[i]) and ui.clickedCheck(row.id)) {
            tasks.toggle(row.index);
            // If saving failed, let reconciliation add the retry control.
            return !tasks.failed.peek();
        }
    }
    return false;
}

// A write outside the pointer path must reach LVGL before another event.
pub fn testDirectChange(id: u64) !void {
    const before = ui.metrics.views;
    tasks.toggle(0);
    try ui.expectDone(id, true);
    try ui.expect(0, "count", "0 left  /  1 total");
    if (before != ui.metrics.views) return error.UnexpectedView;
}

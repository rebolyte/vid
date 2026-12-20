const std = @import("std");
const app = @import("app.zig");
const ui = @import("vid.zig");
const db = @import("model.zig");
export fn main() c_int {
    run() catch |err| {
        std.debug.print("VID Todo: {s}\n", .{@errorName(err)});
        return 1;
    };
    return 0;
}
fn run() !void {
    if (std.posix.getenv("VID_TODO_TEST") != null and std.posix.getenv("VID_TODO_DIR") == null) return error.TestDirectoryRequired;
    try db.open();
    defer db.close();
    if (@hasDecl(app, "init")) app.init();
    defer if (@hasDecl(app, "deinit")) app.deinit();
    try ui.run(app, scenario);
}
fn scenario(name: []const u8) !void {
    if (std.mem.eql(u8, name, "bench")) {
        try ui.expect(0, "count", "1000 left  /  1000 total");
        if (@hasDecl(ui, "metrics")) ui.metrics = .{};
        var typing = try std.time.Timer.start();
        for (0..24) |_| ui.typeText("a", false);
        std.debug.print("24 draft edits {d} us. ", .{typing.read() / 1000});
        if (@hasDecl(app, "scans")) {
            if (app.scans != 1 or app.writeCount() != 0) return error.UnexpectedDraftWork;
        }
        if (@hasDecl(ui, "metrics")) {
            const m = ui.metrics;
            std.debug.print("Draft views={d} visits={d} update_us={d}\n", .{ m.views, m.visits, @divTrunc(m.update_ns, 1000) });
            if (@hasDecl(app, "subscriptions") and m.views != 0) return error.DraftReconciled;
            ui.metrics = .{};
        }
        var times: [21]u64 = undefined;
        var present: [21]i128 = undefined;
        for (&times, &present) |*ns, *wait| {
            ui.present_ns = 0;
            var timer = try std.time.Timer.start();
            try ui.click(1, "check");
            ns.* = timer.read();
            wait.* = ui.present_ns;
            if (@hasDecl(ui, "expectDone")) try ui.expectDone(1, db.tasks.items[0].done);
        }
        try ui.expect(0, "count", "999 left  /  1000 total");
        if (@hasDecl(app, "scans")) {
            if (app.scans != 22 or app.writeCount() != 21) return error.UnexpectedToggleWork;
        }
        if (@hasDecl(ui, "metrics") and @hasDecl(app, "saveTime")) {
            const m = ui.metrics;
            std.debug.print("Toggles views={d} visits={d} writes={d} row_effects={d} count_effects={d} update_minus_save_us={d}\n", .{ m.views, m.visits, m.writes, m.row_effects, m.count_effects, @divTrunc(m.update_ns - app.saveTime(), 1000) });
            if (@hasDecl(app, "subscriptions") and (m.views != 0 or m.row_effects != 21 or m.count_effects != 21 or m.writes != 63)) return error.SubscriptionFanout;
        }
        std.mem.sort(u64, &times, {}, std.sort.asc(u64));
        std.mem.sort(i128, &present, {}, std.sort.asc(i128));
        std.debug.print("Presentation calls {d} us. ", .{@divTrunc(present[10], 1000)});
        std.debug.print("Toggle median {d} us, last release {d} pixels\n", .{ times[10] / 1000, ui.uploaded });
        return;
    } else if (std.mem.eql(u8, name, "create")) {
        ui.typeText("   ", true);
        try ui.expect(0, "count", "0 left  /  0 total");
        ui.typeText("Read notes", true);
        ui.typeText("Read notes", false);
        try ui.click(0, "Add");
        const second = try ui.widget(2, "task");
        try ui.click(1, "Delete");
        if (second != try ui.widget(2, "task")) return error.ReplacedRow;
        try ui.click(2, "check");
        try ui.expect(0, "count", "0 left  /  1 total");
        try ui.click(0, "Active");
        try ui.expect(0, "empty", "No matching tasks");
        try ui.click(0, "Done");
        try ui.expect(2, "task", "Read notes");
        if (@hasDecl(app, "subscriptions")) {
            try ui.click(2, "check");
            try ui.expect(0, "empty", "No matching tasks");
            try ui.click(0, "All");
            try ui.expectDone(2, false);
            try app.subscriptions.testDirectChange(2);
        }
    } else {
        try ui.expect(0, "count", "0 left  /  1 total");
        try ui.expect(2, "task", "Read notes");
        try ui.click(0, "Clear done");
        try ui.expect(0, "count", "0 left  /  0 total");
        for (0..7) |_| ui.typeText("Next task", true);
        try ui.expect(0, "page", "Page 2 of 2");
        try ui.click(0, "Previous");
        try ui.expect(0, "page", "Page 1 of 2");
        try ui.click(0, "Next");
        if (@hasDecl(app, "subscriptions")) {
            try ui.click(9, "check");
            try ui.expectDone(9, true);
        }
        try ui.click(9, "Delete");
        try ui.expect(0, "page", "Page 1 of 1");
    }
    std.debug.print("{s} passed\n", .{name});
}

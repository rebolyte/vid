// Runs one app: its setup, main window and event loop.
const std = @import("std");
const app = @import("app.zig");
const ui = @import("forms.zig");
const window = @import("window.zig");
const menus = @import("menu.zig");
const themes = @import("theme.zig");
const motion = @import("motion.zig");
const c = ui.c;

export fn main(argc: c_int, argv: [*][*:0]u8) c_int {
    window.testing = argc > 1 and std.mem.eql(u8, std.mem.span(argv[1]), "--test");
    run() catch |err| {
        std.debug.print("{s}: {s}\n", .{ app.title, @errorName(err) });
        return 1;
    };
    return 0;
}
// VID_THEME="Windows 95" tries any app in one of the built-in themes.
fn chosen() ?*const themes.Theme {
    const name = std.posix.getenv("VID_THEME") orelse return null;
    if (std.meta.stringToEnum(ui.themes.Name, name)) |found| return ui.themes.named(found);
    std.debug.print("No theme called {s}\n", .{name});
    return null;
}
fn build() void {
    if (@hasDecl(app, "menu")) app.menu();
    if (@hasDecl(app, "settings")) menus.settings(app.settings);
    menus.finish();
    app.view();
}
fn run() !void {
    if (window.testing and std.posix.getenv("VID_EXAMPLE_DIR") == null) return error.TestDirectoryRequired;
    try window.start(chosen() orelse if (@hasDecl(app, "theme")) &app.theme else &themes.default);
    defer window.stop();
    if (@hasDecl(app, "init")) try app.init();
    defer if (@hasDecl(app, "deinit")) app.deinit();
    var opts = window.Options{ .title = app.title, .bare = @hasDecl(app, "bare") and app.bare };
    if (@hasDecl(app, "minimum")) opts.minimum = app.minimum;
    if (@hasDecl(app, "size")) {
        opts.width = app.size.width;
        opts.height = app.size.height;
    }
    const main_view = try window.create(opts, "main", build);
    if (window.testing) return check(main_view);

    while (true) {
        const began = c.SDL_GetTicks();
        window.presentAll();
        const busy = @hasDecl(app, "running") and app.running();
        const spent: c_int = @intCast(@min(15, c.SDL_GetTicks() -% began));
        if (!window.run(if (motion.moving()) 16 - spent else if (busy) 50 else null)) return;
        if (@hasDecl(app, "tick")) app.tick();
    }
}
fn check(view: *window.View) !void {
    window.presentAll();
    try window.snapshot("VID_SNAPSHOT_START");
    try ui.checkFit();
    try @import("probe.zig").run();
    try window.snapshot("VID_SNAPSHOT_END");
    for ([_]i32{ if (@hasDecl(app, "minimum")) app.minimum else 460, 1000 }) |w| {
        c.SDL_SetWindowSize(view.window, w, view.height);
        _ = window.pump();
        if (view.width != w) return error.NotResized;
        try ui.checkFit();
    }
    try window.snapshot("VID_SNAPSHOT_WIDE");
    std.debug.print("{s} passed\n", .{app.title});
}

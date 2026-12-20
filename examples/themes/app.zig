// Every element, in any theme. Switching keeps what you have typed and chosen.
const ui = @import("forms.zig");
const sketch = @import("sketch.zig");
pub const title = "Theme gallery";
pub const size = .{ .width = 860, .height = 720 };
pub const minimum = 720;

const Choice = enum { Default, Dark, Terminal, @"Windows 95", @"REBOL 2", Sketch };
pub var choice = ui.signal(Choice, .Default);
fn themeOf(chosen: Choice) *const ui.Theme {
    return switch (chosen) {
        .Sketch => &sketch.theme,
        inline else => |built_in| ui.themes.named(@field(ui.themes.Name, @tagName(built_in))),
    };
}
fn follow() void {
    ui.useTheme(themeOf(choice.get()));
}

pub fn view() void {
    ui.react(follow);
    ui.pick(&choice);
    {
        ui.row(.{ .place = .start, .gap = 14 });
        defer ui.end();
        {
            ui.column(.{ .grow = 3 });
            defer ui.end();
            form();
            buttons();
        }
        ui.column(.{ .grow = 2 });
        defer ui.end();
        list();
        log();
    }
    ui.hint("Parts of a window can have their own theme:");
    ui.grid(3, .{ .gap = 14 });
    defer ui.end();
    sample("Terminal", .Terminal);
    sample("REBOL 2", .@"REBOL 2");
    sample("Sketch", .Sketch);
}

var name = ui.state("Ada Lovelace");
var volume = ui.signal(u8, 96);
var loud = ui.signal(bool, true);
fn form() void {
    ui.group("Form", .{});
    defer ui.end();
    ui.field("Name", &name);
    ui.slider("Volume", &volume);
    ui.derived("Level", level);
    ui.check("Sound on", &loud);
    ui.entry("Add a note", "Add", add);
}
fn level() ui.Text {
    if (!loud.get()) return ui.Text.from("Muted");
    return ui.fmt("{d}%", .{@as(u32, volume.get()) * 100 / 255});
}
var notes = ui.state("Nothing added yet.");
fn add(note: []const u8) !void {
    if (note.len == 0) return error.WriteANoteFirst;
    ui.set(&notes, note);
}

// A style of the app's own. Its colors come from whichever theme is in use.
const pill = ui.style(.button, .{
    .radius = 100,
    .background = ui.colors.surface,
    .color = ui.colors.ink,
    .border = .{ .width = 2, .color = ui.colors.accent },
    .bevel = .{ .width = 0 },
    .text_shadow = .{ .x = 0, .y = 0 },
});
fn buttons() void {
    ui.group("Buttons", .{});
    defer ui.end();
    ui.buttons(.{ .Save = saved, .Cancel = cancelled });
    ui.row(.{ .wrap = true });
    defer ui.end();
    ui.danger("Delete", deleted);
    ui.quiet("Details", nothing);
    ui.styled(&pill);
    ui.button("Own style", nothing);
}
fn saved() void {
    ui.message("Saved.");
}
fn cancelled() void {
    ui.message("Cancelled.");
}
fn deleted() error{NothingToDelete}!void {
    return error.NothingToDelete;
}
fn nothing() void {}

const Room = enum { Kitchen, Library, Garden };
var room = ui.signal(Room, .Library);
fn list() void {
    ui.column(.{ .style = .side, .gap = 2 });
    defer ui.end();
    ui.hint("List");
    inline for (@typeInfo(Room).@"enum".fields) |f| ui.add(Entry{ .room = @enumFromInt(f.value) });
}
const Entry = struct {
    room: Room,
    pub fn view(self: *Entry) void {
        ui.option(@tagName(self.room), ui.bind(self, chosen), ui.bind(self, open));
    }
    fn chosen(self: *Entry) bool {
        return room.get() == self.room;
    }
    fn open(self: *Entry) void {
        room.set(self.room);
    }
};
fn log() void {
    ui.column(.{ .style = .page, .height = 170, .scroll = true });
    defer ui.end();
    ui.text(&notes);
    for (0..6) |i| {
        ui.color(ui.tint(i));
        ui.text(([_][]const u8{ "Ada", "Grace", "Alan", "Edsger", "Barbara", "Carl" })[i]);
    }
}

fn sample(caption: []const u8, comptime which: Choice) void {
    ui.themed(themeOf(which), .{ .pad = 14 });
    defer ui.end();
    ui.heading(caption);
    ui.input(&name);
    ui.button("Press me", nothing);
}

const ui = @import("forms.zig");
const std = @import("std");
pub const title = "Contact directory";
var name = ui.state("");
var email = ui.state("");
extern fn directory_open(path: [*:0]const u8) c_int;
extern fn directory_close() void;
extern fn directory_save(person: [*:0]const u8, address: [*:0]const u8) c_int;
extern fn directory_find(person: [*:0]const u8, out: [*]u8, capacity: usize) c_int;
pub fn init() !void {
    const path = try ui.dataPath("contacts.sqlite");
    defer std.heap.c_allocator.free(path);
    if (directory_open(path) == 0) return error.DatabaseOpen;
}
pub fn deinit() void {
    directory_close();
}
pub fn view() void {
    ui.hint("Find by name. Saving the same name replaces its email.");
    ui.field("Name", &name);
    ui.field("Email", &email);
    ui.buttons(.{ .Find = find, .Save = save });
}
fn save() !void {
    if (ui.read(&name).len == 0 or ui.read(&email).len == 0) return error.EnterNameAndEmail;
    if (directory_save(ui.cString(&name), ui.cString(&email)) == 0) return error.SaveFailed;
    ui.message("Saved");
}
fn find() !void {
    var out: [256]u8 = undefined;
    const n = directory_find(ui.cString(&name), &out, out.len);
    if (n < 0 or n >= out.len) return error.LookupFailed;
    ui.set(&email, out[0..@intCast(n)]);
    ui.message(if (n == 0) "No match" else "Found");
}

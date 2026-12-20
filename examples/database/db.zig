// Just enough of SQLite's C API, declared directly in Zig.
const std = @import("std");
const Handle = opaque {};
const Statement = opaque {};
extern fn sqlite3_open(path: [*:0]const u8, db: *?*Handle) c_int;
extern fn sqlite3_close(db: ?*Handle) c_int;
extern fn sqlite3_errmsg(db: ?*Handle) [*:0]const u8;
extern fn sqlite3_exec(db: ?*Handle, sql: [*:0]const u8, row: ?*const anyopaque, context: ?*anyopaque, message: ?*?[*:0]u8) c_int;
extern fn sqlite3_prepare_v2(db: ?*Handle, sql: [*]const u8, len: c_int, out: *?*Statement, tail: ?*?[*]const u8) c_int;
extern fn sqlite3_finalize(s: ?*Statement) c_int;
extern fn sqlite3_step(s: ?*Statement) c_int;
extern fn sqlite3_column_count(s: ?*Statement) c_int;
extern fn sqlite3_column_name(s: ?*Statement, i: c_int) ?[*:0]const u8;
extern fn sqlite3_column_text(s: ?*Statement, i: c_int) ?[*:0]const u8;
const ok = 0;
const has_row = 100;
const done = 101;

var db: ?*Handle = null;

pub fn open() !void {
    errdefer close();
    if (sqlite3_open(":memory:", &db) != ok) return failed();
    if (sqlite3_exec(db, @embedFile("sample.sql"), null, null, null) != ok) return failed();
}
pub fn close() void {
    _ = sqlite3_close(db);
    db = null;
}
fn failed() error{Database} {
    std.debug.print("SQLite: {s}\n", .{sqlite3_errmsg(db)});
    return error.Database;
}

pub fn count(table: []const u8) !usize {
    var query = try select("SELECT count(*) FROM \"{s}\"", .{table});
    defer query.close();
    if (!try query.next()) return error.Database;
    return std.fmt.parseInt(usize, query.text(0), 10);
}
// Sort by a column number, then rowid so equal values never move between pages.
pub fn page(table: []const u8, sort: usize, number: usize, size: usize) !Query {
    return select("SELECT * FROM \"{s}\" ORDER BY {d}, rowid LIMIT {d} OFFSET {d}", .{ table, sort + 1, size, number * size });
}
// Arguments are table names written in app.zig, never user input.
fn select(comptime sql: []const u8, args: anytype) !Query {
    var buf: [256]u8 = undefined;
    const text = try std.fmt.bufPrint(&buf, sql, args);
    var query = Query{ .statement = null };
    if (sqlite3_prepare_v2(db, text.ptr, @intCast(text.len), &query.statement, null) != ok) return failed();
    return query;
}

// Text stays valid until the next call to next() or close().
pub const Query = struct {
    statement: ?*Statement,

    pub fn next(self: *Query) !bool {
        return switch (sqlite3_step(self.statement)) {
            has_row => true,
            done => false,
            else => failed(),
        };
    }
    pub fn columns(self: *Query) usize {
        return @intCast(sqlite3_column_count(self.statement));
    }
    pub fn name(self: *Query, i: usize) []const u8 {
        return std.mem.span(sqlite3_column_name(self.statement, @intCast(i)) orelse "?");
    }
    pub fn text(self: *Query, i: usize) []const u8 {
        return std.mem.span(sqlite3_column_text(self.statement, @intCast(i)) orelse "NULL");
    }
    pub fn close(self: *Query) void {
        _ = sqlite3_finalize(self.statement);
    }
};

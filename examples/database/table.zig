const ui = @import("forms.zig");
const db = @import("db.zig");
const page_size = 10;

// Browse one table. Each instance keeps its own page and sort order.
pub const Table = struct {
    name: []const u8,
    page: ui.Signal(usize) = ui.signal(usize, 0),
    pages: ui.Signal(usize) = ui.signal(usize, 1),
    sort: ui.Signal(usize) = ui.signal(usize, 0),

    pub fn view(self: *Table) !void {
        const count = try db.count(self.name);
        self.pages.set(@max(1, (count + page_size - 1) / page_size));
        {
            ui.column(.{ .grow = 1, .scroll = true });
            defer ui.end();
            ui.dynamic(ui.bind(self, rows));
        }
        ui.add(ui.Pager{ .page = &self.page, .pages = &self.pages });
    }

    // Runs again when the page or sort order changes.
    fn rows(self: *Table) !void {
        var query = try db.page(self.name, self.sort.get(), self.page.get(), page_size);
        defer query.close();

        ui.column(.{ .gap = 4 });
        defer ui.end();
        {
            ui.row(.{ .gap = 4 });
            defer ui.end();
            for (0..query.columns()) |i| {
                ui.grow(1);
                ui.add(Heading{ .table = self, .column = i, .name = ui.dupe(query.name(i)) });
            }
        }
        while (try query.next()) {
            ui.row(.{ .gap = 4, .pad = 7, .background = 0xffffff });
            defer ui.end();
            for (0..query.columns()) |i| {
                ui.grow(1);
                ui.text(query.text(i));
            }
        }
    }
};

// A column title that sorts its table.
const Heading = struct {
    table: *Table,
    column: usize,
    name: []const u8,

    pub fn view(self: *Heading) void {
        const sorted = self.table.sort.peek() == self.column;
        ui.quiet(if (sorted) ui.fmt("{s} (sorted)", .{self.name}).slice() else self.name, ui.bind(self, sort));
    }
    fn sort(self: *Heading) void {
        self.table.sort.set(self.column);
        self.table.page.set(0);
    }
};

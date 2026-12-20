// The app's extra windows. Each is an ordinary component.
const ui = @import("forms.zig");
const chat = @import("chat.zig");

pub fn openSettings() !void {
    try ui.openWindow(.{ .title = "Settings", .width = 700, .minimum = 700 }, Settings{
        .nick = chat.nick.peek(),
        .times = chat.show_times.peek(),
        .people = chat.show_nicks.peek(),
        .theme = ui.signal(ui.themes.Name, chat.theme.peek()),
    });
}
// Edits are drafts until Save, so Cancel has nothing to undo.
const Settings = struct {
    nick: ui.Text,
    times: bool,
    people: bool,
    theme: ui.Signal(ui.themes.Name),
    name: ui.State = ui.state(""),
    show_times: ui.Signal(bool) = ui.signal(bool, false),
    show_people: ui.Signal(bool) = ui.signal(bool, false),

    pub fn view(self: *Settings) void {
        self.name.set(self.nick);
        self.show_times.set(self.times);
        self.show_people.set(self.people);
        ui.field("Username", &self.name);
        ui.check("Show timestamps", &self.show_times);
        ui.check("Show the list of people", &self.show_people);
        ui.hint("Theme");
        ui.pick(&self.theme);
        ui.buttons(.{ .Save = ui.bind(self, save), .Cancel = ui.closeWindow });
    }
    fn save(self: *Settings) !void {
        try chat.rename(ui.read(&self.name));
        chat.show_times.set(self.show_times.peek());
        chat.show_nicks.set(self.show_people.peek());
        chat.theme.set(self.theme.peek());
        try chat.save();
        ui.closeWindow();
    }
};

pub fn openJoin() !void {
    try ui.openWindow(.{ .title = "Join a channel", .width = 420 }, Join{});
}
const Join = struct {
    pub fn view(_: *Join) void {
        ui.hint("If nobody is in the channel, you will be the first.");
        ui.entry("  channel-name", "Join", join);
    }
    fn join(name: []const u8) !void {
        try chat.join(name);
        ui.closeWindow();
    }
};

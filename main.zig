const std = @import("std");
const vaxis = @import("vaxis");
const vxfw = vaxis.vxfw;
const zeit = @import("zeit");

const Model = struct {
    current_time: zeit.Time,

    pub fn widget(self: *Model) vxfw.Widget {
        return .{
            .userdata = self,
            .eventHandler = Model.eventHandler,
            .drawFn = Model.drawFn,
        };
    }

    fn eventHandler(ptr: *anyopaque, ctx: *vxfw.EventContext, event: vxfw.Event) anyerror!void {
        const self: *Model = @ptrCast(@alignCast(ptr));
        switch (event) {
            .init => return ctx.requestFocus(self.widget()),
            .key_press => |key| {
                if (key.matches('c', .{ .ctrl = true })) {
                    ctx.quit = true;
                    return;
                }
            },
            else => {},
        }
    }

    fn drawFn(ptr: *anyopaque, ctx: vxfw.DrawContext) std.mem.Allocator.Error!vxfw.Surface {
        const self: *Model = @ptrCast(@alignCast(ptr));

        const max_size = ctx.max.size();

        const date_text = try std.fmt.allocPrint(ctx.arena, "{d} {s} {d}", .{ self.current_time.day, @tagName(self.current_time.month), self.current_time.year });
        const text: vxfw.Text = .{ .text = date_text };

        const text_child: vxfw.SubSurface = .{
            .origin = .{ .row = 0, .col = 0 },
            .surface = try text.draw(ctx),
        };

        const children = try ctx.arena.alloc(vxfw.SubSurface, 1);
        children[0] = text_child;

        return .{
            .size = max_size,
            .widget = self.widget(),
            .buffer = &.{},
            .children = children,
        };
    }
};

pub fn main() !void {
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.fs.File.stdout().writer(&stdout_buffer);
    var stdout = &stdout_writer.interface;
    defer {
        stdout.flush() catch @panic("Failed to flush!");
    }

    var dba = std.heap.DebugAllocator(.{}).init;
    const allocator = dba.allocator();
    defer {
        if (dba.deinit() == .leak) {
            stdout.print("Leaked!", .{}) catch @panic("Failed to print!");
        }
    }

    var app = try vxfw.App.init(allocator);
    defer app.deinit();

    const model = try allocator.create(Model);
    defer allocator.destroy(model);

    const timezone = try zeit.loadTimeZone(allocator, .@"America/Chicago", null);
    defer timezone.deinit();

    const current_time = try zeit.instant(.{ .timezone = &timezone });
    model.* = .{
        .current_time = current_time.time(),
    };

    try app.run(model.widget(), .{});
}

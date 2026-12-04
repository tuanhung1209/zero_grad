const std = @import("std");
const Graph = @import("value.zig").Graph;
const Value = @import("value.zig").Graph.Value;

pub fn main(init: std.process.Init) anyerror!void {
    const gpa = init.gpa;

    var g: Graph = .{};
    g.init(gpa);
    defer g.deinit();

    const a: *Value = g.val(2.0);
    const b: *Value = g.val(-3.0);
    const c: *Value = g.val(10.0);

    const res: *Value = a.add(b.mul(c));
    const res1: *Value = a.mul(b);
    std.debug.print("{d}\n", .{res.data});
    std.debug.print("{d}\n", .{res1.data});

    // TODO : add a format to print out only data and children like
    std.debug.print("{any}\n", .{a._prev});
    std.debug.print("{any}\n", .{b._prev});
    std.debug.print("{any}\n", .{c._prev});
    std.debug.print("{any}\n", .{res._prev});
    std.debug.print("{any}\n", .{res1._prev});
    std.debug.print("{any}\n", .{b.mul(c)._prev});
}

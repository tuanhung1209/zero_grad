const std = @import("std");
const Graph = @import("value.zig").Graph;
const Value = @import("value.zig").Graph.Value;
const draw_dot = @import("draw_dot.zig").draw_dot;

pub fn main(init: std.process.Init) anyerror!void {
    //const io = init.io;
    const gpa = init.gpa;

    var g: Graph = .{};
    g.init(gpa);
    defer g.deinit();

    const a: *Value = g.val(2.0);
    const b: *Value = g.val(-3.0);
    const c: *Value = g.val(10.0);

    const res: *Value = a.add(b.mul(c));
    const res1: *Value = a.mul(b);
    std.debug.print("a: {f}\n", .{a});
    std.debug.print("b*c: {f}\n", .{b.mul(c)});
    std.debug.print("res: {f}\n", .{res});
    std.debug.print("res1: {f}\n", .{res1});

    draw_dot(res);
}

const std = @import("std");
const Graph = @import("value.zig").Graph;
const Value = @import("value.zig").Graph.Value;
const draw_dot = @import("draw_dot.zig").draw_dot;

const ex1 = @import("example/ex1.zig").ex1;
const ex2 = @import("example/ex2.zig").ex2;

pub fn main(init: std.process.Init) anyerror!void {
    //const io = init.io;
    const gpa = init.gpa;

    var g: Graph = .{};
    g.init(gpa);
    defer g.deinit();

    // TODO : maybe provide example like andjei to both learn and show
    ex2(gpa);
}

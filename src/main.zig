const std = @import("std");
const Graph = @import("value.zig").Graph;
const Value = @import("value.zig").Graph.Value;
const draw_dot = @import("draw_dot.zig").draw_dot;

const ex1 = @import("example/ex1.zig").ex1;
const ex2 = @import("example/ex2.zig").ex2;
const ex3 = @import("example/ex3.zig").ex3;

pub fn main(init: std.process.Init) anyerror!void {
    //const io = init.io;
    const gpa = init.gpa;

    var g: Graph = .{};
    g.init(gpa);
    defer g.deinit();

    ex3(gpa);
}

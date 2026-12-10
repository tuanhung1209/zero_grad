const std = @import("std");
const helper = @import("helper.zig");

const Graph = @import("value.zig").Graph;
const Value = @import("value.zig").Graph.Value;
const Neuron = @import("neuron.zig").Neuron;
const draw_dot = @import("draw_dot.zig").draw_dot;

const ex1 = @import("example/ex1.zig").ex1;
const ex2 = @import("example/ex2.zig").ex2;
const ex3 = @import("example/ex3.zig").ex3;

pub fn main(init: std.process.Init) anyerror!void {
    //const io = init.io;
    const gpa = init.gpa;

    const io = init.io;
    helper.randomInit(io);

    var g: Graph = .{};
    g.init(gpa);
    defer g.deinit();

    var n: Neuron = Neuron.init(&g, 2) catch @panic("can not create neuron");
    // TODO : add a arraly init for graph
    const v_arr: [2]*Value = [2]*Value{ g.val(2.0), g.val(3.0) };
    const temp: *Value = n.call(&v_arr);
    std.debug.print("{f}", .{temp});

    draw_dot(temp);
    //ex3(gpa);
}

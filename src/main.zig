const std = @import("std");
const helper = @import("helper.zig");

const Graph = @import("value.zig").Graph;
const Value = @import("value.zig").Graph.Value;
const Neuron = @import("neuron.zig").Neuron;
const Layer = @import("neuron.zig").Layer;
const MLP = @import("neuron.zig").MLP;
const draw_dot = @import("draw_dot.zig").draw_dot;

const ex1 = @import("example/ex1.zig").ex1;
const ex2 = @import("example/ex2.zig").ex2;
const ex3 = @import("example/ex3.zig").ex3;
const ex4 = @import("example/ex4/ex4.zig").ex4;

pub fn main(init: std.process.Init) anyerror!void {
    //const io = init.io;
    const gpa = init.gpa;

    const io = init.io;
    helper.randomInit(io);

    var g: Graph = .{};
    g.init(gpa);
    defer g.deinit();

    ex4(gpa, io);
}

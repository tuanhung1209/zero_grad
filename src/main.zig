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

pub fn main(init: std.process.Init) anyerror!void {
    //const io = init.io;
    const gpa = init.gpa;

    const io = init.io;
    helper.randomInit(io);

    var g: Graph = .{};
    g.init(gpa);
    defer g.deinit();

    // TODO : add a arraly init for graph
    var Mlp: MLP = MLP.init(&g, 3, &.{ 4, 4, 1 }) catch @panic("can not mlp");
    const v_arr: [3]*Value = [3]*Value{ g.val(2.0), g.val(3.0), g.val(-1.0) };

    const outputs: []const *Value = Mlp.call(&g, &v_arr);

    // NOTE : temp
    for (outputs) |temp| {
        std.debug.print("{f}\n", .{temp});
    }

    //draw_dot(temp);
    //ex3(gpa);
}

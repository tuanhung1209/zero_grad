const std = @import("std");
const Graph = @import("../value.zig").Graph;
const Value = @import("../value.zig").Graph.Value;
const draw_dot = @import("../draw_dot.zig").draw_dot;

/// This example is a single neuron work
pub fn ex2(gpa: std.mem.Allocator) void {
    var g: Graph = .{};
    g.init(gpa);
    defer g.deinit();

    // input x1, x2
    const x1: *Value = g.val(2.0).named("x1");
    const x2: *Value = g.val(0.0).named("x2");
    // weight w1, w2
    const w1: *Value = g.val(-3.0).named("w1");
    const w2: *Value = g.val(1.0).named("w2");
    // bias of the neuron b
    const b: *Value = g.val(6.7).named("b");
    // output x1*w1 + x2*w2 + b
    const x1w1: *Value = (x1.mul(w1)).named("x1*w1");
    const x2w2: *Value = (x2.mul(w2)).named("x2*w2");
    const x1w1x2w2: *Value = (x1w1.add(x2w2)).named("x1w1 + x2w2");
    const n: *Value = (x1w1x2w2.add(b)).named("n");

    // activation function down here refrence : 3b1b nn
    // base case
    n.grad = 1.0;
    //

    draw_dot(n);
}

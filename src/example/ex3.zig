const std = @import("std");
const Graph = @import("../value.zig").Graph;
const Value = @import("../value.zig").Graph.Value;
const draw_dot = @import("../draw_dot.zig").draw_dot;

/// This example is second example with tanh break up
pub fn ex3(gpa: std.mem.Allocator) void {
    var g: Graph = .{};
    g.init(gpa);
    defer g.deinit();

    // input x1, x2
    const x1: *Value = g.val(2.0).named("x1");
    const x2: *Value = g.val(0.0).named("x2");
    // weight w1, w2
    const w1: *Value = g.val(-3.0).named("w1");
    const w2: *Value = g.val(1.0).named("w2");
    // bias of the neuron b (6.88 for easy number backpropagate)
    const b: *Value = g.val(6.8813753870195432).named("b");
    // output x1*w1 + x2*w2 + b
    const x1w1: *Value = (x1.mul(w1)).named("x1*w1");
    const x2w2: *Value = (x2.mul(w2)).named("x2*w2");
    const x1w1x2w2: *Value = (x1w1.add(x2w2)).named("x1w1 + x2w2");
    const n: *Value = (x1w1x2w2.add(b)).named("n");
    // activation function down here refrence : 3b1b nn
    // ---
    const e: *Value = ((n.mul(2)).exp()).named("e");
    const o: *Value = ((e.sub(1)).div(e.add(1))).named("o");

    // ---

    //{
    //    o.grad = 1.0;
    //    // use derivitive of tanh which is 1 - tanhx ^ 2
    //    n.grad = 0.5;
    //    // + distributor
    //    x1w1.grad = 0.5;
    //    x2w2.grad = 0.5;
    //    // chain rule with * swap backward
    //    x1.grad = x1w1.grad * w1.data;
    //    w1.grad = x1w1.grad * x1.data;
    //    // same with x2w2
    //    x2.grad = x2w2.grad * w2.data;
    //    w2.grad = x2w2.grad * x2.data;
    //}

    // base case
    o.grad = 1.0;
    // finaally the power of code
    //o.backward();
    //n.backward();
    //b.backward();
    //x1w1x2w2.backward();
    //x1w1.backward();
    //x2w2.backward();

    g.buildGraphTest(o);
    o.backward(&g);
    draw_dot(o);
}

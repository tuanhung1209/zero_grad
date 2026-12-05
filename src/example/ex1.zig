const std = @import("std");
const Graph = @import("../value.zig").Graph;
const Value = @import("../value.zig").Graph.Value;
const draw_dot = @import("../draw_dot.zig").draw_dot;

/// This example is dry run of backpropagation
/// and how the math of chain rule and derivitive work with L
pub fn ex1(gpa: std.mem.Allocator) void {
    var g: Graph = .{};
    g.init(gpa);
    defer g.deinit();

    // basically, optimise L, L changed depend on local node which make it
    // and node which make L make of other node
    // change local node via chain rule to back propagate down until input
    const h: f64 = 0.0001;
    _ = h;

    var a: *Value = g.val(2.0).named("a");
    var b: *Value = g.val(-3.0).named("b");
    var c: *Value = g.val(10.0).named("c");
    var e: *Value = (a.mul(b)).named("e");
    var d: *Value = (e.add(c)).named("d");
    var f: *Value = g.val(-2.0).named("f");
    var l: *Value = (d.mul(f)).named("L");

    // this is use for manual derive grad
    //var a1: *Value = g.val(2.0).named("a1");
    //var b1: *Value = g.val(-3.0).named("b1");
    //var c1: *Value = g.val(10.0).named("c1");
    //var e1: *Value = (a1.mul(b1)).named("e1");
    //var d1: *Value = (e1.add(c1)).named("d1");
    //var f1: *Value = g.val(-2.0).named("f1");
    //var l1: *Value = (d1.mul(f1)).named("L1");

    // Rambling start here
    //
    // grad is how effectively it effect L
    // L grad will equal 1 because L + h will make L increase by h
    // => propotional
    l.grad = 1.0;
    //std.debug.print("grad l : {d}", .{((l1.data + h - l.data) / h)});
    // kept dry run , termilogy is gradient check
    // continue by * which is swap the grad of two node (math) with thier value i wonder
    // how it work with larger node ? anwyay =>
    d.grad = -2.0;
    f.grad = 4.0;
    // + which make the two node grad/local grad = 1.0 (math) then use the chain rule to
    // calculate the grad of the one above it of c, e which is d
    // =>
    c.grad = 1.0 * d.grad;
    e.grad = 1.0 * d.grad;
    // same with the 2 last node local gradient swap two node with their value use the
    // chain rule to multiply with the one above it
    a.grad = -3.0 * e.grad;
    b.grad = 2.0 * e.grad;

    //draw_dot(l);

    // now have the grad use thier power
    // if increase data with the directon of the gradient => the final L increase
    a.data += 0.01 * a.grad;
    b.data += 0.01 * b.grad;
    c.data += 0.01 * c.grad;
    d.data += 0.01 * d.grad;

    e = (a.mul(b)).named("e");
    d = (e.add(c)).named("d");
    l = (d.mul(f)).named("L");

    std.debug.print("{d}", .{l.data});
    draw_dot(l);
}

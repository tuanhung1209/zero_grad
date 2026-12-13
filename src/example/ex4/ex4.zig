const std = @import("std");

const Graph = @import("../../value.zig").Graph;
const Value = @import("../../value.zig").Graph.Value;
const Layer = @import("../../neuron.zig").Layer;
const MLP = @import("../../neuron.zig").MLP;
const draw_dot = @import("../../draw_dot.zig").draw_dot;

/// This example use multiple data input to create MLP with multiple
/// input to 4 output
pub fn ex4(gpa: std.mem.Allocator, io: std.Io) void {
    var g: Graph = .{};
    g.init(gpa);
    defer g.deinit();

    // just zig file writer stuff
    const cwd = std.Io.Dir.cwd();
    var file = cwd.createFile(io, "src/example/ex4/test.txt", .{}) catch @panic("can not create a file");
    defer file.close(io);

    var buf: [4096]u8 = undefined;
    var file_writer = file.writerStreaming(io, &buf);
    const writer = &file_writer.interface;

    // init MLP
    var Mlp: MLP = MLP.init(&g, 3, &.{ 4, 4, 1 }) catch @panic("can not mlp");
    const inputs: []*Value = g.array(&.{
        3.0, 2.0,  -1.0,
        3.0, -1.0, 0.5,
        0.5, 1.0,  1.0,
        1.0, 1.0,  -1.0,
    });

    var pred_outpus: [4]*Value = undefined;
    for (&pred_outpus, 0..) |*output, i| {
        const input: []const *Value = inputs[i * 3 .. i * 3 + 3];
        output.* = Mlp.call(input)[0];
    }

    const want_outputs: []*Value = g.array(&.{ 1.0, -1.0, -1.0, 1.0 });
    // micrograd: losses = [(yout - ygrd)**2 ...] — separate array so
    // pred_outpus keeps pointing at the raw network outputs
    var losses: [4]*Value = undefined;
    for (0..4) |i| {
        losses[i] = (pred_outpus[i].sub(want_outputs[i])).pow(2);
    }
    // sum the losses, keeping the chain (add returns a new node)
    var total_loss = losses[0];
    for (losses[1..]) |term| {
        total_loss = total_loss.add(term);
    }

    g.buildGraphTest(total_loss);
    total_loss.backward(&g);
    draw_dot(total_loss);

    // TODO : write this to ex4.txt to see train outputs
    // TODO : read from test.txt to make training visible

    writer.print("total_loss\n", .{}) catch @panic("can not print");
    writer.print("{d}\n\n", .{total_loss.data}) catch @panic("can not print");
    writer.print("parameter data\n", .{}) catch @panic("can not print");

    for (Mlp.parameters() catch @panic("test")) |value| {
        writer.print("{d}\n", .{value.data}) catch @panic("can not print");
    }

    writer.flush() catch @panic("can not flush");
}

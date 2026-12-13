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

    const cwd = std.Io.Dir.cwd();
    var file = cwd.createFile(io, "src/example/ex4/test.txt", .{}) catch @panic("can not create a file");
    defer file.close(io);

    var buf: [4096]u8 = undefined;
    var file_writer = file.writerStreaming(io, &buf);
    const writer = &file_writer.interface;

    var Mlp: MLP = MLP.init(&g, 3, &.{ 4, 4, 1 }) catch @panic("can not mlp");
    const inputs: []*Value = g.array(&.{
        3.0, 2.0,  -1.0,
        3.0, -1.0, 0.5,
        0.5, 1.0,  1.0,
        1.0, 1.0,  -1.0,
    });

    //const want_outputs: []*Value = g.array(&.{ 1.0, -1.0, -1.0, 1.0 });

    // TODO : write this to ex4.txt to see train outputs
    var pred_outpus: [4]*Value = undefined;

    // why this ? ai explain
    var i: usize = 0;
    for (&pred_outpus) |*output| {
        const input: []const *Value = inputs[i .. i + 3];
        // NOTE : temp
        output.* = Mlp.call(&g, input)[0];
        i += 3;
    }

    // NOTE : temp
    for (pred_outpus) |temp| {
        // TODO : read from test.txt to make training visible
        writer.print("{f}\n", .{temp}) catch @panic("can not print");
        //g.buildGraphTest(temp);
        //temp.backward(&g);
        //draw_dot(temp);
    }
    writer.flush() catch @panic("can not flush");
}

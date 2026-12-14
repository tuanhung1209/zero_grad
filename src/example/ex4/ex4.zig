const std = @import("std");

const Graph = @import("../../value.zig").Graph;
const Value = @import("../../value.zig").Graph.Value;
const MLP = @import("../../neuron.zig").MLP;
const draw_dot = @import("../../draw_dot.zig").draw_dot;

// micrograd lecture demo: 20 steps, learning rate 0.1
const STEPS = 20;
const LEARNING_RATE: f64 = 0.1;

const LOG_PATH = "src/example/ex4/test.txt";

/// Trains the micrograd-lecture MLP (3 -> 4 -> 4 -> 1) on the 4-sample
/// dataset, one log line per step (stdout + LOG_PATH), micrograd style.
pub fn ex4(gpa: std.mem.Allocator, io: std.Io) void {
    var g: Graph = .{};
    g.init(gpa);
    defer g.deinit();

    var mlp = MLP.init(&g, 3, &.{ 4, 4, 1 }) catch @panic("can create not mlp");
    const params = mlp.parameters() catch @panic("can not collect parameters");

    // dataset: 4 samples, 3 features each
    // NOTE : g.array allocates in per_arena but the
    // Value nodes in one_arena
    const inputs: []*Value = g.array(&.{
        3.0, 2.0,  -1.0,
        3.0, -1.0, 0.5,
        0.5, 1.0,  1.0,
        1.0, 1.0,  -1.0,
    });
    const want_outputs: []*Value = g.array(&.{ 1.0, -1.0, -1.0, 1.0 });

    // log file, truncated on every run
    const cwd = std.Io.Dir.cwd();
    var log_file = cwd.createFile(io, LOG_PATH, .{}) catch @panic("can not create log file");
    defer log_file.close(io);
    var log_buf: [4096]u8 = undefined;
    var log_file_writer = log_file.writerStreaming(io, &log_buf);
    const log = &log_file_writer.interface;

    var last_preds: [4]f64 = undefined;
    var last_loss: *Value = undefined;

    for (0..STEPS) |step| {
        // forward pass
        var preds: [4]*Value = undefined;
        for (&preds, 0..) |*pred, i| {
            pred.* = mlp.call(inputs[i * 3 .. i * 3 + 3])[0];
        }

        // micrograd: loss = sum((yout - ygt) ** 2)
        last_loss = preds[0].sub(want_outputs[0]).pow(2);
        for (preds[1..], want_outputs[1..]) |pred, want| {
            last_loss = last_loss.add(pred.sub(want).pow(2));
        }

        // zero_grad -> backward -> SGD step, exactly like the lecture loop
        for (params) |p| p.grad = 0.0;

        // reset the graph cause _backward get stale after .backward()
        g.verticies.clearRetainingCapacity();
        g.visited.clearRetainingCapacity();
        g.buildGraphTest(last_loss);
        last_loss.backward(&g);
        for (params) |p| p.data -= LEARNING_RATE * p.grad;

        for (&last_preds, preds) |*dst, pred| dst.* = pred.data;

        const line = "step {d:>2} | loss = {d}\n";
        std.debug.print(line, .{ step, last_loss.data });
        log.print(line, .{ step, last_loss.data }) catch @panic("can not log");
    }

    // final predictions vs targets
    std.debug.print("\nfinal predictions vs targets:\n", .{});
    log.print("\nfinal predictions vs targets:\n", .{}) catch @panic("can not log");
    for (last_preds, want_outputs) |pred, want| {
        const line = "  {d:.3}  (want {d:.1})\n";
        std.debug.print(line, .{ pred, want.data });
        log.print(line, .{ pred, want.data }) catch @panic("can not log");
    }

    log.flush() catch @panic("can not flush log");
    draw_dot(last_loss);
}

const std = @import("std");
const helper = @import("helper.zig");

const Value = @import("value.zig").Graph.Value;
const Graph = @import("value.zig").Graph;

pub const Neuron = struct {
    const Self = @This();

    weights: []*Value,
    bias: *Value,
    // Maybe an activation value in here might work

    pub fn init(g: *Graph, num_input: u64) !Self {
        const bias: *Value = g.val(helper.getRandomInRange(f64, -1.0, 1.0));
        const weights = try g.per_arena.allocator().alloc(*Value, num_input);
        for (weights) |*weight| {
            // lets is just be full per_arena for now
            weight.* = g.val(helper.getRandomInRange(f64, -1.0, 1.0));
        }
        return Self{ .weights = weights, .bias = bias };
    }

    pub fn call(self: *Self, arr_input: []const *Value) *Value {
        const arr_len: u32 = @intCast(arr_input.len);
        var acc = self.bias;
        var i: u32 = 0;
        while (i < arr_len) : (i += 1) {
            acc = acc.add(self.weights[i].mul(arr_input[i]));
        }
        return acc.tanh();
    }
};

pub const Layer = struct {
    const Self = @This();
};

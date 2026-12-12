const std = @import("std");
const helper = @import("helper.zig");

const Value = @import("value.zig").Graph.Value;
const Graph = @import("value.zig").Graph;

pub const Neuron = struct {
    const Self = @This();

    weights: []*Value,
    bias: *Value,
    // Maybe an activation value in here might work

    pub fn init(g: *Graph, inputs: usize) !@This() {
        const weights = try g.per_arena.allocator().alloc(*Value, inputs);
        for (weights) |*w| {
            w.* = g.val(helper.getRandomInRange(f64, -1.0, 1.0));
        }
        return .{
            .weights = weights,
            .bias = g.val(helper.getRandomInRange(f64, -1.0, 1.0)),
        };
    }

    // TODO : should fix this to use for
    pub fn call(self: *Self, arr_input: []const *Value) *Value {
        const arr_len: u32 = @intCast(arr_input.len);
        var acc = self.bias;
        var i: u32 = 0;
        while (i < arr_len) : (i += 1) {
            acc = acc.add(self.weights[i].mul(arr_input[i]));
        }
        // FIX: not everything is tanh
        return acc.tanh();
    }
};

pub const Layer = struct {
    const Self = @This();

    neurons: []Neuron,

    // TODO : addin deminsion checker so not get out of bound
    pub fn init(g: *Graph, inputs: u64, outputs: u64) !Self {
        var i: u64 = 0;
        var neurons: []Neuron = try g.per_arena.allocator().alloc(Neuron, outputs);
        while (i < outputs) : (i += 1) {
            const neuron: Neuron = Neuron.init(g, inputs) catch @panic("can not init Neuron");
            neurons[i] = neuron;
        }
        return Self{ .neurons = neurons };
    }

    pub fn call(self: *Self, g: *Graph, arr_input: []const *Value) []const *Value {
        const neurons_act = g.per_arena.allocator().alloc(*Value, self.neurons.len) catch @panic("help");
        for (self.neurons, neurons_act) |*neuron, *neuron_act| {
            neuron_act.* = neuron.call(arr_input);
        }
        return neurons_act;
    }
};

pub const MLP = struct {
    const Self = @This();

    layers: []Layer,

    pub fn init(g: *Graph, inputs: u64, layer_outputs: []const u64) !Self {
        const layers: []Layer = try g.per_arena.allocator().alloc(Layer, layer_outputs.len);
        var n_prev = inputs;
        for (layer_outputs, 0..) |n_out, i| {
            layers[i] = try Layer.init(g, n_prev, n_out);
            n_prev = n_out;
        }
        return .{ .layers = layers };
    }

    // TODO : would it be better for every parameter to have a graph refrence for arena ?
    // but is gonna be so messy
    pub fn call(self: *Self, g: *Graph, arr_input: []const *Value) []const *Value {
        // BUG : but this have to return multiple neuron .data ???
        var out_layer = arr_input;
        for (self.layers) |*layer| {
            out_layer = layer.call(g, out_layer);
        }
        return out_layer;
    }
};

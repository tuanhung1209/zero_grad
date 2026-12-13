const std = @import("std");
const helper = @import("helper.zig");

const Value = @import("value.zig").Graph.Value;
const Graph = @import("value.zig").Graph;

pub const Neuron = struct {
    const Self = @This();

    graph: *Graph,
    weights: []*Value,
    bias: *Value,

    pub fn init(g: *Graph, inputs: usize) !Self {
        const weights = try g.per_arena.allocator().alloc(*Value, inputs);
        for (weights) |*w| {
            w.* = g.param(helper.getRandomInRange(f64, -1.0, 1.0));
        }
        return .{
            .graph = g,
            .weights = weights,
            .bias = g.param(helper.getRandomInRange(f64, -1.0, 1.0)),
        };
    }

    pub fn call(self: *Self, arr_input: []const *Value) *Value {
        var acc = self.bias;
        for (arr_input, self.weights) |input, weight| {
            acc = acc.add(weight.mul(input));
        }
        // TODO : not everything is tanh
        return acc.tanh();
    }

    pub fn parameters(self: *Self) ![]*Value {
        const params = try self.graph.per_arena.allocator().alloc(*Value, self.weights.len + 1); // +1 for bias
        @memcpy(params[0..self.weights.len], self.weights);
        params[self.weights.len] = self.bias;
        return params;
    }
};

pub const Layer = struct {
    const Self = @This();

    graph: *Graph,
    neurons: []Neuron,

    // TODO : addin deminsion checker so not get out of bound
    pub fn init(g: *Graph, inputs: u64, outputs: u64) !Self {
        var i: u64 = 0;
        var neurons: []Neuron = try g.per_arena.allocator().alloc(Neuron, outputs);
        while (i < outputs) : (i += 1) {
            const neuron: Neuron = Neuron.init(g, inputs) catch @panic("can not init Neuron");
            neurons[i] = neuron;
        }
        return Self{ .graph = g, .neurons = neurons };
    }

    pub fn call(self: *Self, arr_input: []const *Value) []const *Value {
        const neurons_act = self.graph.per_arena.allocator().alloc(*Value, self.neurons.len) catch @panic("help");
        for (self.neurons, neurons_act) |*neuron, *neuron_act| {
            neuron_act.* = neuron.call(arr_input);
        }
        return neurons_act;
    }

    pub fn parameters(self: *Self) ![]*Value {
        const params = try self.graph.per_arena.allocator().alloc(
            *Value,
            self.neurons.len * (self.neurons[0].weights.len + 1), // * for each neuron
        );
        for (self.neurons, 0..) |*neuron, i| {
            const start: usize = i * (neuron.weights.len + 1); // bias is always len = 1
            @memcpy(params[start .. start + neuron.weights.len], neuron.weights);
            params[start + neuron.weights.len] = neuron.bias;
        }
        return params;
    }
};

pub const MLP = struct {
    const Self = @This();

    graph: *Graph,
    layers: []Layer,

    pub fn init(g: *Graph, inputs: u64, layer_outputs: []const u64) !Self {
        const layers: []Layer = try g.per_arena.allocator().alloc(Layer, layer_outputs.len);
        var n_prev = inputs;
        for (layer_outputs, 0..) |n_out, i| {
            layers[i] = try Layer.init(g, n_prev, n_out);
            n_prev = n_out;
        }
        return .{ .graph = g, .layers = layers };
    }

    pub fn call(self: *Self, arr_input: []const *Value) []const *Value {
        var out_layer = arr_input;
        for (self.layers) |*layer| {
            out_layer = layer.call(out_layer);
        }
        return out_layer;
    }

    pub fn parameters(self: *Self) ![]*Value {
        // NOTE : there probaly a better arimathic way to do this but my brain small
        var count: usize = 0;
        for (self.layers) |*layer| {
            for (layer.neurons) |*neuron| {
                count += neuron.weights.len + 1;
            }
        }

        const params = try self.graph.per_arena.allocator().alloc(*Value, count);

        // NOTE : there probaly a better arimathic way to do this but my brain small
        var i: usize = 0;
        for (self.layers) |*layer| {
            for (layer.neurons) |*neuron| {
                for (neuron.weights) |weight| {
                    params[i] = weight;
                    i += 1;
                }
                params[i] = neuron.bias;
                i += 1;
            }
        }
        return params;
    }
};

const std = @import("std");

const std_exp = std.math.exp;

// can do this way or each op with dedicated pointer function
const Op = union(enum) {
    none,
    add,
    sub,
    mul,
    div,
    exp,
    pow: f64,
    tanh,

    pub fn to_string(self: Op) []const u8 {
        return switch (self) {
            .none => "",
            .add => "+",
            .sub => "-",
            .mul => "*",
            .div => "/",
            .exp => "e^",
            .pow => "^",
            .tanh => "tanh",
        };
    }
};

pub const Graph = struct {
    const Self = @This();

    gpa: std.mem.Allocator = undefined,
    per_arena: std.heap.ArenaAllocator = undefined,
    one_arena: std.heap.ArenaAllocator = undefined,

    // TEMP
    arena: std.heap.ArenaAllocator = undefined,

    //this is for backward tracing
    verticies: std.ArrayList(*Value) = .empty,
    visited: std.AutoArrayHashMapUnmanaged(*Value, void) = .empty,

    pub const Value = struct {
        const vSelf = @This();

        graph: *Graph = undefined,
        label: []const u8 = "",

        data: f64 = undefined,
        grad: f64 = undefined,
        _prev: [2]?*Value = .{ null, null },
        _op: Op = .none,

        pub fn add(self: *vSelf, other: anytype) *Value {
            switch (@TypeOf(other)) {
                *Value => {
                    const res: *Value = self.graph.val(self.data + other.data);
                    res._prev = .{ self, other };
                    res.grad = 0.0;
                    res._op = .add;
                    return res;
                },
                else => {
                    const temp: *Value = self.graph.val(other);
                    const res: *Value = self.graph.val(self.data + temp.data);
                    res._prev = .{ self, temp };
                    res.grad = 0.0;
                    res._op = .add;
                    return res;
                },
            }
        }

        pub fn sub(self: *vSelf, other: anytype) *Value {
            switch (@TypeOf(other)) {
                *Value => {
                    const res: *Value = self.graph.val(self.data - other.data);
                    res._prev = .{ self, other };
                    res.grad = 0.0;
                    res._op = .sub;
                    return res;
                },
                else => {
                    const temp: *Value = self.graph.val(other);
                    const res: *Value = self.graph.val(self.data - temp.data);
                    res._prev = .{ self, temp };
                    res.grad = 0.0;
                    res._op = .sub;
                    return res;
                },
            }
        }

        pub fn mul(self: *vSelf, other: anytype) *Value {
            switch (@TypeOf(other)) {
                *Value => {
                    const res: *Value = self.graph.val(self.data * other.data);
                    res._prev = .{ self, other };
                    res.grad = 0.0;
                    res._op = .mul;
                    return res;
                },
                else => {
                    const temp: *Value = self.graph.val(other);
                    const res: *Value = self.graph.val(self.data * temp.data);
                    res._prev = .{ self, temp };
                    res.grad = 0.0;
                    res._op = .mul;
                    return res;
                },
            }
        }

        pub fn div(self: *vSelf, other: anytype) *Value {
            switch (@TypeOf(other)) {
                *Value => {
                    return self.mul(other.pow(-1));
                },
                else => {
                    return self.mul(self.graph.val(other).pow(-1));
                },
            }
        }

        pub fn exp(self: *vSelf) *Value {
            const res: *Value = self.graph.val(std_exp(self.data));
            res._prev = .{ self, null };
            res.grad = 0.0;
            res._op = .exp;
            return res;
        }

        pub fn tanh(self: *vSelf) *Value {
            const n: f64 = self.data;
            const res: *Value = self.graph.val((std_exp(2 * n) - 1) / (std_exp(2 * n) + 1));
            res._prev = .{ self, null };
            res.grad = 0.0;
            res._op = .tanh;
            return res;
        }

        pub fn pow(self: *vSelf, num: f64) *Value {
            const res: *Value = self.graph.val(std.math.pow(f64, self.data, num));
            res._prev = .{ self, null };
            res.grad = 0.0;
            res._op = Op{ .pow = num };
            return res;
        }

        pub fn named(self: *vSelf, name: []const u8) *vSelf {
            self.label = name;
            return self;
        }

        // healper function
        fn _backward(self: *vSelf) void {
            switch (self._op) {
                .none => {},
                .add => {
                    self._prev[0].?.grad += 1.0 * self.grad;
                    self._prev[1].?.grad += 1.0 * self.grad;
                },
                .sub => {
                    self._prev[0].?.grad += 1.0 * self.grad;
                    self._prev[1].?.grad -= 1.0 * self.grad;
                },
                .mul => {
                    self._prev[0].?.grad += self._prev[1].?.data * self.grad;
                    self._prev[1].?.grad += self._prev[0].?.data * self.grad;
                },
                .div => {
                    const a = self._prev[0].?;
                    const b = self._prev[1].?;
                    a.grad += (1.0 / b.data) * self.grad;
                    b.grad += (-a.data / (b.data * b.data)) * self.grad;
                },
                .exp => {
                    self._prev[0].?.grad += self.data * self.grad;
                },
                .pow => |num| {
                    self._prev[0].?.grad += num * std.math.pow(f64, self._prev[0].?.data, num - 1) * self.grad;
                },
                .tanh => {
                    self._prev[0].?.grad += (1 - (self.data * self.data)) * self.grad;
                },
            }
        }

        pub fn backward(vself: *vSelf, self: *Self) void {
            vself.grad = 1.0;
            for (self.verticies.items) |vertex| {
                vertex._backward();
            }
        }

        // TODO : in future might wnat to  do separate value children etc etc
        pub fn format(self: *vSelf, writer: *std.Io.Writer) std.Io.Writer.Error!void {
            try writer.print("{s} :(data={d}, prev={{", .{ self.label, self.data });
            if (self._prev[0]) |c0| try writer.print("{d}", .{c0.data});
            if (self._prev[1]) |c1| try writer.print(", {d}}}", .{c1.data});
            if (self._op == .none) {
                try writer.print("}})", .{});
                return;
            }
            try writer.print(", grad={d}", .{self.grad});
            try writer.print(", op={s}", .{self._op.to_string()});
            try writer.print(")", .{});
        }
    };

    pub fn init(self: *Self, gpa: std.mem.Allocator) void {
        self.gpa = gpa;
        self.per_arena = std.heap.ArenaAllocator.init(gpa);
        self.one_arena = std.heap.ArenaAllocator.init(gpa);
        // TEMP
        self.arena = std.heap.ArenaAllocator.init(gpa);
    }

    pub fn deinit(self: *Self) void {
        self.verticies.deinit(self.gpa);
        self.visited.deinit(self.gpa);
        self.per_arena.deinit();
        self.one_arena.deinit();
        // TEMP
        self.arena.deinit();
    }

    pub fn array(self: *Self, nums: []const f64) []*Value {
        const v_array = self.per_arena.allocator().alloc(*Value, nums.len) catch @panic("can not init value");
        for (v_array, nums) |*value, num| {
            value.* = self.val(num);
        }
        return v_array;
    }

    pub fn val(self: *Self, num: f64) *Value {
        const temp: *Value = self.one_arena.allocator().create(Value) catch @panic("out of mem");

        temp.* = .{
            .graph = self,
            .data = num,
            .grad = 0.0,
            ._op = .none,
        };

        return temp;
    }

    pub fn param(self: *Self, num: f64) *Value {
        const temp: *Value = self.per_arena.allocator().create(Value) catch @panic("out of mem");

        temp.* = .{
            .graph = self,
            .data = num,
            .grad = 0.0,
            ._op = .none,
        };

        return temp;
    }

    pub fn buildGraphTest(self: *Self, v: *Value) void {
        self.buildGraph(v) catch @panic("can not build graph");
        std.mem.reverse(*Value, self.verticies.items);
    }

    pub fn buildGraph(self: *Self, v: *Value) !void {
        if (!self.visited.contains(v)) {
            try self.visited.put(self.gpa, v, {});
            for (v._prev) |maybe_child| {
                if (maybe_child) |child| {
                    try self.buildGraph(child);
                }
            }
            try self.verticies.append(self.gpa, v);
        }
    }
};

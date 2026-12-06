const std = @import("std");

// can do this way or each op with dedicated pointer function
const Op = union(enum) {
    none,
    add,
    mul,
    pow,
    tanh,
};

pub const Graph = struct {
    // might need to have arena allocator
    const Self = @This();

    arena: std.heap.ArenaAllocator = undefined,
    //io: std.Io = undefined,

    pub const Value = struct {
        const vSelf = @This();

        graph: *Graph = undefined,
        label: []const u8 = "",

        // TODO :
        // _backward it gonna be hard to implement here

        // deffitenly tagged union will come into play
        // bassicly _backward have to check what this node when doing op
        // have what effect and what function to call when that *Value get call backward
        data: f64 = undefined,
        grad: f64 = undefined,
        _prev: [2]?*Value = .{ null, null },
        _op: Op = .none,

        pub fn add(self: *vSelf, other: *Value) *Value {
            const res: *Value = self.graph.val(self.data + other.data);
            res._prev = .{ self, other };
            res.grad = 0.0;
            res._op = .add;
            return res;
        }

        pub fn mul(self: *vSelf, other: *Value) *Value {
            const res: *Value = self.graph.val(self.data * other.data);
            res._prev = .{ self, other };
            res.grad = 0.0;
            res._op = .mul;
            return res;
        }

        pub fn named(self: *vSelf, name: []const u8) *vSelf {
            self.label = name;
            return self;
        }

        pub fn backward(self: *vSelf) void {
            switch (self._op) {
                .none => {},
                .add => {
                    self._prev[0].?.grad += self.grad;
                    self._prev[1].?.grad += self.grad;
                },
                .mul => {
                    self._prev[0].?.grad += self.grad;
                    self._prev[1].?.grad += self.grad;
                },
            }
        }

        // help per function
        // TODO : in future might wnat to  do separate value children etc etc
        // TODO : FIX THIS FOR taged enum
        /// format for *Value
        pub fn format(self: vSelf, writer: *std.Io.Writer) std.Io.Writer.Error!void {
            try writer.print("{s} :(data={d}, prev={{", .{ self.label, self.data });
            if (self._prev[0]) |c0| try writer.print("{d}", .{c0.data});
            if (self._prev[1]) |c1| try writer.print(", {d}}}", .{c1.data});
            if (std.mem.eql(u8, self._op, "")) {
                try writer.print("}})", .{});
                return;
            }
            try writer.print(", grad={d}", .{self.grad});
            try writer.print(", op={s}", .{self._op});
            try writer.print(")", .{});
        }
    };

    pub fn init(self: *Self, gpa: std.mem.Allocator) void {
        self.arena = std.heap.ArenaAllocator.init(gpa);
    }

    pub fn deinit(self: *Self) void {
        self.arena.deinit();
    }

    pub fn val(self: *Self, num: f64) *Value {
        const temp: *Value = self.arena.allocator().create(Value) catch @panic("out of mem");

        temp.* = .{
            .graph = self,
            .data = num,
            .grad = 0.0,
            ._op = .none,
        };

        return temp;
    }
};

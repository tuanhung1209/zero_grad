const std = @import("std");

pub const Graph = struct {
    // might need to have arena allocator
    const Self = @This();

    arena: std.heap.ArenaAllocator = undefined,
    //io: std.Io = undefined,

    pub const Value = struct {
        const vSelf = @This();

        graph: *Graph = undefined,
        label: []const u8 = "",
        // TODO : added tag union here
        data: f64 = undefined,
        grad: f64 = undefined,
        _prev: [2]?*Value = .{ null, null },
        _op: []const u8 = "",

        pub fn add(self: *vSelf, other: *Value) *Value {
            const res: *Value = self.graph.val(self.data + other.data);
            res._prev = .{ self, other };
            res.grad = 0.0;
            res._op = "+";
            return res;
        }

        pub fn mul(self: *vSelf, other: *Value) *Value {
            const res: *Value = self.graph.val(self.data * other.data);
            res._prev = .{ self, other };
            res.grad = 0.0;
            res._op = "*";
            return res;
        }

        pub fn named(self: *vSelf, name: []const u8) *vSelf {
            self.label = name;
            return self;
        }

        // help per function
        // TODO : in future might wnat to  do separate value children etc etc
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
        };

        return temp;
    }
};

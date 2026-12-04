const std = @import("std");

pub const Graph = struct {
    // might need to have arena allocator
    const Self = @This();

    arena: std.heap.ArenaAllocator = undefined,

    pub const Value = struct {
        const vSelf = @This();

        data: f64 = undefined,
        graph: *Graph = undefined,

        _prev: [2]?*Value = .{ null, null },

        pub fn add(self: *vSelf, other: *Value) *Value {
            const res: *Value = self.graph.val(self.data + other.data);
            res._prev = .{ self, other };
            return res;
        }

        pub fn mul(self: *vSelf, other: *Value) *Value {
            const res: *Value = self.graph.val(self.data * other.data);
            res._prev = .{ self, other };
            return res;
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
            .data = num,
            .graph = self,
        };

        return temp;
    }
};

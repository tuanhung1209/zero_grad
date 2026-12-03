const std = @import("std");

pub const Graph = struct {
    // might need to have arena allocator
    const Self = @This();

    gpa: std.mem.Allocator = undefined,

    pub const Value = struct {
        const vSelf = @This();

        data: f64 = undefined,
        // Should i do this wivth factory to proucde each Value
        // cause value need std.ArrayList for _children
        // should be change to taged union when have extra parameter
        _children: [2]?*Value = .{ null, null },

        pub fn add(self: vSelf, other: Value) Value {
            const res: f64 = self.data + other.data;
            return Value{ .data = res };
        }

        pub fn mul(self: vSelf, other: Value) Value {
            const res: f64 = self.data * other.data;
            return Value{ .data = res };
        }
    };

    pub fn init(self: *Self, gpa: std.mem.Allocator) void {
        self.gpa = gpa;
    }

    pub fn val(self: *Self, num: f64) Value {
        _ = self;
        return Value{ .data = num };
    }
};

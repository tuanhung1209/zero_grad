const std = @import("std");
const rl = @import("raylib");
const Value = @import("value.zig").Graph.Value;

pub const Edge = struct {
    from: *Value,
    to: *Value,
};

pub const TraceResult = struct {
    nodes: std.ArrayList(*Value),
    edges: std.ArrayList(Edge),
};

/// Equivalent to micrograd's `trace(root)`: builds a list of all unique nodes and edges in the graph.
pub fn trace(allocator: std.mem.Allocator, root: *Value) !TraceResult {
    var visited: std.AutoArrayHashMapUnmanaged(*Value, void) = .empty;
    defer visited.deinit(allocator);

    var nodes: std.ArrayList(*Value) = .empty;
    var edges: std.ArrayList(Edge) = .empty;

    const Builder = struct {
        alloc: std.mem.Allocator,
        visited_set: *std.AutoArrayHashMapUnmanaged(*Value, void),
        node_list: *std.ArrayList(*Value),
        edge_list: *std.ArrayList(Edge),

        fn build(self: @This(), v: *Value) !void {
            if (!self.visited_set.contains(v)) {
                try self.visited_set.put(self.alloc, v, {});
                try self.node_list.append(self.alloc, v);
                for (v._prev) |maybe_child| {
                    if (maybe_child) |child| {
                        try self.edge_list.append(self.alloc, .{ .from = child, .to = v });
                        try self.build(child);
                    }
                }
            }
        }
    };

    try (Builder{
        .alloc = allocator,
        .visited_set = &visited,
        .node_list = &nodes,
        .edge_list = &edges,
    }).build(root);

    return .{
        .nodes = nodes,
        .edges = edges,
    };
}

const NodeKind = enum {
    value,
    op,
};

const VisualNode = struct {
    kind: NodeKind,
    value_ptr: *Value,
    cells: [3][:0]const u8 = .{ "", "", "" },
    cell_count: usize = 0,
    cell_widths: [3]f32 = .{ 0, 0, 0 },
    op_label: [:0]const u8 = "",
    paired_op_idx: ?usize = null,
    paired_val_idx: ?usize = null,
    span: f32 = 1.0,
    col: usize = 0,
    dist_from_root: usize = 0,
    x: f32 = 0,
    y: f32 = 0,
    w: f32 = 0,
    h: f32 = 0,

    fn isLeaf(self: VisualNode) bool {
        return self.kind == .value and self.paired_op_idx == null;
    }
};

const VisualEdge = struct {
    from_idx: usize,
    to_idx: usize,
};

/// Equivalent to micrograd's `draw_dot(root)`: traces the computation graph from `root`,
/// lays it out left-to-right (rankdir="LR"), and renders it in a Raylib window.
pub fn draw_dot(root: *Value) void {
    var temp_arena = std.heap.ArenaAllocator.init(root.graph.arena.child_allocator);
    defer temp_arena.deinit();
    const alloc = temp_arena.allocator();

    drawDotImpl(alloc, root) catch |err| {
        std.debug.print("draw_dot error: {}\n", .{err});
    };
}

fn drawDotImpl(alloc: std.mem.Allocator, root: *Value) !void {
    const traced = try trace(alloc, root);

    // Build visual nodes (Value rectangles + Op ovals) and visual edges
    var vnodes: std.ArrayList(VisualNode) = .empty;
    var vedges: std.ArrayList(VisualEdge) = .empty;

    var val_to_vnode: std.AutoArrayHashMapUnmanaged(*Value, usize) = .empty;
    var val_to_opnode: std.AutoArrayHashMapUnmanaged(*Value, usize) = .empty;

    for (traced.nodes.items) |v| {
        var vn = VisualNode{
            .kind = .value,
            .value_ptr = v,
        };

        if (@hasField(Value, "label")) {
            const lbl: []const u8 = @field(v, "label");
            if (lbl.len > 0) {
                vn.cells[vn.cell_count] = try std.fmt.allocPrintSentinel(alloc, "{s}", .{lbl}, 0);
                vn.cell_count += 1;
            }
        }

        vn.cells[vn.cell_count] = try std.fmt.allocPrintSentinel(alloc, "data {d:.4}", .{v.data}, 0);
        vn.cell_count += 1;

        if (@hasField(Value, "grad")) {
            const grad_val = @field(v, "grad");
            vn.cells[vn.cell_count] = try std.fmt.allocPrintSentinel(alloc, "grad {d:.4}", .{grad_val}, 0);
            vn.cell_count += 1;
        }

        const val_idx = vnodes.items.len;
        try vnodes.append(alloc, vn);
        try val_to_vnode.put(alloc, v, val_idx);

        if (v._op != .none) {
            const op_string: []const u8 = v._op.to_string();
            const op_idx = vnodes.items.len;
            vnodes.items[val_idx].paired_op_idx = op_idx;
            try vnodes.append(alloc, .{
                .kind = .op,
                .value_ptr = v,
                .op_label = try std.fmt.allocPrintSentinel(alloc, "{s}", .{op_string}, 0),
                .paired_val_idx = val_idx,
            });
            try val_to_opnode.put(alloc, v, op_idx);
            try vedges.append(alloc, .{ .from_idx = op_idx, .to_idx = val_idx });
        }
    }

    for (traced.edges.items) |e| {
        const from_idx = val_to_vnode.get(e.from) orelse continue;
        const to_idx = val_to_opnode.get(e.to) orelse (val_to_vnode.get(e.to) orelse continue);
        try vedges.append(alloc, .{ .from_idx = from_idx, .to_idx = to_idx });
    }

    // Compute longest distance to root so nodes align cleanly left-to-right (rankdir="LR")
    const num_vnodes = vnodes.items.len;
    if (num_vnodes == 0) return;

    for (0..num_vnodes) |_| {
        var changed = false;
        for (vedges.items) |ve| {
            const target_dist = vnodes.items[ve.to_idx].dist_from_root + 1;
            if (target_dist > vnodes.items[ve.from_idx].dist_from_root) {
                vnodes.items[ve.from_idx].dist_from_root = target_dist;
                changed = true;
            }
        }
        if (!changed) break;
    }

    var max_dist: usize = 0;
    for (vnodes.items) |vn| {
        if (vn.dist_from_root > max_dist) max_dist = vn.dist_from_root;
    }

    const num_cols = max_dist + 1;
    var cols = try alloc.alloc(std.ArrayList(usize), num_cols);
    for (0..num_cols) |c| {
        cols[c] = .empty;
    }

    for (vnodes.items, 0..) |*vn, idx| {
        vn.col = max_dist - vn.dist_from_root;
        try cols[vn.col].append(alloc, idx);
    }

    // Compute out-degree and bottom-up subtree vertical span per node (left-to-right)
    var out_deg = try alloc.alloc(usize, num_vnodes);
    @memset(out_deg, 0);
    for (vedges.items) |ve| {
        out_deg[ve.from_idx] += 1;
    }

    for (0..num_cols) |c| {
        for (cols[c].items) |idx| {
            const vn = &vnodes.items[idx];
            if (vn.isLeaf()) {
                vn.span = 1.0;
            } else if (vn.kind == .value) {
                if (vn.paired_op_idx) |op_idx| {
                    vn.span = vnodes.items[op_idx].span;
                }
            } else {
                // Op node: check incoming value nodes
                var non_leaf_in: usize = 0;
                var sum_span: f32 = 0;
                var max_span: f32 = 1.0;
                var in_count: usize = 0;
                for (vedges.items) |ve| {
                    if (ve.to_idx == idx) {
                        in_count += 1;
                        const child = vnodes.items[ve.from_idx];
                        if (!child.isLeaf()) non_leaf_in += 1;
                        const deg_f: f32 = @floatFromInt(@max(out_deg[ve.from_idx], 1));
                        sum_span += child.span / deg_f;
                        if (child.span > max_span) max_span = child.span;
                    }
                }
                if (non_leaf_in >= 2) {
                    vn.span = @max(sum_span, @as(f32, @floatFromInt(in_count)));
                } else {
                    vn.span = @max(max_span, @as(f32, @floatFromInt(in_count)));
                }
            }
        }
    }

    const screen_w: i32 = 1400;
    const screen_h: i32 = 800;
    rl.setTraceLogLevel(.warning);
    rl.setConfigFlags(.{ .msaa_4x_hint = true, .window_resizable = true });
    rl.initWindow(screen_w, screen_h, "zero_grad - draw_dot");
    defer rl.closeWindow();

    const default_font = try rl.getFontDefault();
    rl.setTextureFilter(default_font.texture, .bilinear);

    const font_size: i32 = 20;
    const cell_pad_x: f32 = 16.0;
    const box_h: f32 = 46.0;
    const op_h: f32 = 44.0;

    // Measure node dimensions using Raylib's font metrics
    var col_widths = try alloc.alloc(f32, num_cols);
    @memset(col_widths, 0);

    for (vnodes.items) |*vn| {
        switch (vn.kind) {
            .value => {
                var total_w: f32 = 0;
                for (0..vn.cell_count) |ci| {
                    const tw: f32 = @floatFromInt(rl.measureText(vn.cells[ci], font_size));
                    const cw = tw + cell_pad_x * 2.0;
                    vn.cell_widths[ci] = cw;
                    total_w += cw;
                }
                vn.w = @max(total_w, 125.0);
                if (vn.cell_count == 1) {
                    vn.cell_widths[0] = vn.w;
                }
                vn.h = box_h;
            },
            .op => {
                const tw: f32 = @floatFromInt(rl.measureText(vn.op_label, font_size));
                vn.w = @max(tw + 38.0, 62.0);
                vn.h = op_h;
            },
        }
        if (vn.w > col_widths[vn.col]) {
            col_widths[vn.col] = vn.w;
        }
    }

    // Assign X coordinates per column
    const col_gap: f32 = 56.0;
    var col_x = try alloc.alloc(f32, num_cols);
    var cur_x: f32 = 0;
    for (0..num_cols) |c| {
        col_x[c] = cur_x + col_widths[c] * 0.5;
        cur_x += col_widths[c] + col_gap;
    }

    for (vnodes.items) |*vn| {
        vn.x = col_x[vn.col];
    }

    const row_gap: f32 = 26.0;
    const step = box_h + row_gap;

    // Top-down initial ordering & Y placement from root (rightmost column) down to column 0
    // In each column, sort nodes by the Y of their outgoing targets (and put leaf nodes above computed siblings).
    vnodes.items[cols[num_cols - 1].items[0]].y = 0;

    var c_init: usize = num_cols - 1;
    while (c_init > 0) {
        c_init -= 1;
        const items = cols[c_init].items;

        // First assign tentative target Y for each node in column c_init from its outgoing neighbors
        for (items) |idx| {
            const vn = vnodes.items[idx];
            if (vn.kind == .op) {
                if (vn.paired_val_idx) |val_idx| {
                    vnodes.items[idx].y = vnodes.items[val_idx].y;
                    continue;
                }
            }
            var sum_y: f32 = 0;
            var cnt: f32 = 0;
            for (vedges.items) |ve| {
                if (ve.from_idx == idx) {
                    const target_idx = ve.to_idx;
                    // Order siblings feeding into target_idx: leaves first, then by index
                    var sib_count: usize = 0;
                    var my_rank: usize = 0;
                    var non_leaf_sibs: usize = 0;
                    for (vedges.items) |ve2| {
                        if (ve2.to_idx == target_idx) {
                            sib_count += 1;
                            if (!vnodes.items[ve2.from_idx].isLeaf()) non_leaf_sibs += 1;
                            if (ve2.from_idx != idx) {
                                const me_leaf = vnodes.items[idx].isLeaf();
                                const other_leaf = vnodes.items[ve2.from_idx].isLeaf();
                                if ((other_leaf and !me_leaf) or (other_leaf == me_leaf and ve2.from_idx < idx)) {
                                    my_rank += 1;
                                }
                            }
                        }
                    }
                    const sib_f: f32 = @floatFromInt(sib_count);
                    const rank_f: f32 = @floatFromInt(my_rank);
                    const unit_span: f32 = if (non_leaf_sibs >= 2) vnodes.items[idx].span else 1.0;
                    const offset = (rank_f - (sib_f - 1.0) * 0.5) * unit_span * step;
                    sum_y += vnodes.items[target_idx].y + offset;
                    cnt += 1.0;
                }
            }
            if (cnt > 0) {
                vnodes.items[idx].y = sum_y / cnt;
            }
        }

        resolveColumnOverlaps(vnodes.items, items, step);
        // Sync paired (op, value) nodes so value node and its op stay horizontally aligned
        for (items) |idx| {
            if (vnodes.items[idx].kind == .value) {
                if (vnodes.items[idx].paired_op_idx) |op_idx| {
                    vnodes.items[op_idx].y = vnodes.items[idx].y;
                }
            }
        }
    }

    // Iterative relaxation passes (left-to-right and right-to-left)
    for (0..16) |_| {
        // Left-to-right pass: op nodes center between their incoming value nodes;
        // computed value nodes align horizontally with their incoming op node.
        for (1..num_cols) |c| {
            for (cols[c].items) |idx| {
                var sum_y: f32 = 0;
                var cnt: f32 = 0;
                for (vedges.items) |ve| {
                    if (ve.to_idx == idx) {
                        sum_y += vnodes.items[ve.from_idx].y;
                        cnt += 1.0;
                    }
                }
                if (cnt > 0) {
                    vnodes.items[idx].y = sum_y / cnt;
                }
            }
            resolveColumnOverlaps(vnodes.items, cols[c].items, step);
            for (cols[c].items) |idx| {
                if (vnodes.items[idx].kind == .value) {
                    if (vnodes.items[idx].paired_op_idx) |op_idx| {
                        vnodes.items[op_idx].y = vnodes.items[idx].y;
                    }
                }
            }
        }

        // Right-to-left pass: pull nodes toward the consumer op nodes they feed into,
        // propagating through (op, value) pairs all the way to the leftmost leaves.
        var c: usize = num_cols - 1;
        while (c > 0) {
            c -= 1;
            const items = cols[c].items;
            for (items) |idx| {
                const vn = vnodes.items[idx];
                if (vn.kind == .op) {
                    if (vn.paired_val_idx) |val_idx| {
                        vnodes.items[idx].y = vnodes.items[val_idx].y;
                        continue;
                    }
                }

                var sum_y: f32 = 0;
                var cnt: f32 = 0;
                for (vedges.items) |ve| {
                    if (ve.from_idx == idx) {
                        const target_idx = ve.to_idx;
                        var sibling_count: usize = 0;
                        var rank_by_y: usize = 0;
                        var non_leaf_sibs: usize = 0;
                        for (vedges.items) |ve2| {
                            if (ve2.to_idx == target_idx) {
                                sibling_count += 1;
                                if (!vnodes.items[ve2.from_idx].isLeaf()) non_leaf_sibs += 1;
                                if (ve2.from_idx != idx) {
                                    const other_y = vnodes.items[ve2.from_idx].y;
                                    const my_y = vnodes.items[idx].y;
                                    if (other_y < my_y or (other_y == my_y and ve2.from_idx < idx)) {
                                        rank_by_y += 1;
                                    }
                                }
                            }
                        }
                        const rank_f: f32 = @floatFromInt(rank_by_y);
                        const sib_f: f32 = @floatFromInt(sibling_count);
                        const unit_span: f32 = if (non_leaf_sibs >= 2) vn.span else 1.0;
                        const offset = (rank_f - (sib_f - 1.0) * 0.5) * unit_span * step;
                        sum_y += vnodes.items[target_idx].y + offset;
                        cnt += 1.0;
                    }
                }
                if (cnt > 0) {
                    const target_y = sum_y / cnt;
                    if (vn.isLeaf()) {
                        vnodes.items[idx].y = target_y;
                    } else {
                        // Blend smoothly with current op-centered Y so subtrees shift as a cohesive unit
                        vnodes.items[idx].y = vn.y * 0.4 + target_y * 0.6;
                    }
                }
            }
            resolveColumnOverlaps(vnodes.items, items, step);
            for (items) |idx| {
                if (vnodes.items[idx].kind == .value) {
                    if (vnodes.items[idx].paired_op_idx) |op_idx| {
                        vnodes.items[op_idx].y = vnodes.items[idx].y;
                    }
                }
            }
        }
    }

    // Final forward pass so every op is centered between its inputs and every op -> value edge is horizontal
    for (1..num_cols) |c| {
        for (cols[c].items) |idx| {
            var sum_y: f32 = 0;
            var cnt: f32 = 0;
            for (vedges.items) |ve| {
                if (ve.to_idx == idx) {
                    sum_y += vnodes.items[ve.from_idx].y;
                    cnt += 1.0;
                }
            }
            if (cnt > 0) {
                vnodes.items[idx].y = sum_y / cnt;
            }
        }
        resolveColumnOverlaps(vnodes.items, cols[c].items, step);
        for (cols[c].items) |idx| {
            if (vnodes.items[idx].kind == .value) {
                if (vnodes.items[idx].paired_op_idx) |op_idx| {
                    vnodes.items[op_idx].y = vnodes.items[idx].y;
                }
            }
        }
    }

    // Compute graph bounding box to center and auto-fit camera zoom
    var min_x: f32 = std.math.inf(f32);
    var max_x: f32 = -std.math.inf(f32);
    var min_y: f32 = std.math.inf(f32);
    var max_y: f32 = -std.math.inf(f32);
    for (vnodes.items) |vn| {
        min_x = @min(min_x, vn.x - vn.w * 0.5);
        max_x = @max(max_x, vn.x + vn.w * 0.5);
        min_y = @min(min_y, vn.y - vn.h * 0.5);
        max_y = @max(max_y, vn.y + vn.h * 0.5);
    }
    const graph_cx = (min_x + max_x) * 0.5;
    const graph_cy = (min_y + max_y) * 0.5;
    const graph_w = @max(max_x - min_x + 120.0, 1.0);
    const graph_h = @max(max_y - min_y + 120.0, 1.0);

    const fitZoomForWindow = struct {
        fn calc(gw: f32, gh: f32) f32 {
            const sw: f32 = @floatFromInt(@max(rl.getScreenWidth(), 100));
            const sh: f32 = @floatFromInt(@max(rl.getScreenHeight(), 100));
            return std.math.clamp(@min(sw / gw, sh / gh), 0.1, 1.0);
        }
    }.calc;

    var auto_fit = true;
    var camera = rl.Camera2D{
        .offset = rl.Vector2.init(@as(f32, @floatFromInt(screen_w)) * 0.5, @as(f32, @floatFromInt(screen_h)) * 0.5),
        .target = rl.Vector2.init(graph_cx, graph_cy),
        .rotation = 0.0,
        .zoom = fitZoomForWindow(graph_w, graph_h),
    };

    rl.setTargetFPS(60);
    while (!rl.windowShouldClose()) {
        // Pan with mouse drag
        if (rl.isMouseButtonDown(.left) or rl.isMouseButtonDown(.middle)) {
            const delta = rl.getMouseDelta();
            camera.target.x -= delta.x / camera.zoom;
            camera.target.y -= delta.y / camera.zoom;
        }

        // Zoom with mouse wheel
        const wheel = rl.getMouseWheelMove();
        if (wheel != 0) {
            auto_fit = false;
            camera.zoom = std.math.clamp(camera.zoom * (1.0 + wheel * 0.12), 0.1, 4.0);
        }

        // Reset camera with R
        if (rl.isKeyPressed(.r)) {
            auto_fit = true;
            camera.target = rl.Vector2.init(graph_cx, graph_cy);
        }

        if (auto_fit) {
            camera.zoom = fitZoomForWindow(graph_w, graph_h);
        }

        camera.offset = rl.Vector2.init(
            @as(f32, @floatFromInt(rl.getScreenWidth())) * 0.5,
            @as(f32, @floatFromInt(rl.getScreenHeight())) * 0.5,
        );

        rl.beginDrawing();
        defer rl.endDrawing();

        rl.clearBackground(.white);

        {
            rl.beginMode2D(camera);
            defer rl.endMode2D();

            // 1. Draw directed edges with arrowheads
            for (vedges.items) |ve| {
                const from_node = vnodes.items[ve.from_idx];
                const to_node = vnodes.items[ve.to_idx];
                drawDirectedEdge(from_node, to_node);
            }

            // 2. Draw nodes (rectangles for Value, ovals for Op)
            for (vnodes.items) |vn| {
                drawVisualNode(vn, font_size);
            }
        }

        // Subtle HUD hint in bottom-left
        rl.drawText("Drag: Pan | Scroll: Zoom | R: Reset | ESC: Close", 12, rl.getScreenHeight() - 26, 16, rl.Color.init(130, 130, 130, 255));
    }
}

fn requiredGap(a: VisualNode, b: VisualNode, step: f32) f32 {
    if (!a.isLeaf() and !b.isLeaf()) {
        return 0.5 * (a.span + b.span) * step;
    }
    return step;
}

fn resolveColumnOverlaps(all_nodes: []VisualNode, col_indices: []const usize, step: f32) void {
    if (col_indices.len <= 1) return;

    const mut_indices: []usize = @constCast(col_indices);
    var i: usize = 1;
    while (i < mut_indices.len) : (i += 1) {
        const key = mut_indices[i];
        var j = i;
        while (j > 0 and all_nodes[mut_indices[j - 1]].y > all_nodes[key].y) : (j -= 1) {
            mut_indices[j] = mut_indices[j - 1];
        }
        mut_indices[j] = key;
    }

    // If there is exactly one computed node and the rest are leaves, keep the computed node anchored
    // so its op -> value edge stays strictly horizontal.
    var computed_count: usize = 0;
    var anchor_pos: usize = 0;
    for (mut_indices, 0..) |idx, pos| {
        if (!all_nodes[idx].isLeaf()) {
            computed_count += 1;
            anchor_pos = pos;
        }
    }

    if (computed_count == 1) {
        var up: usize = anchor_pos;
        while (up > 0) {
            up -= 1;
            const lower_idx = mut_indices[up + 1];
            const cur_idx = mut_indices[up];
            const gap = requiredGap(all_nodes[cur_idx], all_nodes[lower_idx], step);
            if (all_nodes[cur_idx].y > all_nodes[lower_idx].y - gap) {
                all_nodes[cur_idx].y = all_nodes[lower_idx].y - gap;
            }
        }
        var down: usize = anchor_pos + 1;
        while (down < mut_indices.len) : (down += 1) {
            const upper_idx = mut_indices[down - 1];
            const cur_idx = mut_indices[down];
            const gap = requiredGap(all_nodes[upper_idx], all_nodes[cur_idx], step);
            if (all_nodes[cur_idx].y < all_nodes[upper_idx].y + gap) {
                all_nodes[cur_idx].y = all_nodes[upper_idx].y + gap;
            }
        }
        return;
    }

    // Center the column around its average y while enforcing minimum gaps
    var avg_y: f32 = 0;
    for (mut_indices) |idx| {
        avg_y += all_nodes[idx].y;
    }
    avg_y /= @as(f32, @floatFromInt(mut_indices.len));

    for (1..mut_indices.len) |k| {
        const prev_idx = mut_indices[k - 1];
        const cur_idx = mut_indices[k];
        const gap = requiredGap(all_nodes[prev_idx], all_nodes[cur_idx], step);
        if (all_nodes[cur_idx].y < all_nodes[prev_idx].y + gap) {
            all_nodes[cur_idx].y = all_nodes[prev_idx].y + gap;
        }
    }

    var new_avg: f32 = 0;
    for (mut_indices) |idx| {
        new_avg += all_nodes[idx].y;
    }
    new_avg /= @as(f32, @floatFromInt(mut_indices.len));

    const shift = avg_y - new_avg;
    for (mut_indices) |idx| {
        all_nodes[idx].y += shift;
    }
}

fn drawVisualNode(vn: VisualNode, font_size: i32) void {
    const line_thick: f32 = 1.6;
    switch (vn.kind) {
        .value => {
            const left = vn.x - vn.w * 0.5;
            const top = vn.y - vn.h * 0.5;
            const rect = rl.Rectangle.init(left, top, vn.w, vn.h);

            rl.drawRectangleRec(rect, .white);
            rl.drawRectangleLinesEx(rect, line_thick, .black);

            var cur_x = left;
            for (0..vn.cell_count) |ci| {
                const cw = vn.cell_widths[ci];
                const tw: f32 = @floatFromInt(rl.measureText(vn.cells[ci], font_size));
                const tx: i32 = @intFromFloat(cur_x + (cw - tw) * 0.5);
                const ty: i32 = @intFromFloat(vn.y - @as(f32, @floatFromInt(font_size)) * 0.5);
                rl.drawText(vn.cells[ci], tx, ty, font_size, .black);

                cur_x += cw;
                if (ci + 1 < vn.cell_count) {
                    rl.drawLineEx(
                        rl.Vector2.init(cur_x, top),
                        rl.Vector2.init(cur_x, top + vn.h),
                        line_thick,
                        .black,
                    );
                }
            }
        },
        .op => {
            const rx = vn.w * 0.5;
            const ry = vn.h * 0.5;
            rl.drawEllipse(@intFromFloat(vn.x), @intFromFloat(vn.y), rx, ry, .white);

            // Smooth ellipse outline
            const segments: usize = 48;
            for (0..segments) |s| {
                const a0 = (@as(f32, @floatFromInt(s)) / @as(f32, @floatFromInt(segments))) * std.math.tau;
                const a1 = (@as(f32, @floatFromInt(s + 1)) / @as(f32, @floatFromInt(segments))) * std.math.tau;
                const p0 = rl.Vector2.init(vn.x + @cos(a0) * rx, vn.y + @sin(a0) * ry);
                const p1 = rl.Vector2.init(vn.x + @cos(a1) * rx, vn.y + @sin(a1) * ry);
                rl.drawLineEx(p0, p1, line_thick, .black);
            }

            const tw: f32 = @floatFromInt(rl.measureText(vn.op_label, font_size));
            const tx: i32 = @intFromFloat(vn.x - tw * 0.5);
            const ty: i32 = @intFromFloat(vn.y - @as(f32, @floatFromInt(font_size)) * 0.5);
            rl.drawText(vn.op_label, tx, ty, font_size, .black);
        },
    }
}

fn drawDirectedEdge(from_node: VisualNode, to_node: VisualNode) void {
    // Compute start point on right boundary of `from_node`
    var start = rl.Vector2.init(from_node.x + from_node.w * 0.5, from_node.y);
    if (from_node.kind == .value) {
        // Angle slightly from the right edge toward the target y (like Graphviz box clipping)
        const dy = to_node.y - from_node.y;
        const max_offset = from_node.h * 0.25;
        start.y += std.math.clamp(dy * 0.22, -max_offset, max_offset);
    }

    // Compute end point on boundary of `to_node`
    var end = rl.Vector2.init(to_node.x - to_node.w * 0.5, to_node.y);
    if (to_node.kind == .op) {
        const rx = to_node.w * 0.5;
        const ry = to_node.h * 0.5;
        const dx = start.x - to_node.x;
        const dy = start.y - to_node.y;
        const norm = @sqrt((dx / rx) * (dx / rx) + (dy / ry) * (dy / ry));
        if (norm > 0.0001) {
            end.x = to_node.x + dx / norm;
            end.y = to_node.y + dy / norm;
        }
    }

    const dx = end.x - start.x;
    const dy = end.y - start.y;
    const len = @sqrt(dx * dx + dy * dy);
    if (len < 1.0) return;

    const ux = dx / len;
    const uy = dy / len;

    const arrow_len: f32 = 12.0;
    const arrow_half_w: f32 = 4.8;

    const base = rl.Vector2.init(end.x - ux * arrow_len, end.y - uy * arrow_len);
    const px = -uy;
    const py = ux;

    const wing1 = rl.Vector2.init(base.x + px * arrow_half_w, base.y + py * arrow_half_w);
    const wing2 = rl.Vector2.init(base.x - px * arrow_half_w, base.y - py * arrow_half_w);

    rl.drawLineEx(start, base, 1.6, .black);
    rl.drawTriangle(end, wing1, wing2, .black);
    rl.drawTriangle(end, wing2, wing1, .black);
}

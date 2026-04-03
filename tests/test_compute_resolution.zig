const std = @import("std");
const cr_mod = @import("compute_resolution");

test "floor_sqrt_values" {
    const test_values = [_]usize{1, 2, 4, 9, 10, 12, 24};
    const target_values = [_]usize{1, 1, 2, 3, 3, 3, 4};

    for(0..test_values.len) |idx| {
        try std.testing.expectEqual(cr_mod.floor_sqrt(test_values[idx]), target_values[idx]);
    }
}

test "all_divisors" {
    const allocator = std.heap.page_allocator;
    var test_value: usize = undefined;
    var target_values: []const usize = undefined;
    var actual_values: []usize = undefined;

    test_value = 2;
    target_values = &[_]usize{1, 2};

    actual_values = try cr_mod.all_divisors(allocator, test_value);
    std.mem.sort(usize, actual_values, {}, comptime std.sort.asc(usize));
    try std.testing.expectEqualSlices(usize, target_values, actual_values);
    allocator.free(actual_values);

    test_value = 8;
    target_values = &[_]usize{1, 2, 4, 8};

    actual_values = try cr_mod.all_divisors(allocator, test_value);
    std.mem.sort(usize, actual_values, {}, comptime std.sort.asc(usize));
    try std.testing.expectEqualSlices(usize, target_values, actual_values);
    allocator.free(actual_values);

    test_value = 12;
    target_values = &[_]usize{1, 2, 3, 4, 6, 12};

    actual_values = try cr_mod.all_divisors(allocator, test_value);
    std.mem.sort(usize, actual_values, {}, comptime std.sort.asc(usize));
    try std.testing.expectEqualSlices(usize, target_values, actual_values);
    allocator.free(actual_values);

    test_value = 13;
    target_values = &[_]usize{1, 13};

    actual_values = try cr_mod.all_divisors(allocator, test_value);
    std.mem.sort(usize, actual_values, {}, comptime std.sort.asc(usize));
    try std.testing.expectEqualSlices(usize, target_values, actual_values);
    allocator.free(actual_values);
}

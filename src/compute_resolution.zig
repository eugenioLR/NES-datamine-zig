const std = @import("std");

pub fn floor_sqrt(value: usize) usize {
    var lower: usize = 0;
    var upper: usize = value;
    while (lower <= upper) {
        const middle = lower + (upper - lower) / 2;

        if (middle * middle < value) {
            lower = middle + 1;
        } else if (middle * middle > value) {
            upper = middle - 1;
        } else {
            return middle;
        }
    }

    return upper;
}

pub fn all_divisors(allocator: std.mem.Allocator, value: usize) ![]usize {
    const sqrt_value = floor_sqrt(value);
    const loose_max_divisors = 2 * sqrt_value;
    const divisor_list = try allocator.alloc(usize, loose_max_divisors);
    var ndivisors: usize = 0;

    for (1..sqrt_value + 1) |i| {
        if (value % i == 0) {
            divisor_list[ndivisors] = i;
            ndivisors += 1;

            if (i != value / i) {
                divisor_list[ndivisors] = value / i;
                ndivisors += 1;
            }
        }
    }

    return try allocator.realloc(divisor_list, ndivisors);
}

pub fn square_like_resolution(allocator: std.mem.Allocator, nelements: usize) ![2]usize {
    std.debug.assert(nelements != 0);

    const sqrt_n = floor_sqrt(nelements);
    const divisors = try all_divisors(allocator, nelements);
    defer allocator.free(divisors);

    var closer_div: usize = 1;
    var min_err: usize = std.math.maxInt(usize);

    for (divisors) |curr_div| {
        const curr_div_s = @as(isize, @intCast(curr_div));
        const sqrt_n_s = @as(isize, @intCast(sqrt_n));
        const curr_err = @abs(curr_div_s - sqrt_n_s);
        if (curr_err < min_err) {
            min_err = curr_err;
            closer_div = curr_div;
        }
    }

    return [2]usize{ closer_div, nelements / closer_div };
}

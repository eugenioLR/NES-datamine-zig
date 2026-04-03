const std = @import("std");

/// Calculate the rounded down square root of the input values
/// using binary search.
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

/// Calculates every divisor of the input value as an array.
/// The order of the elements in the array is arbitrary, for use
/// in more complex functions it could be a good idea to sort them manually.
pub fn all_divisors(allocator: std.mem.Allocator, value: usize) ![]usize {
    const sqrt_value = floor_sqrt(value);
    
    // Use a loose upper bound on the number of divisors to reserve the size of the
    // divisor array. We will trim the excess later.
    const loose_max_divisors = 2 * sqrt_value;

    // Allocate the divisor list.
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

    // Reduce the divisor list to the exact size needed.
    const trimmed_divisor_list = try allocator.realloc(divisor_list, ndivisors);

    return trimmed_divisor_list;
}

/// Calculates the resolution of an image with 'nelements' pixels so
/// that each element fits exactly in a grid. This grid will have the closest
/// possible arangement to a square.
pub fn square_like_resolution(allocator: std.mem.Allocator, nelements: usize) ![2]usize {
    // This algorithm WON'T work for 0 elements.
    std.debug.assert(nelements != 0);

    // Obtain every divisor of nelements.
    const divisors = try all_divisors(allocator, nelements);
    defer allocator.free(divisors);

    // Obtain the divisor of the number that is closest to the square root by
    // minimizing the absolute error between this divisor and the square root.
    var closer_div: usize = 1;
    var min_err: usize = std.math.maxInt(usize);
    const sqrt_n = @as(isize, @intCast(floor_sqrt(nelements)));
    for (divisors) |curr_div| {
        const curr_div_s = @as(isize, @intCast(curr_div));
        const curr_err = @abs(curr_div_s - sqrt_n);
        if (curr_err < min_err) {
            min_err = curr_err;
            closer_div = curr_div;
        }
    }

    return [2]usize{ closer_div, nelements / closer_div };
}

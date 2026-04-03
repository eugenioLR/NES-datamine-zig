const std = @import("std");

/// Applies the chosen palette to the indexed tile data
/// Each tile is composed of two 8x8 bit blocks:
/// - The first one indicates the upper bit of the index.
/// - The second one indicates the upper bit of the index.
pub fn apply_colormap(allocator: std.mem.Allocator, indexed_memory: []const u128, colormap: [4]u24) ![]u24 {
    // Preallocate the pixel array
    var pixel_array = try allocator.alloc(u24, 8 * 8 * indexed_memory.len);

    for (0..indexed_memory.len) |tile_idx| {
        const current_tile = indexed_memory[tile_idx];
        for (0..64) |pixel_idx| {
            const cursor = tile_idx * 64 + pixel_idx;

            // extract from each part of the bit string the current 2bit index value.
            const low_shift = @as(u7, @intCast(pixel_idx));
            const high_shift = @as(u7, @intCast(pixel_idx + 64));
            const colormap_idx_aux = (((current_tile >> low_shift) & 0b01) | ((current_tile >> (high_shift - 1)) & 0b10));

            // Use the index to select one of the RGB values.
            const colormap_idx = @as(usize, @intCast(colormap_idx_aux));
            pixel_array[cursor] = colormap[colormap_idx];
        }
    }

    return pixel_array;
}

/// Reorder the pixel array to fit with the width and height chosen.
pub fn rearrange_pixels(allocator: std.mem.Allocator, pixel_array: []u24, width: usize, height: usize) ![]u24 {
    std.debug.assert(pixel_array.len == width * 8 * height * 8);

    const rearanged_pixel_array = try allocator.alloc(u24, pixel_array.len);
    const ntile_w = width;
    const ntile_h = height;
    const img_w = ntile_w * 8;

    for (0..ntile_h) |tile_y| {
        for (0..ntile_w) |tile_x| {
            const tile_idx = tile_y * ntile_w + tile_x;
            for (0..8) |row| {
                for (0..8) |col| {
                    // The source index in the array
                    const src_idx = tile_idx * 64 + row * 8 + col;

                    // The destination index in the array
                    const dst_y = tile_y * 8 + row;
                    // Each tile has the pixels fliped vertically.
                    const flipped_col = 8 - col - 1;
                    const dst_x = tile_x * 8 + flipped_col;
                    const dst_idx = dst_y * img_w + dst_x;
                    rearanged_pixel_array[dst_idx] = pixel_array[src_idx];
                }
            }
        }
    }

    return rearanged_pixel_array;
}

/// Converts an array of type []u24 that is aligned each 4 bytes into a byte array.
pub fn cast_pixel_array(allocator: std.mem.Allocator, pixel_array: []u24) ![]u8 {
    // Preallocate the output array.
    const new_array = try allocator.alloc(u8, pixel_array.len * 3);

    for (0..pixel_array.len) |src_idx| {
        // Each u24 will be converted into 3 bytes, each indicating the RGB value of each pixel.
        const dst_idx = src_idx * 3;
        new_array[dst_idx] = @as(u8, @intCast((pixel_array[src_idx] & 0xFF0000) >> 16));
        new_array[dst_idx + 1] = @as(u8, @intCast((pixel_array[src_idx] & 0x00FF00) >> 8));
        new_array[dst_idx + 2] = @as(u8, @intCast(pixel_array[src_idx] & 0x0000FF));
    }

    return new_array;
}

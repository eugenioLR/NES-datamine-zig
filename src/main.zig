const std = @import("std");

const RomError = error{
    BadHeader,
};

fn floor_sqrt(value: usize) usize {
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

fn all_divisors(allocator: std.mem.Allocator, value: usize) ![]usize {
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

fn square_like_resolution(allocator: std.mem.Allocator, nelements: usize) ![2]usize {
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

fn read_rom(allocator: std.mem.Allocator, rom_path: []const u8) ![]u8 {
    const rom_file = try std.fs.cwd().openFile(rom_path, .{ .mode = .read_only });
    defer rom_file.close();

    const nbytes = try rom_file.getEndPos();
    const rom_content = try rom_file.readToEndAlloc(allocator, nbytes);

    std.debug.print("File headers, from byte 0 to 15:\n", .{});
    std.debug.print("{x} \n\n", .{rom_content[0..0x10]});
    std.debug.print("Magic string:\n", .{});
    std.debug.print("\"{s}\"\n", .{rom_content[0..4]});
    std.debug.print("\n", .{});

    if (!(rom_content[0] == 'N' and rom_content[1] == 'E' and rom_content[2] == 'S' and rom_content[3] == 0x1A))
        return error.BadHeader;

    return rom_content;
}

fn apply_colormap(allocator: std.mem.Allocator, indexed_memory: []const u128, colormap: [4]u24) ![]u24 {
    var pixel_array = try allocator.alloc(u24, 8 * 8 * indexed_memory.len);
    for (0..indexed_memory.len) |tile_idx| {
        const current_tile = indexed_memory[tile_idx];
        for (0..64) |pixel_idx| {
            const cursor = tile_idx * 64 + pixel_idx;
            const low_shift = @as(u7, @intCast(pixel_idx));
            const high_shift = @as(u7, @intCast(pixel_idx + 64));
            const colormap_idx_aux = (((current_tile >> low_shift) & 0b01) | ((current_tile >> (high_shift - 1)) & 0b10));
            const colormap_idx = @as(usize, @intCast(colormap_idx_aux));
            pixel_array[cursor] = colormap[colormap_idx];
        }
    }

    return pixel_array;
}

fn rearrange_pixels(allocator: std.mem.Allocator, pixel_array: []u24) ![]u24 {
    const rearanged_pixel_array = try allocator.alloc(u24, pixel_array.len);
    const ntiles = rearanged_pixel_array.len / 64;
    const resolution_arr = try square_like_resolution(allocator, ntiles);
    const ntile_w = resolution_arr[0];
    const ntile_h = resolution_arr[1];
    const img_w = ntile_w * 8;

    for (0..ntile_h) |tile_y| {
        for (0..ntile_w) |tile_x| {
            const tile_idx = tile_y * ntile_w + tile_x;
            for (0..8) |row| {
                for (0..8) |col| {
                    const src_idx = tile_idx * 64 + row * 8 + col;
                    const dst_y = tile_y * 8 + row;
                    const dst_x = tile_x * 8 + col;
                    const dst_idx = dst_y * img_w + dst_x;
                    rearanged_pixel_array[dst_idx] = pixel_array[src_idx];
                }
            }
        }
    }

    return rearanged_pixel_array;
}

pub fn main() !void {
    const allocator = std.heap.page_allocator;

    const palette: [4]u24 = [4]u24{ 0x0000, 0x650018, 0xA62C00, 0xD36B00 };

    const stdout_file = std.fs.File.stdout();
    var buf: [4096]u8 = undefined;
    var stdout_writer = stdout_file.writer(&buf);
    const stdout = &stdout_writer.interface;

    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);

    const rom_path: []const u8 = if (args.len < 2) "./roms/smb.nes" else args[1];

    const rom_content = try read_rom(allocator, rom_path);
    defer allocator.free(rom_content);

    const size_header: u64 = 16;
    const size_PRG: u64 = @as(u64, rom_content[4]) * 16 * 1024;
    const size_CHR: u64 = @as(u64, rom_content[5]) * 8 * 1024;

    // not used, but useful for debug
    const program_rom = rom_content[size_header..(size_header + size_PRG)];
    const character_rom = rom_content[(size_header + size_PRG)..(size_header + size_CHR + size_PRG)];

    std.debug.assert((size_header + size_CHR + size_PRG) == rom_content.len);

    try stdout.print("ROM loaded successfully, size: {}\n", .{rom_content.len});
    std.debug.print("PRG ROM size: {}\n", .{program_rom.len});
    std.debug.print("CHR ROM size: {}\n", .{character_rom.len});
    std.debug.print("\n", .{});

    // We cast the byte array to an array of tiles with size 128 bits (2 bits x 8 rows x 8 columns)
    if (character_rom.len % 16 != 0) {
        @panic("Tiles must have 16 bytes each (2 bits x 8 rows x 8 columns).");
    }
    const aligned_character_rom = @as([]align(16) u8, @alignCast(character_rom));
    const tiled_chr_rom: []u128 = std.mem.bytesAsSlice(u128, aligned_character_rom);

    const ntiles = tiled_chr_rom.len;
    std.debug.print("Number of tiles in CHR ROM: {}\n", .{ntiles});
    std.debug.print("\n", .{});

    const rgb_pixel_array = try apply_colormap(allocator, tiled_chr_rom, palette);

    const rgb_image_array = try rearrange_pixels(allocator, rgb_pixel_array);
    defer allocator.free(rgb_image_array);

    allocator.free(rgb_pixel_array);
    std.debug.print("Bytes used in memory: {}\n", .{rgb_image_array.len * @sizeOf(@TypeOf(rgb_image_array))});
    // while(true) {}
}

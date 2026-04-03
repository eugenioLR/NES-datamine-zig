const std = @import("std");
const zigimg = @import("zigimg");
const flags = @import("flags");
const compute_resolution = @import("compute_resolution.zig");
const pixel_array = @import("pixel_array.zig");

const RomError = error{
    BadHeader,
};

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


const Flags = struct {
    rom_path: [] const u8,
    out_path: [] const u8 = "tile_data.png",
    width: ?usize,
};

pub fn main() !void {
    const allocator = std.heap.page_allocator;

    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);
    const options = flags.parse(args, "trailing", Flags, .{});
    
    const rom_path = options.rom_path;
    const out_path = options.out_path;
    // const rom_path: []const u8 = if (args.len < 2) "./roms/smb.nes" else args[1];


    const palette: [4]u24 = [4]u24{ 0x0000, 0x650018, 0xA62C00, 0xD36B00 };


    const rom_content = try read_rom(allocator, rom_path);
    defer allocator.free(rom_content);

    const size_header: u64 = 16;
    const size_PRG: u64 = @as(u64, rom_content[4]) * 16 * 1024;
    const size_CHR: u64 = @as(u64, rom_content[5]) * 8 * 1024;

    // not used, but useful for debug
    const program_rom = rom_content[size_header..(size_header + size_PRG)];
    const character_rom = rom_content[(size_header + size_PRG)..(size_header + size_CHR + size_PRG)];

    std.debug.assert((size_header + size_CHR + size_PRG) == rom_content.len);

    std.debug.print("ROM loaded successfully.\n", .{});
    std.debug.print("Full ROM size: {} bytes\n", .{rom_content.len});
    std.debug.print("PRG ROM size:  {} bytes\n", .{program_rom.len});
    std.debug.print("CHR ROM size:  {} bytes\n", .{character_rom.len});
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

    const resolution_arr = try compute_resolution.square_like_resolution(allocator, ntiles);
    const tile_width = resolution_arr[0];
    const tile_height = resolution_arr[1];
    const rgb_pixel_array: []u24 = try pixel_array.apply_colormap(allocator, tiled_chr_rom, palette);
    defer allocator.free(rgb_pixel_array);
    const rgb_image_array: []u24 = try pixel_array.rearrange_pixels(allocator, rgb_pixel_array, tile_width, tile_height);
    defer allocator.free(rgb_image_array);

    std.debug.print("Number of pixels: {}\n", .{rgb_image_array.len});
    std.debug.print("Size taken by image data: {} bytes\n", .{rgb_image_array.len * @sizeOf(u24)});

    const pixel_bytes = try pixel_array.cast_pixel_array(allocator, rgb_image_array);
    std.debug.print("Number of bytes: {} bytes\n", .{pixel_bytes.len});
    std.debug.print("Size taken by image data as bytes: {} bytes\n", .{pixel_bytes.len * @sizeOf(u8)});

    std.debug.assert(pixel_bytes.len % 3 == 0);
    std.debug.assert(pixel_bytes.len == tile_width * 8 * tile_height * 8 * 3);
    var image = try zigimg.Image.fromRawPixels(allocator, tile_width * 8, tile_height * 8, pixel_bytes, .rgb24);
    defer image.deinit(allocator);

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    try image.writeToFilePath(allocator, out_path, write_buffer[0..], .{ .png = .{} });

    // while(true) {}
}

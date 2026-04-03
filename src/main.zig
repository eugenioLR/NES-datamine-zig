const std = @import("std");
const zigimg = @import("zigimg");
const flags = @import("flags");
const compute_resolution = @import("compute_resolution.zig");
const pixel_array = @import("pixel_array.zig");

const RomError = error{
    BadHeader,
};

/// This function reads the bytes from a .NES file and verifies that
/// the headers are correct.
fn read_rom(allocator: std.mem.Allocator, rom_path: []const u8) ![]u8 {
    // Read file.
    const rom_file = try std.fs.cwd().openFile(rom_path, .{ .mode = .read_only });
    defer rom_file.close();

    // Count the number of bytes.
    const nbytes = try rom_file.getEndPos();

    // Dump the contents of the file to an array.
    const rom_content = try rom_file.readToEndAlloc(allocator, nbytes);

    std.debug.print("File headers, from byte 0 to 15:\n", .{});
    std.debug.print("{x} \n\n", .{rom_content[0..0x10]});
    std.debug.print("Magic string:\n", .{});
    std.debug.print("\"{s}\"\n", .{rom_content[0..4]});
    std.debug.print("\n", .{});

    // Check that the header contains ['N', 'E', 'S', 0x1A] as the first bytes
    if (!(rom_content[0] == 'N' and rom_content[1] == 'E' and rom_content[2] == 'S' and rom_content[3] == 0x1A))
        return error.BadHeader;

    return rom_content;
}

const Flags = struct {
    rom_path: []const u8,
    out_path: []const u8 = "tile_data.png",
    width: ?usize,
};

pub fn main() !void {
    // Declare allocator
    const allocator = std.heap.page_allocator;

    // Declare hardcoded palette
    const palette: [4]u24 = [4]u24{ 0x0000, 0x650018, 0xA62C00, 0xD36B00 };

    // Initialize CLI arguments
    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);

    // Indicate which arguments to look for
    const options = flags.parse(args, "trailing", Flags, .{});

    // Extract necessary arguments
    const rom_path = options.rom_path;
    const out_path = options.out_path;

    // Read contents of the input file
    const rom_content = try read_rom(allocator, rom_path);
    defer allocator.free(rom_content);

    // Calculate size of each part of the file:
    // - The header is 16 bytes (we made sure it was correct in read_rom).
    // - Byte 4 indicates the size of the PRG ROM.
    // - Byte 5 indicates the size of the CHR ROM.
    const size_header: u64 = 16;
    const size_PRG: u64 = @as(u64, rom_content[4]) * 16 * 1024;
    const size_CHR: u64 = @as(u64, rom_content[5]) * 8 * 1024;

    // Slice containing the PRG ROM contents.
    const program_rom = rom_content[size_header..(size_header + size_PRG)];

    // Slice containing the CHR ROM contents.
    const character_rom = rom_content[(size_header + size_PRG)..(size_header + size_CHR + size_PRG)];

    // Make sure the sizes add up.
    std.debug.assert((size_header + size_CHR + size_PRG) == rom_content.len);

    std.debug.print("ROM loaded successfully.\n", .{});
    std.debug.print("Full ROM size: {} bytes\n", .{rom_content.len});
    std.debug.print("PRG ROM size:  {} bytes\n", .{program_rom.len});
    std.debug.print("CHR ROM size:  {} bytes\n", .{character_rom.len});
    std.debug.print("\n", .{});

    // We cast the byte array to an array of tiles with size 128 bits:
    // - First, we make sure the byte array is aligned with 16 byte chunks.
    // - Each 128bit integer will contain an entire tile (2 bits x 8 rows x 8 columns).
    if (character_rom.len % 16 != 0) {
        @panic("Tiles must have 16 bytes each (2 bits x 8 rows x 8 columns).");
    }
    const aligned_character_rom = @as([]align(16) u8, @alignCast(character_rom));
    const tiled_chr_rom: []u128 = std.mem.bytesAsSlice(u128, aligned_character_rom);

    // Store the number of tiles in the ROM.
    const ntiles = tiled_chr_rom.len;
    std.debug.print("Number of tiles in CHR ROM: {}\n", .{ntiles});
    std.debug.print("\n", .{});

    // Apply the pallete colors to the indexed tile data.
    const rgb_pixel_array: []u24 = try pixel_array.apply_colormap(allocator, tiled_chr_rom, palette);
    defer allocator.free(rgb_pixel_array);

    // Compute the exact resolution closest to a square.
    const resolution_arr = try compute_resolution.square_like_resolution(allocator, ntiles);
    const tile_width = resolution_arr[0];
    const tile_height = resolution_arr[1];

    // Rearange the pixel data into the resolution we chose.
    const rgb_image_array: []u24 = try pixel_array.rearrange_pixels(allocator, rgb_pixel_array, tile_width, tile_height);
    defer allocator.free(rgb_image_array);

    // Cast teh u24 array to u8 array. We need an auxiliary funcion since u24 are not tightly
    // packed, integers are aligned each 4 bytes leaving the upper most byte as 0.
    const pixel_bytes = try pixel_array.cast_pixel_array(allocator, rgb_image_array);

    // Make sure the sizes and the alignment adds up.
    std.debug.assert(pixel_bytes.len % 3 == 0);
    std.debug.assert(pixel_bytes.len == tile_width * 8 * tile_height * 8 * 3);

    // Convert the raw pixel data into an image.
    var image = try zigimg.Image.fromRawPixels(allocator, tile_width * 8, tile_height * 8, pixel_bytes, .rgb24);
    defer image.deinit(allocator);

    // Write the image as .png
    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    try image.writeToFilePath(allocator, out_path, write_buffer[0..], .{ .png = .{} });

    std.debug.print("Succesfully wrote tile data to file \"{s}\".\n", .{out_path});
}

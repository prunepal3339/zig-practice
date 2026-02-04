const std = @import("std");

const c = @cImport({
    @cInclude("stdio.h");
    @cInclude("spng.h");
});
pub fn main(init: std.process.Init.Minimal) !void {
    var allocator = std.heap.page_allocator;

    var threaded: std.Io.Threaded = .init(allocator, .{ .environ = init.environ });
    const io = threaded.io();

    var stdout_buffer: [4096]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(io, &stdout_buffer);
    const stdout = &stdout_writer.interface;

    //opening the image file.
    const path = "pedro_pascal.png";
    const fd = c.fopen(path, "rb");
    if (fd == null) {
        @panic("File cannot be opened.");
    }
    const ctx = c.spng_ctx_new(0) orelse unreachable;
    _ = c.spng_set_png_file(ctx, @ptrCast(fd));
    var image_header = try get_image_header(ctx);

    const output_size = try calc_output_size(ctx);

    var buffer = try allocator.alloc(u8, output_size);
    @memset(buffer[0..], 0); // zero out the memory.

    _ = try read_data_to_buffer(ctx, buffer);

    try stdout.print("{any}\n", .{buffer[0..12]});
    try stdout.flush();

    _ = try apply_image_filter(buffer);

    try write_image_from_buffer(&image_header, buffer[0..]);

    if (c.fclose(fd) != 0) {
        @panic("Could not close the file.");
    }
}
fn get_image_header(ctx: *c.spng_ctx) !c.spng_ihdr {
    var image_header: c.spng_ihdr = undefined;
    if (c.spng_get_ihdr(ctx, &image_header) != 0) {
        return error.CouldNotGetImageHeader;
    }
    return image_header;
}
fn calc_output_size(ctx: *c.spng_ctx) !usize {
    var output_size: usize = 0;
    const status = c.spng_decoded_image_size(ctx, c.SPNG_FMT_RGBA8, &output_size);
    if (status != 0) {
        return error.CouldNotCalcOutputSize;
    }
    return output_size;
}
fn read_data_to_buffer(ctx: *c.spng_ctx, buffer: []u8) !void {
    const status = c.spng_decode_image(ctx, buffer.ptr, buffer.len, c.SPNG_FMT_RGBA8, 0);
    if (status != 0) {
        return error.CouldNotDecodeImage;
    }
}
fn apply_image_filter(buffer: []u8) !void {
    const len = buffer.len;

    const rf = 0.2126;
    const gf = 0.7152;
    const bf = 0.0722;

    var index: usize = 0;

    while (index < len) {
        const r: f16 = @floatFromInt(buffer[index]);
        const g: f16 = @floatFromInt(buffer[index + 1]);
        const b: f16 = @floatFromInt(buffer[index + 2]);
        const linear: f16 = rf * r + gf * g + bf * b;
        buffer[index] = @intFromFloat(linear);
        buffer[index + 1] = @intFromFloat(linear);
        buffer[index + 2] = @intFromFloat(linear);

        index += 4;
    }
}
fn write_image_from_buffer(image_header: *c.spng_ihdr, buffer: []u8) !void {
    const path = "pedro_pascal_grayscaled.png";
    const fd = c.fopen(path, "wb");
    if (fd == null) {
        return error.CouldNotOpenFile;
    }
    const ctx = c.spng_ctx_new(c.SPNG_CTX_ENCODER) orelse unreachable;
    defer c.spng_ctx_free(ctx);

    _ = c.spng_set_png_file(ctx, @ptrCast(fd));
    _ = c.spng_set_ihdr(ctx, image_header);

    const encode_status = c.spng_encode_image(ctx, buffer.ptr, buffer.len, c.SPNG_FMT_PNG, c.SPNG_ENCODE_FINALIZE);
    if (encode_status != 0) {
        _ = c.printf("Encode status:%d %s\n", encode_status, c.spng_strerror(encode_status));
        return error.CouldNotEncodeImage;
    }
    if (c.fclose(fd) != 0) {
        return error.CouldNotCloseFileDescriptor;
    }
}

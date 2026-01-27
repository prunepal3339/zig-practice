const std = @import("std");
pub const Base64 = struct {
    _table: *const [64:0]u8,
    pub fn init() Base64 {
        const upper = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
        const lower = "abcdefghijklmnopqrstuvwxyz";
        const numbers = "0123456789";
        const extras = "+/";
        return Base64{ ._table = upper ++ lower ++ numbers ++ extras };
    }
    pub fn _char_at(self: Base64, index: usize) u8 {
        return self._table[index];
    }
    pub fn encode(self: Base64, allocator: std.mem.Allocator, input: []const u8) ![]const u8 {
        if (input.len == 0) {
            return ""; //for empty string, return empty string,..
        }
        const n_out = try _calc_encode_length(input);

        const output = try allocator.alloc(u8, n_out);
        var i: u64 = 0;
        var o: u64 = 0;
        while (i < input.len) {
            output[o] = (input[i] >> 2);
            output[o + 1] = ((input[i] & 0x03) << 4) | if (i + 1 < input.len) (input[i + 1] >> 4) else 0;
            output[o + 2] = if (i + 1 < input.len) ((input[i + 1] & 0x0f) << 2) | if (i + 2 < input.len) (input[i + 2] >> 6) else 0 else 0;
            output[o + 3] = if (i + 2 < input.len) (input[i + 2] & 0x3f) else 0;
            i += 3;
            o += 4;
        }
        for (output, 0..output.len) |idx, at| {
            output[at] = self._char_at(idx);
        }
        const rem = input.len % 3;
        if (rem == 1) {
            output[n_out - 1] = '=';
            output[n_out - 2] = '=';
        }
        if (rem == 2) {
            output[n_out - 1] = '=';
        }
        return output;
    }
    fn _char_index(self: Base64, ch: u8) !u8 {
        if (ch == '=') return 64; // internally used by decoder to ignore padding.
        for (self._table, 0..) |item, idx| {
            if (item == ch) {
                return @as(u8, @intCast(idx));
            }
        }
        return error.UnsupportedCharacter;
    }
    pub fn decode(self: Base64, allocator: std.mem.Allocator, input: []const u8) ![]const u8 {
        if (input.len == 0) {
            return "";
        }
        const n_out = try _calc_decode_length(input);

        const output = try allocator.alloc(u8, n_out);
        errdefer allocator.free(output);
        var buf = [_]u8{ 0, 0, 0, 0 };
        var count: u8 = 0;
        var o: usize = 0;
        for (input) |ch| {
            const idx = try self._char_index(ch);
            buf[count] = idx;
            count += 1;
            if (count == 4) {
                output[o] = (buf[0] << 2) | (buf[1] >> 4);
                if (buf[2] != 64) output[o + 1] = (buf[1] << 4) | (buf[2] >> 2);
                if (buf[3] != 64) output[o + 2] = (buf[2] << 6) | buf[3];
                o += 3;
                count = 0;
            }
        }

        return output;
    }
};

fn _calc_encode_length(input: []const u8) !usize {
    return try std.math.mul(usize, try std.math.divCeil(usize, input.len, 3), 4);
}

fn _calc_decode_length(input: []const u8) !usize {
    //Base64 encoded text must be multiple of 4 bytes.
    if (input.len % 4 != 0) {
        return error.InvalidBase64Length;
    }
    var decoded_len = try std.math.mul(usize, try std.math.divFloor(usize, input.len, 4), 3);
    if (input.len >= 1 and input[input.len - 1] == '=') {
        decoded_len -= 1;
    }
    if (input.len >= 2 and input[input.len - 2] == '=') {
        decoded_len -= 1;
    }
    return decoded_len;
}

test "base64 encodes empty string" {
    const base64 = Base64.init();
    const input: []const u8 = "";
    const output = try base64.encode(std.testing.allocator, input);
    defer std.testing.allocator.free(output);

    try std.testing.expectEqualStrings("", output);
}

test "base64 encoded length for known values" {
    const cases = [_]struct {
        input: []const u8,
        expected: usize,
    }{
        .{ .input = "", .expected = 0 },
        .{ .input = "M", .expected = 4 },
        .{ .input = "Ma", .expected = 4 },
        .{ .input = "Man", .expected = 4 },
        .{ .input = "Hello", .expected = 8 },
    };
    for (cases) |case| {
        const out_len = try _calc_encode_length(case.input);
        try std.testing.expectEqual(case.expected, out_len);
    }
}

test "base64 encodes known values" {
    const base64 = Base64.init();

    const cases = [_]struct {
        input: []const u8,
        expected: []const u8,
    }{
        .{ .input = "M", .expected = "TQ==" },
        .{ .input = "Ma", .expected = "TWE=" },
        .{ .input = "Man", .expected = "TWFu" },
        .{ .input = "Hello", .expected = "SGVsbG8=" },
    };

    for (cases) |case| {
        const out = try base64.encode(std.testing.allocator, case.input);
        defer std.testing.allocator.free(out);

        try std.testing.expectEqualStrings(case.expected, out);
    }
}

//test cases for decoding...
test "base64 decodes empty string" {
    const base64 = Base64.init();
    const input: []const u8 = "";
    const output = try base64.decode(std.testing.allocator, input);
    defer std.testing.allocator.free(output);

    try std.testing.expectEqualStrings("", output);
}
test "base64 decoded length for known values" {
    const cases = [_]struct {
        encoded: []const u8,
        expected_len: usize,
    }{
        // empty
        .{ .encoded = "", .expected_len = 0 },
        // padded
        .{ .encoded = "TQ==", .expected_len = 1 }, // "M"
        .{ .encoded = "TWE=", .expected_len = 2 }, // "Ma"
        .{ .encoded = "TWFu", .expected_len = 3 }, // "Man"
        .{ .encoded = "SGVsbG8=", .expected_len = 5 }, // "Hello"
        .{ .encoded = "SGVsbG8h", .expected_len = 6 }, // "Hello!"
    };

    for (cases) |case| {
        const actual = try _calc_decode_length(case.encoded);
        try std.testing.expectEqual(case.expected_len, actual);
    }
}
test "base64 strict decode rejects invalid lengths" {
    const invalid_inputs = [_][]const u8{
        "T", // len = 1
        "TQ", // len = 2
        "TWE", // len = 3
        "ABCDE", // len = 5
    };

    for (invalid_inputs) |input| {
        try std.testing.expectError(
            error.InvalidBase64Length,
            _calc_decode_length(input),
        );
    }
}
test "base64 decodes known values" {
    const base64 = Base64.init();

    const cases = [_]struct {
        input: []const u8,
        expected: []const u8,
    }{
        .{ .input = "", .expected = "" },
        .{ .input = "TQ==", .expected = "M" },
        .{ .input = "TWE=", .expected = "Ma" },
        .{ .input = "TWFu", .expected = "Man" },
        .{ .input = "SGVsbG8=", .expected = "Hello" },
    };

    for (cases) |case| {
        const out = try base64.decode(std.testing.allocator, case.input);
        defer std.testing.allocator.free(out);

        try std.testing.expectEqualStrings(case.expected, out);
    }
}
test "base64 decode rejects unsupported characters" {
    const base64 = Base64.init();
    try std.testing.expectError(
        error.UnsupportedCharacter,
        base64.decode(std.testing.allocator, "SGVsbG8$"),
    ); // no free for errors. <3
}

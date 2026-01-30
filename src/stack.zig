const std = @import("std");

pub fn Stack(comptime T: type) type {
    return struct {
        items: []T,
        length: usize,
        capacity: usize,
        allocator: std.mem.Allocator,

        const Self = @This();
        pub fn init(allocator: std.mem.Allocator, capacity: usize) !Self {
            var buf = try allocator.alloc(T, capacity);
            return .{
                .allocator = allocator,
                .items = buf[0..],
                .capacity = capacity,
                .length = 0,
            };
        }
        pub fn push(self: *Self, value: T) !void {
            if (self.length >= self.capacity) {
                const buf = try self.allocator.alloc(T, 2 * self.capacity);
                @memcpy(
                    buf[0..self.capacity], // copy needs to be on equal length.
                    self.items,
                );
                self.capacity = 2 * self.capacity;
                self.allocator.free(self.items);
                self.items = buf[0..];
            }
            self.items[self.length] = value;
            self.length += 1;
        }
        // pub fn pop(self: *Self) ?T {
        //     if (self.length == 0) return null;
        //     const value = self.items[self.length - 1];
        //     self.items[self.length - 1] = undefined;
        //     self.length -= 1;
        //     return value;
        // }
        pub fn pop(self: *Self) void {
            if (self.length == 0) return;
            self.items[self.length - 1] = undefined;
            self.length -= 1;
        }
        pub fn deinit(self: *Self) void {
            self.allocator.free(self.items);
            self.length = 0;
            self.capacity = 0;
        }
    };
}
test "Stack of type u8: initialization" {
    const stack_u8 = Stack(u8);
    const allocator = std.testing.allocator;
    var stack = try stack_u8.init(allocator, 10);
    defer stack.deinit();
}
test "Stack of type u8: push values within capacity" {
    const stack_u8 = Stack(u8);
    const allocator = std.testing.allocator;
    var stack = try stack_u8.init(allocator, 10);
    defer stack.deinit();

    const name = "purshottam";
    for (name) |ch| {
        try stack.push(ch);
    }
}
test "Stack of type u8: push values more than the capacity" {
    const stack_u8 = Stack(u8);
    const allocator = std.testing.allocator;
    var stack = try stack_u8.init(allocator, 5);
    defer stack.deinit();

    const name = "purshottam";
    for (name) |ch| {
        try stack.push(ch);
    }
}
test "Stack of type u8: pop values" {
    const stack_u8 = Stack(u8);
    const allocator = std.testing.allocator;
    var stack = try stack_u8.init(allocator, 100);
    defer stack.deinit();

    const name = "purshottam";
    for (name) |ch| {
        try stack.push(ch);
    }
    stack.pop();
    stack.pop();
    stack.pop();
    stack.pop();
    stack.pop();
    stack.pop();
    stack.pop();
    stack.pop();
}

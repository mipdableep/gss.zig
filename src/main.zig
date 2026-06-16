const std = @import("std");

const Tokenizer = std.zig.Tokenizer;
const Token = std.zig.Token;

const GssTable = struct {
    path: std.ArrayList(*const []u8),
    value: union(enum) {
        table: *const @This(),
        float: f64,
        string: *const []u8,
        boolean: bool,
    },

    pub fn create_gss_table_from_str(str: *const []u8) @This() {
        _ = str;
        return .{};
    }
};

const GssResult = union(enum) {
    string: *const []u8,
    float: f64,
    bool: bool,
};

fn get_token(tokenizer: Tokenizer, token: Token) []u8 {
    tokenizer.buffer[token.loc.start..token.loc.end];
}

fn expect_tok(expected: Token.Tag, got: Token) void {
    if (expected != got.tag) {
        const msg = "expected ." ++ @tagName(expected) ++ " but got ." ++ @tagName(got.tag);
        @panic(msg);
    }
}

fn get_gss_body(tockenizer: Tokenizer) !void {
    var t: Token = null;
    while (true) {
        t = tockenizer.next();
        expect_tok(.identifier, t);
    }
}

fn parse_gss(gss_file: [:0]u8) !void {
    var tokenizer = Tokenizer.init(gss_file);
    get_gss_body(&tokenizer);
}

pub fn main() !void {
    var dbg_alloc = std.heap.DebugAllocator(.{}){};
    const gpa = dbg_alloc.allocator();
    defer switch (dbg_alloc.deinit()) {
        .leak => |l| {
            std.log.err("{any}", .{l});
        },
        .ok => {},
    };

    const cwd = std.fs.cwd();
    const path = try cwd.realpathAlloc(gpa, ".");
    defer gpa.free(path);

    const gss_file: [:0]u8 = try cwd.readFileAllocOptions(gpa, "./config.gss", 1024 * 1024, null, .of(u8), 0);
    defer gpa.free(gss_file);
}

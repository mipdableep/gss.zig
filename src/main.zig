const std = @import("std");
const GET_IDEN_PRINT = true;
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

fn get_token(tokenizer: *Tokenizer, token: Token) []const u8 {
    return tokenizer.buffer[token.loc.start..token.loc.end];
}

fn expect_tok(expected: Token.Tag, got: Token) void {
    if (expected != got.tag) {
        std.log.err("expected .{s} but got .{s}", .{ @tagName(expected), @tagName(got.tag) });
        @panic("unexpected value");
    }
    std.debug.print(".{s}\n", .{@tagName(got.tag)});
}

fn expect_consume_tok(expected: Token.Tag, tokenizer: *Tokenizer) void {
    expect_tok(expected, tokenizer.next());
}

fn get_consume_iden(tokenizer: *Tokenizer) []const u8 {
    const t: Token = tokenizer.next();
    expect_tok(.identifier, t);

    const t_iden = get_token(tokenizer, t);

    std.debug.print("      └{s}\n", .{t_iden});

    return t_iden;
}

fn get_iden(tokenizer: *Tokenizer, t: Token) []const u8 {
    expect_tok(.identifier, t);

    const t_iden = get_token(tokenizer, t);

    std.debug.print("      └{s}\n", .{t_iden});

    return t_iden;
}

const StringArr = struct {
    arr: std.ArrayList([]const u8) = .{},

    pub fn push_back_string(this: *StringArr, gpa: std.mem.Allocator, str: []const u8) !void {
        const new_str = try gpa.dupe(u8, str);
        try this.arr.ensureUnusedCapacity(gpa, 1);
        const new_str_loc = this.arr.addOneAssumeCapacity();
        new_str_loc.* = new_str;

        std.debug.print("push_back {any}\n", .{this});
    }

    pub fn deinit(this: *StringArr, gpa: std.mem.Allocator) void {
        for (this.arr.items) |str| {
            gpa.free(str);
        }
        this.arr.deinit(gpa);
    }
};

fn get_gss_table_body(tokenizer: *Tokenizer, gpa: std.mem.Allocator, table_path: *StringArr) !void {
    var t: Token = tokenizer.next();
    // fields loop - should end with consuming a comma
    while (t.tag != .r_brace) : (t = tokenizer.next()) {
        const t_iden = get_iden(tokenizer, t);

        expect_consume_tok(.equal, tokenizer);
        t = tokenizer.next();
        switch (t.tag) {
            .l_brace => {
                // handle another table
                try table_path.push_back_string(gpa, t_iden);
                try get_gss_table_body(tokenizer, gpa, table_path);
            },
            .identifier => {
                const res_iden = get_token(tokenizer, t);
                if (std.mem.eql(u8, res_iden, "false")) {
                    //TODO: push false
                    std.debug.print("bool: false\n", .{});
                } else if (std.mem.eql(u8, res_iden, "true")) {
                    //TODO: push true
                    std.debug.print("bool: true\n", .{});
                } else {
                    @panic("unexpected identifier as value");
                }
                expect_consume_tok(.comma, tokenizer);
            },
            .string_literal => {
                const res_str_lit = get_token(tokenizer, t);
                std.debug.print("str_lit: {s}\n", .{res_str_lit});
                //TODO: push str_lit
                expect_consume_tok(.comma, tokenizer);
            },
            .number_literal => {
                const res_num = get_token(tokenizer, t);
                const r = try std.fmt.parseFloat(f32, res_num);
                std.debug.print("num_lit: {}\n", .{r});
                //TODO: push float
                expect_consume_tok(.comma, tokenizer);
            },
            .l_paren => {
                @panic("refrences not yet implemented");
            },
            else => |tag| {
                std.log.err("got .{s} at start of value", .{@tagName(tag)});
                @panic("unexpected token");
            },
        }

        // handle options
    }

    return;
}

fn parse_gss(gss_file: [:0]u8, gpa: std.mem.Allocator) !void {
    var tokenizer = Tokenizer.init(gss_file);

    const t_iden = get_consume_iden(&tokenizer);
    expect_consume_tok(.equal, &tokenizer);
    expect_consume_tok(.l_brace, &tokenizer);

    var arr: StringArr = .{};
    defer arr.deinit(gpa);

    try arr.push_back_string(gpa, t_iden);

    try get_gss_table_body(&tokenizer, gpa, &arr);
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

    try parse_gss(gss_file, gpa);
}

test StringArr {
    var dbg_alloc = std.heap.DebugAllocator(.{}){};
    const gpa = dbg_alloc.allocator();
    var arr: StringArr = .{};
    try arr.push_back_string(gpa, "args1");
    try arr.push_back_string(gpa, "args2");
    try arr.push_back_string(gpa, "args3");
    arr.deinit(gpa);

    try std.testing.expect(dbg_alloc.deinit() == .ok);
}

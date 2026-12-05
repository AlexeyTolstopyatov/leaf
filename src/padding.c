int main(int argc, char ** argv){ char padding[5]; return 0; }

// translate-c 
// pub export fn main(arg_argc: c_int, arg_argv: [*c][*c]u8) c_int {
//     var argc = arg_argc;
//     _ = &argc;
//     var argv = arg_argv;
//     _ = &argv;
//     var padding: [5]u8 = undefined;
//     _ = &padding;
//     return 0;
// }
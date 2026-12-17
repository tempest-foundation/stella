<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Artwork/logo/white.svg">
    <img alt="The Stella Programming Language" src="Artwork/logo/dark.svg" width="35%">
  </picture>
</div>

# The Stella Programming Language

Stella is a general-purpose, compiled systems programming language designed as a modern alternative
to C. It combines low-level control and explicit memory management with modern language features.

This is the main source code repository for Stella. It contains the compiler, standard library,
build system, dynamic loader, bindings, editor integrations, and supporting tools.

```stella
import "std/io.sl";

pub fn main() {
	std.io.print!("Hello, world!\n");
}
```

## Why Stella?

- **Performance:** Native code generation, zero-cost abstractions, and no mandatory garbage
  collector or exception unwinding.
- **Control:** Manual memory management, explicit allocation, configurable data representation, and
  direct access to low-level system facilities.
- **Clarity:** Strong typing, explicit conversions, generics, tagged enums, and pattern matching.
- **Compile-time diagnostics:** Undefined behavior that the compiler can prove is diagnosed at
  compile time. Stella does not impose an ownership model or guarantee memory safety.
- **Interoperability:** C ABI support for integration with existing native libraries and systems.

## Repository Structure

| Directory | Description |
| --- | --- |
| [Compiler](Compiler/) | The Stella compiler (`stellac`). |
| [Standard Library](Standard%20Library/) | The standard library and runtime (`stellalib`). |
| [Standard Library for C](Standard%20Library%20for%20C/) | `libc` wrapper to the standard library (`stellalib-c`). |
| [Build](Build/) | The native build system (`stellabuild`). |
| [Loader](Loader/) | The dynamic loader for Stella binaries. (`ld-stella`) |
| [Bindings](Bindings/) | Language and system bindings. (`stellabind`) |
| [Libraries](Libraries/) | Additional Stella libraries. |
| [Editors](Editors/) | Editor integrations (Mate, Neovim, Zed) and shared Tree-sitter grammar. |
| [Bench](Bench/) | Benchmark harness and workloads. |
| [Style](Style/) | The official style guide and automated linter. |
| [Tools](Tools/) | Repository maintenance scripts. |
| [License](License/) | License texts and exceptions. |
| [Artwork](Artwork/) | Stella logos and visual assets. |

## Development Status

Stella is under active development. The language, standard library, and toolchain may change as the
project evolves. Compatibility between major versions is not guaranteed.

## Contributing

When making changes, follow the [Stella Style Guide](Style/guide.md) and consider their impact on
the rest of the ecosystem. Changes to the compiler that affect other components should include the
corresponding updates.

The [style audit tool](Style/audit.py) can be used to check source code against the project's style
conventions.

## License

See [COPYING.md](COPYING.md) and the [License](License/) directory for details.

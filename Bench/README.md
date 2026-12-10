# Stella-Bench

Stella-Bench builds and runs the same workload with Stella, GCC, and Clang.
The first workload reuses the xorshift64 programs in `Examples/`. It runs
500,000,000 iterations from a fixed nonzero seed and prints the wrapping
64-bit checksum. The manifest records the seed, shifts, multiplier, iteration
count, and expected checksum.

## Run and record

Use Python 3.11 or newer, GCC, Clang, and a working `stellac` installation
with the Stella standard library. By default, the compilers are found on
`PATH`. Run from the project root:

```sh
python3 Bench/bench.py > xorshift.json
```

`Examples/run.sh` invokes the same harness. To check an alternate compiler with
a shorter run:

```sh
python3 Bench/bench.py --compiler stella=./Compiler/build/stellac \
    --warmups 1 --repetitions 2 > xorshift-smoke.json
```

The default is two warmup rounds and seven measured rounds, with a 60-second
timeout per command. Each round runs all three implementations serially and
the starting implementation rotates on every round. Every execution must exit
successfully and match the expected stdout byte for byte. Fresh temporary
builds are used for each invocation. Compilation and warmups are excluded
from the samples. Timing is elapsed wall time for each subprocess, including
startup and captured output. The runner fixes the locale to `C` and inherits
the rest of the environment.

The native CPU flags select instructions for the host. Compare results from the
same machine under comparable load and with the same manifest, toolchain
configuration, and run settings. The two C drivers receive the same options.
Stella uses its own optimization setting.

## JSON report

A successful invocation writes one JSON object to stdout. Errors go to stderr
and exit nonzero. Schema version 1 records the workload, manifest and harness
hashes, declared inputs and file hashes, host details, effective run settings,
and round order. For each implementation it records the build and run argument
vectors, compiler and executable hashes, the version banner when configured,
and raw samples plus minimum, median, and maximum in nanoseconds. The hashes
identify the recorded files. Transitive dependencies such as the installed
standard library and system linker must also match to reproduce a toolchain.
Paths under the temporary build directory describe the invocation that ran.

## Add a workload

Copy the xorshift manifest and pass your new TOML file as the first positional
argument. Each manifest describes one comparison:

- Set the workload name, description, timing defaults, and expected stdout.
  List the repo-relative source and fixture paths in `files` so they are hashed.
- Declare the input parameters in `[inputs]` for the report. The program or
  its command-line arguments supply the actual input. Update both when changing
  a fixed input.
- Give each implementation a `build` argument vector. Replace the path to the
  output executable with `{exe}`. Commands execute from the project root
  without a shell. An optional `version` argument vector queries the driver.
- Set common runtime `arguments` and override them in an implementation table
  if the drivers take different arguments. Runtime arguments can use `{work}`
  for an implementation-specific temporary output directory.

For a libc-free comparison, declare the freestanding compile and link flags
and the workload's startup sources in the manifest. For POSIX/C23 workloads,
declare the language mode, feature-test macros, and library flags. For a
compiler-from-spec comparison, build each compiler or benchmark driver as the
executable, list the common spec and fixture as inputs, and pass the fixture
and a temporary output path as runtime arguments. A driver can emit a stable
checksum when correctness depends on the generated artifact.

#!/usr/bin/env python3

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import shlex
import shutil
import statistics
import subprocess
import sys
import tempfile
import time
import tomllib


BENCH = Path(__file__).resolve().parent
ROOT = BENCH.parent


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def command(argv, timeout, env):
    start = time.perf_counter_ns()
    try:
        result = subprocess.run(
            argv, cwd=ROOT, env=env, stdin=subprocess.DEVNULL,
            capture_output=True, timeout=timeout, check=True,
        )
    except subprocess.TimeoutExpired as error:
        raise ValueError(f"{shlex.join(argv)} timed out after {timeout}s") from error
    except subprocess.CalledProcessError as error:
        details = (error.stderr or error.stdout).decode(errors="replace").strip()
        raise ValueError(f"{shlex.join(argv)} exited with {error.returncode}: {details}") from error
    return result.stdout, time.perf_counter_ns() - start


def machine():
    info = {
        "system": platform.system(),
        "release": platform.release(),
        "architecture": platform.machine(),
        "cpu": platform.processor(),
        "python": platform.python_version(),
    }
    if hasattr(os, "sched_getaffinity"):
        info["cpu_affinity"] = sorted(os.sched_getaffinity(0))
    cpuinfo = Path("/proc/cpuinfo")
    if cpuinfo.is_file():
        for line in cpuinfo.read_text().splitlines():
            key, _, value = line.partition(":")
            if key.strip() in {"model name", "Hardware"}:
                info["cpu"] = value.strip()
                break
    return info


def benchmark(manifest, args):
    with manifest.open("rb") as stream:
        workload = tomllib.load(stream)

    warmups = workload["warmups"] if args.warmups is None else args.warmups
    repetitions = workload["repetitions"] if args.repetitions is None else args.repetitions
    timeout = workload["timeout_seconds"]
    if warmups < 0 or repetitions < 1 or timeout <= 0:
        raise ValueError("warmups must be nonnegative, repetitions and timeout must be positive")

    implementations = workload["implementations"]
    if not implementations:
        raise ValueError("workload must define at least one implementation")
    overrides = dict(args.compiler)
    if overrides.keys() - implementations.keys():
        raise ValueError(f"unknown compiler overrides: {sorted(overrides.keys() - implementations.keys())}")

    expected = workload["expected_stdout"].encode("utf-8")
    env = {**os.environ, "LC_ALL": "C"}
    report = {
        "schema_version": 1,
        "started_at_utc": datetime.now(timezone.utc).isoformat(),
        "workload": workload["name"],
        "description": workload["description"],
        "manifest_sha256": sha256(manifest),
        "harness_sha256": sha256(Path(__file__).resolve()),
        "inputs": workload["inputs"],
        "arguments": workload["arguments"],
        "expected_stdout": workload["expected_stdout"],
        "files_sha256": {name: sha256(ROOT / name) for name in workload["files"]},
        "machine": machine(),
        "settings": {
            "warmups": warmups,
            "repetitions": repetitions,
            "timeout_seconds": timeout,
            "working_directory": str(ROOT),
            "locale": env["LC_ALL"],
            "timer": "perf_counter_ns",
        },
        "implementations": {},
        "rounds": {"warmup": [], "measurement": []},
    }

    with tempfile.TemporaryDirectory(prefix="stella-bench-") as directory:
        results = report["implementations"]
        for index, (name, config) in enumerate(implementations.items()):
            work = Path(directory) / str(index)
            work.mkdir()
            executable = work / "benchmark"
            tool = overrides.get(name, config["build"][0])
            compiler = shutil.which(tool)
            if compiler is None:
                raise ValueError(f"{name}: compiler not found: {tool}")
            # Preserve driver names such as clang++ while making the path explicit.
            compiler = os.path.abspath(compiler)
            build = [compiler, *(arg.replace("{exe}", str(executable)) for arg in config["build"][1:])]
            arguments = config.get("arguments", workload["arguments"])
            run = [str(executable), *(arg.replace("{work}", str(work)) for arg in arguments)]
            version = None
            if "version" in config:
                stdout, _ = command([compiler, *config["version"]], timeout, env)
                version = stdout.decode(errors="replace").strip()
            command(build, timeout, env)
            results[name] = {
                "compiler_sha256": sha256(Path(compiler)),
                "compiler_version": version,
                "build_command": build,
                "run_command": run,
                "executable_sha256": sha256(executable),
                "samples_ns": [],
            }

        names = list(results)
        for phase, count, offset in (
            ("warmup", warmups, 0),
            ("measurement", repetitions, warmups),
        ):
            for round_number in range(count):
                first = (offset + round_number) % len(names)
                order = names[first:] + names[:first]
                report["rounds"][phase].append(order)
                for name in order:
                    result = results[name]
                    stdout, duration = command(result["run_command"], timeout, env)
                    if stdout != expected:
                        raise ValueError(
                            f"{name} {phase} round {round_number + 1}: "
                            f"expected stdout {expected!r}, got {stdout[:256]!r}"
                        )
                    if phase == "measurement":
                        result["samples_ns"].append(duration)

        for result in results.values():
            samples = result["samples_ns"]
            result["summary_ns"] = {
                "min": min(samples),
                "median": statistics.median(samples),
                "max": max(samples),
            }

    return report


def compiler_override(value):
    name, separator, path = value.partition("=")
    if not separator or not name or not path:
        raise argparse.ArgumentTypeError("use IMPLEMENTATION=EXECUTABLE")
    return name, path


def main():
    parser = argparse.ArgumentParser(description="Build, verify, and time a Stella-Bench workload.")
    parser.add_argument("manifest", nargs="?", type=Path, default=BENCH / "workloads/xorshift.toml")
    parser.add_argument("--warmups", type=int, help="override warmup rounds")
    parser.add_argument("--repetitions", type=int, help="override measured rounds")
    parser.add_argument("--compiler", action="append", type=compiler_override, default=[],
                        metavar="IMPLEMENTATION=EXECUTABLE")
    args = parser.parse_args()

    try:
        report = benchmark(args.manifest, args)
    except (OSError, ValueError, KeyError, TypeError, IndexError) as error:
        parser.exit(1, f"stella-bench: {error}\n")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()

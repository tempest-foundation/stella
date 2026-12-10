# Stella - Agent Guidelines

- **No backwards compatibility**: Stella is not public, so backwards compatibility is unnecessary. Do not add legacy shims, deprecation layers, or compatibility workarounds.
- **No hard-coding**: Do not hard-code special-case rules, magic symbol names (e.g., `main`), or ad-hoc overrides; implement general, uniform rules instead.
- **Fix root causes, never work around bugs**: If something is broken, fix it rather than working around it. Stop any current work, explicitly inform the user what is broken, and ask for permission before applying the fix. For example, if a Standard Library implementation fails due to a compiler bug, stop work on the Standard Library, report the compiler bug to the user, ask for permission to fix it, and only after approval fix the compiler and resume the original task.
- **Fix every issue, never leave bugs unfixed**: Do not leave discovered bugs, failures, or broken edge cases unfixed or deferred as "known limitations." Every issue encountered must be resolved (with user permission when outside the original scope).
- **Quality over speed**: Always write robust, fast, and efficient code. Do not sacrifice correctness, robustness, or efficiency for velocity of changes.
- **Flexibility**: Design general, extensible solutions that adapt cleanly to arbitrary counts, types, and valid variations rather than fixed-size or narrow assumptions.
- **Use timeouts for unsafe commands**: Wrap commands that could hang or enter an infinite loop (such as running compiled binaries, tests, or unbounded processes) with `timeout` (e.g., `timeout <seconds> <command>`). Routine bounded commands (such as `ls`, `storm`, `rg`, or file inspection) do not need `timeout`.
- **Check against Style/guide.md and Style/audit.py**: Always review your changes against `Style/guide.md` and run `python3 Style/audit.py <paths>` on modified `.sl` files or directories after completing work.

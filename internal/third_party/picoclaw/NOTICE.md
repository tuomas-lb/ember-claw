# Vendored: picoclaw

This directory is a partial copy of [sipeed/picoclaw](https://github.com/sipeed/picoclaw),
MIT licensed (see `LICENSE`, copied unchanged).

- **Upstream version:** `v0.2.3`, commit `12c01327dd77ffcd4a7409bf9a0174a7169058d8`
  (the Go module `github.com/sipeed/picoclaw@v0.2.3`).
- **Vendored on:** 2026-12-14.
- **Why:** govulncheck reports GO-2026-5867 and GO-2026-5187 against the whole picoclaw
  module and no upstream release fixes them (v0.3.x is still listed as affected). A copy we
  own lets us patch them.

## What was copied

Only the `pkg/...` packages ember-claw builds (directly or transitively), with upstream
`_test.go` files left out. picoclaw's `cmd/` and `web/` trees (CLI, Web Launcher) are not
included. Import paths were rewritten from `github.com/sipeed/picoclaw/` to
`github.com/tuomas-lb/ember-claw/internal/third_party/picoclaw/`. No other upstream code was
changed except as listed below; every change is marked with an `ember-claw` comment.

To refresh: copy the same packages from a newer tag, rewrite imports, re-apply the patches
below, and keep both regression tests passing.

## Changes

1. **GO-2026-5867** (CVE-2026-36045, GHSA-cv2p-68f4-f4pw), OS command injection through
   ExecTool's incomplete denylist. `pkg/tools/shell.go`:
   - New deny patterns for inline-code execution: `sh`/`bash`/`zsh`/... `-c`, pipes,
     here-strings or redirects into a shell (any path, e.g. `| /bin/sh`), interpreter
     one-liners (`python -c`, `perl -e`, `ruby -e`, `node -e`, `php -r`, `lua -e`,
     `deno|bun eval`, piping into an interpreter), `awk ... system(`, process
     substitution, ANSI-C quoting `$'...'`, `$IFS`, and `chmod +x`.
   - `guardCommand` also checks a copy of the command with quotes and backslashes removed,
     so `b''ash -c` or `ba\sh -c` are caught.
   - Effect: with `tools.exec.enable_deny_patterns` on (picoclaw's default), commands such
     as `sh -c '...'` are now refused. With deny patterns off, nothing changes.
   - Regression test: `pkg/tools/shell_guard_cve_test.go`.
2. **GO-2026-5187** (CVE-2026-6987, GHSA-6r3x-h84w-fhxx), command injection through the
   unauthenticated Web Launcher management plane (`POST /api/gateway/restart` after a config
   rewrite). The vulnerable code is in upstream's `web/backend`, which is not vendored, and
   v0.2.3's `pkg/` has no process hooks. Regression test `vendor_guard_test.go` fails if the
   launcher or its endpoints come back.
3. **No embedded OAuth client secret.** Upstream `pkg/auth/oauth.go` hard-codes the Google
   OAuth client ID and secret for the `antigravity` provider. They are not copied: the values
   come from `PICOCLAW_ANTIGRAVITY_CLIENT_ID` / `PICOCLAW_ANTIGRAVITY_CLIENT_SECRET`, and
   `pkg/providers/antigravity_provider.go` returns an error naming those variables when a
   token refresh needs them and they are unset. The unused `decodeBase64` helper was removed.

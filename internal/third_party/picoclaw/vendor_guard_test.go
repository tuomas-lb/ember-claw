package picoclaw_test

import (
	"io/fs"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// Regression test for GO-2026-5187 (CVE-2026-6987, GHSA-6r3x-h84w-fhxx).
//
// Upstream picoclaw's Web Launcher management plane (web/backend) serves an
// unauthenticated HTTP API that can rewrite config.json and then restart the
// gateway with POST /api/gateway/restart, which runs commands taken from that
// config: remote command injection. ember-claw never used the launcher, so the
// vendored copy leaves web/ and cmd/ out on purpose. This test fails if a later
// re-vendor or edit brings that management plane (or its process hooks) back.
func TestVendoredTreeHasNoLauncherManagementPlane_GO_2026_5187(t *testing.T) {
	for _, dir := range []string{"web", "cmd"} {
		if _, err := os.Stat(dir); err == nil {
			t.Errorf("vendored picoclaw contains %s/: the launcher management plane must not be vendored", dir)
		}
	}

	forbidden := []string{
		"/api/gateway",  // launcher gateway start/stop/restart endpoints
		"/api/config",   // launcher config read/write endpoints
		"picoclaw/web/", // any import of the launcher packages
		"handleGatewayRestart",
		"ProcessHook", // config-driven process hooks (picoclaw >= 0.2.4)
	}
	err := filepath.WalkDir(".", func(path string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if d.IsDir() || !strings.HasSuffix(path, ".go") || strings.HasSuffix(path, "_test.go") {
			return nil
		}
		b, err := os.ReadFile(path)
		if err != nil {
			return err
		}
		for _, s := range forbidden {
			if strings.Contains(string(b), s) {
				t.Errorf("%s contains %q: launcher management-plane code must not be vendored", path, s)
			}
		}
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}
}

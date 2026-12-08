package main

import (
	"os"
	"strings"
	"testing"

	wm "ryoku-wm"
)

// Every test in this package renders against a box that has every optional
// program, so a runner without Rashin cannot change what the fixtures expect.
func TestMain(m *testing.M) {
	hasProgram = func(string) bool { return true }
	os.Exit(m.Run())
}

func withoutProgram(t *testing.T, name string) {
	t.Helper()
	prev := hasProgram
	hasProgram = func(p string) bool { return p != name }
	t.Cleanup(func() { hasProgram = prev })
}

func TestRemovedAgentRows(t *testing.T) {
	for _, c := range wm.ShippedBinds() {
		if c.ID == "shell.ask" || c.ID == "shell.rashin" {
			t.Fatalf("removed binding: %s", c.ID)
		}
	}
	if got := string(renderRebinds(Overrides{})); strings.Contains(got, "= false") {
		t.Fatalf("unexpected disabled bind: %s", got)
	}
}

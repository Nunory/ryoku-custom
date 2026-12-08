package main

import (
	"os"
	"strings"
	"testing"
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

func TestRemovedAgentBinds(t *testing.T) {
	kdl, _ := genBinds(loadStore(""))
	if strings.Contains(kdl, "ryoku-rashin") || strings.Contains(kdl, "rashin-app") || strings.Contains(kdl, "ryoku-shell ask\"") {
		t.Fatal("agent binding still emitted")
	}
}

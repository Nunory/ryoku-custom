package main

import (
	"os"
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

func composedValues(s wayfireStore) map[string]string {
	d := &iniDoc{}
	applyBinds(d, s)
	out := map[string]string{}
	for _, section := range d.sections {
		for _, key := range section.keys {
			out[section.name+"."+key.name] = key.value
		}
	}
	return out
}

func TestRemovedAgentBinds(t *testing.T) {
	got := composedValues(defaultStore())
	for _, key := range []string{"command.binding_shell_ask", "command.command_shell_ask", "command.binding_shell_rashin", "command.command_shell_rashin"} {
		if _, ok := got[key]; ok {
			t.Fatalf("removed binding: %s", key)
		}
	}
}

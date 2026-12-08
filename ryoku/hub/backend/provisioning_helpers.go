package main

import (
	"bufio"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

// privileged runs a ryoku-host verb as root through pkexec, so the polkit agent
// asks for the password the way every other privileged Hub action does. Its
// output goes to stderr: stdout is the page's JSON channel.
func privileged(args ...string) error {
	cmd := exec.Command("pkexec", append([]string{"ryoku-host"}, args...)...)
	cmd.Stdout, cmd.Stderr = os.Stderr, os.Stderr
	if err := cmd.Run(); err != nil {
		var exit *exec.ExitError
		if errors.As(err, &exit) && (exit.ExitCode() == 126 || exit.ExitCode() == 127) {
			return fmt.Errorf("the password prompt was dismissed")
		}
		return fmt.Errorf("ryoku-host %s: %w", strings.Join(args, " "), err)
	}
	return nil
}

// recordProvisioned appends a package name to the doctor's deliver-once ledger
// (one name per line), so a package that is absent afterwards reads as the
// user's removal and is never reinstalled by a later update.
func recordProvisioned(pkg string) error {
	path := filepath.Join(stateHome(), "ryoku", "provisioned")
	if f, err := os.Open(path); err == nil {
		scanner := bufio.NewScanner(f)
		for scanner.Scan() {
			if strings.TrimSpace(scanner.Text()) == pkg {
				f.Close()
				return nil
			}
		}
		f.Close()
	}
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return err
	}
	f, err := os.OpenFile(path, os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o644)
	if err != nil {
		return err
	}
	defer f.Close()
	_, err = f.WriteString(pkg + "\n")
	return err
}

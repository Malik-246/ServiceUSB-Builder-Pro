//go:build !windows

package main

func brandedPowerShell(dir, ps string) string { return ps }

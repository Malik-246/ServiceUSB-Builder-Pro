//go:build !windows

package main

import (
	"fmt"
	"syscall"
)

// Заглушки для проверки логики обновления на Linux/macOS.
func notifyShellIconChange()                         {}
func setAppUserModelID(_ string)                     {}
func message(title, text string)                     { fmt.Println(title+":", text) }
func isAdmin() bool                                  { return true }
func relaunchAsAdmin(exe, dir string, args []string) {}
func hiddenAttr() *syscall.SysProcAttr               { return nil }

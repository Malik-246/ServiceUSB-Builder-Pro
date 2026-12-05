//go:build windows

package main

import (
	"strings"
	"syscall"
	"unsafe"
)

var (
	shell32     = syscall.NewLazyDLL("shell32.dll")
	user32      = syscall.NewLazyDLL("user32.dll")
	shellExe    = shell32.NewProc("ShellExecuteW")
	shNotify    = shell32.NewProc("SHChangeNotify")
	setAppModel = shell32.NewProc("SetCurrentProcessExplicitAppUserModelID")
	msgBox      = user32.NewProc("MessageBoxW")
)

func u16(s string) *uint16 { p, _ := syscall.UTF16PtrFromString(s); return p }

func notifyShellIconChange() {
	shNotify.Call(0x08000000, 0, 0, 0)
}

func setAppUserModelID(id string) {
	if id != "" {
		setAppModel.Call(uintptr(unsafe.Pointer(u16(id))))
	}
}

func message(title, text string) {
	msgBox.Call(0, uintptr(unsafe.Pointer(u16(text))), uintptr(unsafe.Pointer(u16(title))), 0x10)
}

func isAdmin() bool {
	var tok syscall.Token
	p, _ := syscall.GetCurrentProcess()
	if syscall.OpenProcessToken(p, syscall.TOKEN_QUERY, &tok) != nil {
		return false
	}
	defer tok.Close()
	var elev, n uint32
	if syscall.GetTokenInformation(tok, 20, (*byte)(unsafe.Pointer(&elev)), 4, &n) != nil {
		return false
	}
	return elev != 0
}

func quoteWinArg(s string) string {
	if s == "" || strings.ContainsAny(s, " \t\"") {
		return `"` + strings.ReplaceAll(s, `"`, `\"`) + `"`
	}
	return s
}

func relaunchAsAdmin(exe, dir string, args []string) {
	q := make([]string, len(args))
	for i, a := range args {
		q[i] = quoteWinArg(a)
	}
	shellExe.Call(0, uintptr(unsafe.Pointer(u16("runas"))), uintptr(unsafe.Pointer(u16(exe))),
		uintptr(unsafe.Pointer(u16(strings.Join(q, " ")))), uintptr(unsafe.Pointer(u16(dir))), 1)
}

// CREATE_NO_WINDOW: у GUI нет консоли, а сборка запускается внутри окна программы.
func hiddenAttr() *syscall.SysProcAttr { return &syscall.SysProcAttr{CreationFlags: 0x08000000} }

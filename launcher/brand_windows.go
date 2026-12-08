//go:build windows

package main

import (
	"encoding/binary"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"syscall"
	"unicode/utf16"
	"unsafe"
)

const brandExeName = "ServiceUSB-Studio.exe"

var (
	kernel32        = syscall.NewLazyDLL("kernel32.dll")
	pBeginUpdateRes = kernel32.NewProc("BeginUpdateResourceW")
	pUpdateRes      = kernel32.NewProc("UpdateResourceW")
	pEndUpdateRes   = kernel32.NewProc("EndUpdateResourceW")
	pLoadLibraryEx  = kernel32.NewProc("LoadLibraryExW")
	pFreeLibrary    = kernel32.NewProc("FreeLibrary")
	pEnumResLangs   = kernel32.NewProc("EnumResourceLanguagesW")
)

// brandedPowerShell делает копию powershell.exe с собственным именем и описанием,
// чтобы в диспетчере задач приложение называлось «ServiceUSB Studio PRO», а не «Windows PowerShell».
// При любой ошибке возвращает исходный путь — запуск не ломается.
func brandedPowerShell(dir, ps string) (res string) {
	res = ps
	defer func() { _ = recover() }()
	st, err := os.Stat(ps)
	if err != nil {
		return
	}
	dst := filepath.Join(dir, brandExeName)
	marker := dst + ".src"
	want := fmt.Sprintf("%d|%d|v2", st.Size(), st.ModTime().Unix())
	if cur, err := os.ReadFile(marker); err == nil && string(cur) == want {
		if _, err := os.Stat(dst); err == nil {
			return dst
		}
	}
	tmp := dst + ".new"
	if err := copyFile(ps, tmp); err != nil {
		if _, e := os.Stat(dst); e == nil {
			return dst
		}
		return
	}
	if err := patchVersionInfo(tmp); err != nil {
		os.Remove(tmp)
		return
	}
	os.Remove(dst)
	if err := os.Rename(tmp, dst); err != nil {
		os.Remove(tmp)
		if _, e := os.Stat(dst); e == nil {
			return dst
		}
		return
	}
	_ = os.WriteFile(marker, []byte(want), 0o644)
	return dst
}

func copyFile(src, dst string) error {
	in, err := os.Open(src)
	if err != nil {
		return err
	}
	defer in.Close()
	out, err := os.Create(dst)
	if err != nil {
		return err
	}
	if _, err := io.Copy(out, in); err != nil {
		out.Close()
		return err
	}
	return out.Close()
}

type vbuf struct{ b []byte }

func (v *vbuf) align() {
	for len(v.b)%4 != 0 {
		v.b = append(v.b, 0)
	}
}
func (v *vbuf) w16(x uint16) { v.b = binary.LittleEndian.AppendUint16(v.b, x) }
func (v *vbuf) w32(x uint32) { v.b = binary.LittleEndian.AppendUint32(v.b, x) }
func (v *vbuf) wstr(s string) {
	for _, c := range utf16.Encode([]rune(s)) {
		v.w16(c)
	}
	v.w16(0)
}

// node: wLength, wValueLength, wType, key, padding, value, children
func node(valueLen uint16, typ uint16, key string, value []byte, children []byte) []byte {
	v := &vbuf{}
	v.w16(0)
	v.w16(valueLen)
	v.w16(typ)
	v.wstr(key)
	v.align()
	v.b = append(v.b, value...)
	if len(children) > 0 {
		v.align()
		v.b = append(v.b, children...)
	}
	binary.LittleEndian.PutUint16(v.b[0:2], uint16(len(v.b)))
	return v.b
}

func strEntry(key, val string) []byte {
	vv := &vbuf{}
	vv.wstr(val)
	n := node(uint16(len(utf16.Encode([]rune(val)))+1), 1, key, vv.b, nil)
	for len(n)%4 != 0 {
		n = append(n, 0)
	}
	return n
}

func buildVersionBlob() []byte {
	fixed := &vbuf{}
	fixed.w32(0xFEEF04BD)
	fixed.w32(0x00010000)
	fixed.w32(0x00020000) // FileVersion 2.0.0.0
	fixed.w32(0)
	fixed.w32(0x00020000) // ProductVersion
	fixed.w32(0)
	fixed.w32(0x3F)
	fixed.w32(0)
	fixed.w32(0x00040004) // VOS_NT_WINDOWS32
	fixed.w32(0x1)        // VFT_APP
	fixed.w32(0)
	fixed.w32(0)
	fixed.w32(0)

	var strs []byte
	for _, kv := range [][2]string{
		{"CompanyName", "ServiceUSB"},
		{"FileDescription", "ServiceUSB Studio PRO"},
		{"FileVersion", "2.0.0.0"},
		{"InternalName", "ServiceUSB-Studio"},
		{"OriginalFilename", brandExeName},
		{"ProductName", "ServiceUSB Studio PRO"},
		{"ProductVersion", "2.0.0.0"},
	} {
		strs = append(strs, strEntry(kv[0], kv[1])...)
	}
	table := node(0, 1, "040904B0", nil, strs)
	for len(table)%4 != 0 {
		table = append(table, 0)
	}
	sfi := node(0, 1, "StringFileInfo", nil, table)
	for len(sfi)%4 != 0 {
		sfi = append(sfi, 0)
	}
	tr := &vbuf{}
	tr.w32(0x04B00409)
	vr := node(4, 0, "Translation", tr.b, nil)
	for len(vr)%4 != 0 {
		vr = append(vr, 0)
	}
	vfi := node(0, 1, "VarFileInfo", nil, vr)
	children := append(append([]byte{}, sfi...), vfi...)
	return node(uint16(len(fixed.b)), 0, "VS_VERSION_INFO", fixed.b, children)
}

func patchVersionInfo(path string) error {
	blob := buildVersionBlob()
	// какие языки уже есть в ресурсе версии — их заменяем, чтобы не осталось оригинального описания
	langs := []uint16{}
	h, _, _ := pLoadLibraryEx.Call(uintptr(unsafe.Pointer(u16(path))), 0, 0x2 /* LOAD_LIBRARY_AS_DATAFILE */)
	if h != 0 {
		cb := syscall.NewCallback(func(hm, typ, name uintptr, lang uint16, lp uintptr) uintptr {
			langs = append(langs, lang)
			return 1
		})
		pEnumResLangs.Call(h, 16, 1, cb, 0)
		pFreeLibrary.Call(h)
	}
	if len(langs) == 0 {
		langs = []uint16{0x0409}
	}
	hu, _, e := pBeginUpdateRes.Call(uintptr(unsafe.Pointer(u16(path))), 0)
	if hu == 0 {
		return e
	}
	for _, l := range langs {
		r, _, e := pUpdateRes.Call(hu, 16, 1, uintptr(l), uintptr(unsafe.Pointer(&blob[0])), uintptr(len(blob)))
		if r == 0 {
			pEndUpdateRes.Call(hu, 1)
			return e
		}
	}
	r, _, e := pEndUpdateRes.Call(hu, 0)
	if r == 0 {
		return e
	}
	return nil
}

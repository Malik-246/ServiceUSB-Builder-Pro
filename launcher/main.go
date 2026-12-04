package main

import (
	"embed"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

// Подставляются при сборке через -ldflags -X (см. .github/workflows/build-exe.yml)
var (
	repo    = "" // owner/name
	branch  = ""
	subdir  = "" // папка внутри репозитория с .ps1 файлами ("" = корень)
	buildID = "dev"
)

//go:embed all:payload
var payload embed.FS

func main() {
	exe, _ := os.Executable()
	exeDir := filepath.Dir(exe)
	args := os.Args[1:]
	os.Remove(exe + ".old")

	if !isAdmin() {
		relaunchAsAdmin(exe, exeDir, args)
		return
	}
	dir := filepath.Join(exeDir, "ServiceUSB-Builder")
	os.MkdirAll(dir, 0o755)
	logf(dir, "start, build=%s", buildID)
	cfg := loadConfig(exeDir)

	updateOnly := len(args) > 0 && args[0] == "--update-only"

	if cfg.selfUpdateOn() && os.Getenv("SUSB_UPDATED") == "" {
		if ok, err := selfUpdate(cfg, exe); err != nil {
			logf(dir, "self-update: %v", err)
		} else if ok {
			logf(dir, "exe updated, restarting")
			c := exec.Command(exe, args...)
			c.Env = append(os.Environ(), "SUSB_UPDATED=1")
			if c.Start() == nil {
				return
			}
		}
	}

	if _, err := os.Stat(filepath.Join(dir, ".version")); err != nil {
		if err := extractEmbedded(dir); err != nil {
			message("ServiceUSB Builder PRO", "Не удалось распаковать файлы в\n"+dir+"\n\n"+err.Error())
			os.Exit(1)
		}
	}
	if cfg.autoUpdateOn() && cfg.Repo != "" {
		if sha, n, err := updateFiles(cfg, dir); err != nil {
			logf(dir, "update: %v", err)
		} else if n >= 0 {
			logf(dir, "files updated to %s (%d files)", sha, n)
		}
	}
	if updateOnly {
		return
	}

	ps := findPowerShell()
	var cmd *exec.Cmd
	if len(args) > 0 && args[0] == "--console" {
		cmd = exec.Command(ps, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", filepath.Join(dir, "Build-ServiceUSB.ps1"))
		cmd.Stdin, cmd.Stdout, cmd.Stderr = os.Stdin, os.Stdout, os.Stderr
	} else {
		cmd = exec.Command(ps, "-NoProfile", "-STA", "-WindowStyle", "Hidden", "-ExecutionPolicy", "Bypass", "-File", filepath.Join(dir, "ServiceUSB-GUI.ps1"))
		cmd.SysProcAttr = hiddenAttr()
	}
	cmd.Dir = dir
	if err := cmd.Run(); err != nil {
		if ee, ok := err.(*exec.ExitError); ok {
			message("ServiceUSB Builder PRO", "Программа завершилась с ошибкой (код "+itoa(ee.ExitCode())+").")
		} else {
			message("ServiceUSB Builder PRO", "Не удалось запустить PowerShell:\n"+err.Error())
		}
		os.Exit(1)
	}
}

func extractEmbedded(dir string) error {
	return fs.WalkDir(payload, "payload", func(p string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() || d.Name() == ".gitkeep" {
			return err
		}
		rel := strings.TrimPrefix(p, "payload/")
		if strings.HasSuffix(rel, ".bat") {
			return nil
		}
		data, _ := payload.ReadFile(p)
		return writeFile(filepath.Join(dir, filepath.FromSlash(rel)), data, rel == "tools.json")
	})
}

func writeFile(dst string, data []byte, preserve bool) error {
	if preserve {
		if _, err := os.Stat(dst); err == nil {
			return nil
		}
	}
	if err := os.MkdirAll(filepath.Dir(dst), 0o755); err != nil {
		return err
	}
	return os.WriteFile(dst, data, 0o644)
}

func itoa(i int) string {
	if i == 0 {
		return "0"
	}
	neg := i < 0
	if neg {
		i = -i
	}
	s := ""
	for i > 0 {
		s = string(rune('0'+i%10)) + s
		i /= 10
	}
	if neg {
		s = "-" + s
	}
	return s
}

func findPowerShell() string {
	if r := os.Getenv("SystemRoot"); r != "" {
		c := filepath.Join(r, "System32", "WindowsPowerShell", "v1.0", "powershell.exe")
		if _, err := os.Stat(c); err == nil {
			return c
		}
	}
	return "powershell.exe"
}

package main

import (
	"embed"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

// Подставляются при сборке через -ldflags -X (см. .github/workflows/build-exe.yml)
var (
	repo    = "Malik-246/ServiceUSB-Builder-Pro" // owner/name
	buildID = "dev"
)

//go:embed all:payload
var payload embed.FS

func main() {
	setAppUserModelID("ServiceUSB.Studio.PRO")
	exe, _ := os.Executable()
	exeDir := filepath.Dir(exe)
	args := os.Args[1:]
	for attempt := 0; attempt < 5; attempt++ {
		if err := os.Remove(exe + ".old"); err == nil || os.IsNotExist(err) {
			break
		}
		time.Sleep(200 * time.Millisecond)
	}

	if !isAdmin() {
		relaunchAsAdmin(exe, exeDir, args)
		return
	}

	dir := exeDir
	if filepath.Base(exeDir) != "ServiceUSB-Builder" {
		dir = filepath.Join(exeDir, "ServiceUSB-Builder")
	}
	_ = os.MkdirAll(dir, 0o755)
	logf(dir, "start, build=%s, repo=%s", buildID, repo)

	cfg := loadConfig(exeDir)
	updateOnly := len(args) > 0 && args[0] == "--update-only"

	// Одна быстрая проверка релиза latest на всё: сначала обновляем exe, затем скрипты.
	var rel release
	haveRel := false
	if cfg.Repo != "" && (cfg.selfUpdateOn() || cfg.autoUpdateOn()) {
		if r, err := fetchRelease(cfg); err != nil {
			logf(dir, "release: %v", err)
		} else {
			rel, haveRel = r, true
		}
	}

	if haveRel && cfg.selfUpdateOn() && os.Getenv("SUSB_UPDATED") == "" {
		if ok, err := selfUpdate(cfg, exe, rel); err != nil {
			logf(dir, "self-update: %v", err)
		} else if ok {
			notifyShellIconChange()
			logf(dir, "exe updated to %s, restarting", rel.Name)
			c := exec.Command(exe, args...)
			c.Env = append(os.Environ(), "SUSB_UPDATED=1")
			if c.Start() == nil {
				return
			}
		}
	}

	// Распаковываем встроенный набор, если его ещё нет или изменился buildID самого exe.
	embeddedMarkerPath := filepath.Join(dir, ".embedded_build")
	prevEmbedded, _ := os.ReadFile(embeddedMarkerPath)
	_, guiErr := os.Stat(filepath.Join(dir, "ServiceUSB-GUI.ps1"))
	if guiErr != nil || (buildID != "dev" && strings.TrimSpace(string(prevEmbedded)) != buildID) {
		if err := extractEmbedded(dir); err != nil {
			message("ServiceUSB Builder PRO", "Не удалось распаковать файлы в\n"+dir+"\n\n"+err.Error())
			os.Exit(1)
		}
		_ = os.WriteFile(embeddedMarkerPath, []byte(buildID), 0o644)
		if buildID != "dev" {
			_ = os.WriteFile(filepath.Join(dir, ".version"), []byte(buildID), 0o644)
		}
	}

	if haveRel && cfg.autoUpdateOn() {
		if n, err := updateFiles(cfg, dir, rel); err != nil {
			logf(dir, "update: %v", err)
		} else if n >= 0 {
			logf(dir, "files updated to %s (%d files)", rel.Name, n)
		}
	}

	if updateOnly {
		return
	}

	ps := findPowerShell()
	var cmd *exec.Cmd
	var logFile *os.File

	switch {
	case len(args) > 0 && args[0] == "--console":
		cmd = exec.Command(ps, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", filepath.Join(dir, "Build-ServiceUSB.ps1"))
		cmd.Stdin, cmd.Stdout, cmd.Stderr = os.Stdin, os.Stdout, os.Stderr
	case len(args) > 0 && args[0] == "--debug":
		// GUI с видимым окном PowerShell: ошибки видны сразу
		cmd = exec.Command("cmd.exe", "/c", ps, "-NoProfile", "-STA", "-ExecutionPolicy", "Bypass", "-File", filepath.Join(dir, "ServiceUSB-GUI.ps1"), "&", "pause")
	default:
		guiLogPath := filepath.Join(dir, "gui.log")
		rotateLogIfNeeded(guiLogPath, maxLogBytes)
		cmd = exec.Command(ps, "-NoProfile", "-STA", "-ExecutionPolicy", "Bypass", "-File", filepath.Join(dir, "ServiceUSB-GUI.ps1"))
		cmd.SysProcAttr = hiddenAttr()
		if f, err := os.Create(guiLogPath); err == nil {
			logFile = f
			cmd.Stdout, cmd.Stderr = f, f
		}
	}

	cmd.Dir = dir
	cmd.Env = append(os.Environ(), "SUSB_BUILD_ID="+buildID, "SUSB_EXE_PATH="+exe)
	err := cmd.Run()
	if logFile != nil {
		_ = logFile.Close()
	}

	if err != nil {
		if ee, ok := err.(*exec.ExitError); ok {
			logf(dir, "gui exit code %d", ee.ExitCode())
			tail := ""
			if b, e := os.ReadFile(filepath.Join(dir, "gui.log")); e == nil && len(b) > 0 {
				if len(b) > 1500 {
					b = b[len(b)-1500:]
				}
				tail = "\n\n" + string(b)
			}
			if ee.ExitCode() != 1073807364 && (ee.ExitCode() != 1 || tail != "") {
				message("ServiceUSB Builder PRO", "Программа завершилась с ошибкой (код "+itoa(ee.ExitCode())+").\nЖурнал: "+filepath.Join(dir, "gui.log")+tail)
			}
		} else {
			message("ServiceUSB Builder PRO", "Не удалось запустить PowerShell:\n"+err.Error())
		}
		os.Exit(1)
	}
}

func extractEmbedded(dir string) error {
	var unpacked []string
	err := fs.WalkDir(payload, "payload", func(p string, d fs.DirEntry, walkErr error) error {
		if walkErr != nil || d.IsDir() || d.Name() == ".gitkeep" {
			return walkErr
		}
		rel := strings.TrimPrefix(p, "payload/")
		if strings.HasSuffix(rel, ".bat") {
			return nil
		}
		data, readErr := payload.ReadFile(p)
		if readErr != nil {
			return readErr
		}
		if writeErr := writeFile(filepath.Join(dir, filepath.FromSlash(rel)), data, rel == "tools.json"); writeErr != nil {
			return writeErr
		}
		unpacked = append(unpacked, rel)
		return nil
	})
	if err != nil {
		return err
	}
	cleanupStalePayloadFiles(dir, unpacked)
	return nil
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

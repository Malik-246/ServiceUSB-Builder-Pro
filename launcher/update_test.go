package main

import (
	"archive/zip"
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func makeTestZip(t *testing.T, files map[string]string) []byte {
	t.Helper()
	var buf bytes.Buffer
	zw := zip.NewWriter(&buf)
	for name, body := range files {
		w, err := zw.Create(name)
		if err != nil {
			t.Fatal(err)
		}
		if _, err := w.Write([]byte(body)); err != nil {
			t.Fatal(err)
		}
	}
	if err := zw.Close(); err != nil {
		t.Fatal(err)
	}
	return buf.Bytes()
}

func sha256Hex(b []byte) string {
	sum := sha256.Sum256(b)
	return hex.EncodeToString(sum[:])
}

func TestLoadConfigWithBom(t *testing.T) {
	dir := t.TempDir()
	raw := "\xef\xbb\xbf" + `{"repo":"Custom/Repo","token":"tok","auto_update":false,"overwrite_tools_json":true}`
	if err := os.WriteFile(filepath.Join(dir, "update.json"), []byte(raw), 0o644); err != nil {
		t.Fatal(err)
	}
	cfg := loadConfig(dir)
	if cfg.Repo != "Custom/Repo" || cfg.Token != "tok" || cfg.autoUpdateOn() || !cfg.selfUpdateOn() || !cfg.OverwriteConfig {
		t.Fatalf("unexpected config: %+v", cfg)
	}
}

func TestFetchReleaseAndUpdateFilesWithChecksumAndCleanup(t *testing.T) {
	zipData := makeTestZip(t, map[string]string{
		"ServiceUSB-GUI.ps1":   "# new gui",
		"Build-ServiceUSB.ps1": "# new build",
		"tools.json":           `{"new":true}`,
		"Start.bat":            "ignored",
		"../escape.txt":        "ignored",
	})
	checksums := fmt.Sprintf("%s  payload.zip\n", sha256Hex(zipData))

	var srv *httptest.Server
	srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/repos/Test/Repo/releases/tags/latest":
			_ = json.NewEncoder(w).Encode(map[string]any{
				"name": "abc1234",
				"assets": []map[string]string{
					{"name": "payload.zip", "url": srv.URL + "/assets/payload.zip"},
					{"name": "checksums.txt", "url": srv.URL + "/assets/checksums.txt"},
				},
			})
		case "/assets/payload.zip":
			_, _ = w.Write(zipData)
		case "/assets/checksums.txt":
			_, _ = w.Write([]byte(checksums))
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	t.Setenv("SUSB_API", srv.URL)
	cfg := config{Repo: "Test/Repo"}
	rel, err := fetchRelease(cfg)
	if err != nil {
		t.Fatalf("fetchRelease failed: %v", err)
	}

	dir := t.TempDir()
	// Existing tools.json should be preserved; stale.ps1 listed in .payload_files should be removed.
	if err := os.WriteFile(filepath.Join(dir, "tools.json"), []byte(`{"user":true}`), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, "stale.ps1"), []byte("# old"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, payloadListMarker), []byte("stale.ps1\ntools.json\n"), 0o644); err != nil {
		t.Fatal(err)
	}

	n, err := updateFiles(cfg, dir, rel)
	if err != nil {
		t.Fatalf("updateFiles failed: %v", err)
	}
	if n != 3 {
		t.Fatalf("expected 3 updated files, got %d", n)
	}
	toolsBytes, _ := os.ReadFile(filepath.Join(dir, "tools.json"))
	if string(toolsBytes) != `{"user":true}` {
		t.Fatalf("user tools.json was overwritten: %s", string(toolsBytes))
	}
	if _, err := os.Stat(filepath.Join(dir, "stale.ps1")); !os.IsNotExist(err) {
		t.Fatalf("expected stale.ps1 to be removed")
	}
	if _, err := os.Stat(filepath.Join(dir, "Start.bat")); !os.IsNotExist(err) {
		t.Fatalf("expected .bat file to be skipped")
	}

	// Second call with same version should be a no-op (-1).
	n2, err := updateFiles(cfg, dir, rel)
	if err != nil || n2 != -1 {
		t.Fatalf("expected no-op (-1), got n=%d err=%v", n2, err)
	}
}

func TestUpdateFilesChecksumMismatchFails(t *testing.T) {
	zipData := makeTestZip(t, map[string]string{"ServiceUSB-GUI.ps1": "# gui"})
	badChecksums := strings.Repeat("0", 64) + "  payload.zip\n"

	var srv *httptest.Server
	srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/assets/payload.zip":
			_, _ = w.Write(zipData)
		case "/assets/checksums.txt":
			_, _ = w.Write([]byte(badChecksums))
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	rel := release{
		Name: "sha-bad",
		Assets: []struct {
			Name string `json:"name"`
			URL  string `json:"url"`
		}{
			{Name: "payload.zip", URL: srv.URL + "/assets/payload.zip"},
			{Name: "checksums.txt", URL: srv.URL + "/assets/checksums.txt"},
		},
	}

	dir := t.TempDir()
	_, err := updateFiles(config{Repo: "Test/Repo"}, dir, rel)
	if err == nil || !strings.Contains(err.Error(), "SHA-256") {
		t.Fatalf("expected SHA-256 mismatch error, got: %v", err)
	}
}

func TestRotateLogIfNeeded(t *testing.T) {
	dir := t.TempDir()
	p := filepath.Join(dir, "update.log")
	if err := os.WriteFile(p, bytes.Repeat([]byte("a"), 128), 0o644); err != nil {
		t.Fatal(err)
	}
	rotateLogIfNeeded(p, 64)
	if _, err := os.Stat(p + ".old"); err != nil {
		t.Fatalf("expected rotated .old log: %v", err)
	}
	if _, err := os.Stat(p); !os.IsNotExist(err) {
		t.Fatalf("expected active log to be moved")
	}
}

func TestMergeToolsJsonPreservesUserStateAndUpdatesUrls(t *testing.T) {
	existing := []byte(`{
  "ninite_apps": "chrome-7zip",
  "refresh_days": 14,
  "driver_packs": {"preset": "full"},
  "updates": {"app_version": "2.0.0", "github_repo": "Custom/Repo", "auto_check": false},
  "tools": [
    {"name": "SDI Classic", "enabled": false, "type": "scrape", "page": "https://old.example/"},
    {"name": "MyCustomTool", "enabled": true, "type": "direct", "url": "https://custom.example/a.exe"}
  ]
}`)
	incoming := []byte(`{
  "ninite_apps": "chrome-firefox",
  "refresh_days": 7,
  "driver_packs": {"preset": "network_essential"},
  "updates": {"app_version": "2.1.50", "github_repo": "Malik-246/ServiceUSB-Builder-Pro", "auto_check": true},
  "tools": [
    {"name": "SDI Classic", "enabled": true, "type": "scrape", "page": "https://sdi-tool.org/download/", "regex": "DriverOff"},
    {"name": "AIDA64", "enabled": true, "type": "scrape", "winget_id": "FinalWire.AIDA64.Extreme"}
  ]
}`)

	mergedBytes := mergeToolsJson(existing, incoming)
	var out struct {
		NiniteApps  string         `json:"ninite_apps"`
		RefreshDays int            `json:"refresh_days"`
		DriverPacks map[string]any `json:"driver_packs"`
		Updates     struct {
			AppVersion string `json:"app_version"`
			GithubRepo string `json:"github_repo"`
			AutoCheck  bool   `json:"auto_check"`
		} `json:"updates"`
		Tools []struct {
			Name     string `json:"name"`
			Enabled  bool   `json:"enabled"`
			Page     string `json:"page"`
			WingetID string `json:"winget_id"`
		} `json:"tools"`
	}
	if err := json.Unmarshal(mergedBytes, &out); err != nil {
		t.Fatalf("unmarshal merged tools.json: %v", err)
	}
	if out.NiniteApps != "chrome-7zip" || out.RefreshDays != 14 {
		t.Fatalf("user preferences not preserved: %+v", out)
	}
	if out.Updates.AppVersion != "2.1.50" || out.Updates.GithubRepo != "Custom/Repo" || out.Updates.AutoCheck {
		t.Fatalf("unexpected updates merge: %+v", out.Updates)
	}
	if len(out.Tools) != 3 {
		t.Fatalf("expected 3 merged tools (2 catalog + 1 custom), got %d", len(out.Tools))
	}
	if out.Tools[0].Name != "SDI Classic" || out.Tools[0].Enabled || out.Tools[0].Page != "https://sdi-tool.org/download/" {
		t.Fatalf("SDI Classic merge failed: %+v", out.Tools[0])
	}
	if out.Tools[1].Name != "AIDA64" || !out.Tools[1].Enabled || out.Tools[1].WingetID != "FinalWire.AIDA64.Extreme" {
		t.Fatalf("AIDA64 addition failed: %+v", out.Tools[1])
	}
	if out.Tools[2].Name != "MyCustomTool" || !out.Tools[2].Enabled {
		t.Fatalf("custom tool not preserved: %+v", out.Tools[2])
	}
}

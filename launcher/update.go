package main

import (
	"archive/zip"
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"os"
	"path"
	"path/filepath"
	"strings"
	"time"
)

const (
	maxLogBytes       = 512 * 1024
	payloadListMarker = ".payload_files"
)

type config struct {
	Repo            string `json:"repo"`
	Token           string `json:"token"` // нужен только для приватного репозитория (read-only, Contents)
	AutoUpdate      *bool  `json:"auto_update"`
	SelfUpdate      *bool  `json:"self_update"`
	OverwriteConfig bool   `json:"overwrite_tools_json"`
}

func (c config) autoUpdateOn() bool { return c.AutoUpdate == nil || *c.AutoUpdate }
func (c config) selfUpdateOn() bool { return c.SelfUpdate == nil || *c.SelfUpdate }

// update.json рядом с exe переопределяет значения, вшитые при сборке.
func loadConfig(exeDir string) config {
	c := config{Repo: repo}
	if b, err := os.ReadFile(filepath.Join(exeDir, "update.json")); err == nil {
		var o config
		if json.Unmarshal(bytes.TrimPrefix(b, []byte("\xef\xbb\xbf")), &o) == nil {
			if o.Repo != "" {
				c.Repo = o.Repo
			}
			c.Token, c.AutoUpdate, c.SelfUpdate, c.OverwriteConfig = o.Token, o.AutoUpdate, o.SelfUpdate, o.OverwriteConfig
		}
	}
	return c
}

func apiBase() string {
	if v := os.Getenv("SUSB_API"); v != "" {
		return strings.TrimRight(v, "/")
	}
	return "https://api.github.com"
}

func rotateLogIfNeeded(logPath string, maxBytes int64) {
	st, err := os.Stat(logPath)
	if err != nil || st.Size() < maxBytes {
		return
	}
	_ = os.Remove(logPath + ".old")
	_ = os.Rename(logPath, logPath+".old")
}

func logf(dir, format string, a ...any) {
	logPath := filepath.Join(dir, "update.log")
	rotateLogIfNeeded(logPath, maxLogBytes)
	f, err := os.OpenFile(logPath, os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0o644)
	if err != nil {
		return
	}
	defer f.Close()
	_, _ = fmt.Fprintf(f, "%s  %s\n", time.Now().Format("2006-01-02 15:04:05"), fmt.Sprintf(format, a...))
}

func get(url, token, accept string, timeout time.Duration) ([]byte, error) {
	req, err := http.NewRequest("GET", url, nil)
	if err != nil {
		return nil, err
	}
	req.Header.Set("User-Agent", "ServiceUSB-Builder")
	if accept != "" {
		req.Header.Set("Accept", accept)
	}
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	resp, err := (&http.Client{Timeout: timeout}).Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != 200 {
		hint := ""
		if resp.StatusCode == 404 {
			hint = " (репозиторий приватный? нужен token в update.json; или релиз latest ещё не создан)"
		}
		return nil, fmt.Errorf("%s -> HTTP %d%s", url, resp.StatusCode, hint)
	}
	return io.ReadAll(resp.Body)
}

type release struct {
	Name   string `json:"name"`
	Assets []struct {
		Name string `json:"name"`
		URL  string `json:"url"`
	} `json:"assets"`
}

func (r release) download(c config, name string, timeout time.Duration) ([]byte, error) {
	for _, a := range r.Assets {
		if a.Name == name {
			return get(a.URL, c.Token, "application/octet-stream", timeout)
		}
	}
	return nil, fmt.Errorf("в релизе нет файла %s", name)
}

func (r release) hasAsset(name string) bool {
	for _, a := range r.Assets {
		if strings.EqualFold(a.Name, name) {
			return true
		}
	}
	return false
}

func parseChecksums(body []byte) map[string]string {
	out := make(map[string]string)
	for _, rawLine := range strings.Split(string(body), "\n") {
		line := strings.TrimSpace(rawLine)
		if line == "" {
			continue
		}
		fields := strings.Fields(line)
		if len(fields) < 2 {
			continue
		}
		hash := strings.ToLower(fields[0])
		if len(hash) != 64 {
			continue
		}
		name := strings.TrimPrefix(fields[1], "*")
		name = path.Base(strings.ReplaceAll(name, "\\", "/"))
		out[name] = hash
	}
	return out
}

func verifyAssetChecksum(c config, rel release, assetName string, data []byte) error {
	var sumAssetName string
	switch {
	case rel.hasAsset("checksums.txt"):
		sumAssetName = "checksums.txt"
	case rel.hasAsset("sha256sums.txt"):
		sumAssetName = "sha256sums.txt"
	default:
		return nil
	}
	sumBytes, err := rel.download(c, sumAssetName, 15*time.Second)
	if err != nil {
		return fmt.Errorf("не удалось скачать %s: %w", sumAssetName, err)
	}
	sums := parseChecksums(sumBytes)
	expected, ok := sums[assetName]
	if !ok {
		return nil
	}
	digest := sha256.Sum256(data)
	actual := hex.EncodeToString(digest[:])
	if actual != expected {
		return fmt.Errorf("SHA-256 для %s не совпал (ожидался %s, получен %s)", assetName, expected, actual)
	}
	return nil
}

// Релиз "latest" создаёт GitHub Actions: ServiceUSB-Builder-Pro.exe + payload.zip + checksums.txt.
func fetchRelease(c config) (release, error) {
	var r release
	b, err := get(apiBase()+"/repos/"+c.Repo+"/releases/tags/latest", c.Token, "application/vnd.github+json", 5*time.Second)
	if err != nil {
		return r, err
	}
	if err := json.Unmarshal(b, &r); err != nil {
		return r, err
	}
	if r.Name == "" {
		return r, fmt.Errorf("у релиза latest нет имени")
	}
	return r, nil
}

func cleanupStalePayloadFiles(dir string, currentFiles []string) {
	keepSet := make(map[string]struct{}, len(currentFiles))
	for _, f := range currentFiles {
		keepSet[f] = struct{}{}
	}
	markerPath := filepath.Join(dir, payloadListMarker)
	if prevBytes, err := os.ReadFile(markerPath); err == nil {
		for _, line := range strings.Split(string(prevBytes), "\n") {
			rel := strings.TrimSpace(line)
			if rel == "" || rel == "tools.json" || rel == "secrets.json" || strings.HasPrefix(rel, "..") || path.IsAbs(rel) {
				continue
			}
			if _, keep := keepSet[rel]; !keep {
				_ = os.Remove(filepath.Join(dir, filepath.FromSlash(rel)))
			}
		}
	}
	_ = os.WriteFile(markerPath, []byte(strings.Join(currentFiles, "\n")), 0o644)
}

func mergeToolsJson(existing, incoming []byte) []byte {
	var oldObj, incObj map[string]any
	if json.Unmarshal(bytes.TrimPrefix(existing, []byte("\xef\xbb\xbf")), &oldObj) != nil {
		return existing
	}
	if json.Unmarshal(bytes.TrimPrefix(incoming, []byte("\xef\xbb\xbf")), &incObj) != nil {
		return existing
	}
	oldToolsRaw, okOld := oldObj["tools"].([]any)
	incToolsRaw, okInc := incObj["tools"].([]any)
	if !okOld || !okInc {
		return existing
	}

	userEnabled := make(map[string]bool, len(oldToolsRaw))
	for _, item := range oldToolsRaw {
		if m, ok := item.(map[string]any); ok {
			if name, _ := m["name"].(string); name != "" {
				if en, okEn := m["enabled"].(bool); okEn {
					userEnabled[name] = en
				}
			}
		}
	}

	incomingNames := make(map[string]struct{}, len(incToolsRaw))
	mergedTools := make([]any, 0, len(incToolsRaw))
	for _, item := range incToolsRaw {
		if m, ok := item.(map[string]any); ok {
			if name, _ := m["name"].(string); name != "" {
				incomingNames[name] = struct{}{}
				if en, found := userEnabled[name]; found {
					m["enabled"] = en
				}
			}
			mergedTools = append(mergedTools, m)
		} else {
			mergedTools = append(mergedTools, item)
		}
	}

	for _, item := range oldToolsRaw {
		if m, ok := item.(map[string]any); ok {
			if name, _ := m["name"].(string); name != "" {
				if _, exists := incomingNames[name]; !exists {
					mergedTools = append(mergedTools, m)
				}
			}
		}
	}
	incObj["tools"] = mergedTools

	for _, key := range []string{"ninite_apps", "refresh_days", "driver_packs", "engine", "notifications"} {
		if v, exists := oldObj[key]; exists {
			incObj[key] = v
		}
	}
	if oldUpd, okOldUpd := oldObj["updates"].(map[string]any); okOldUpd {
		if incUpd, okIncUpd := incObj["updates"].(map[string]any); okIncUpd {
			if repoVal, okRepo := oldUpd["github_repo"].(string); okRepo && repoVal != "" {
				incUpd["github_repo"] = repoVal
			}
			if acVal, okAc := oldUpd["auto_check"].(bool); okAc {
				incUpd["auto_check"] = acVal
			}
		}
	}

	out, err := json.MarshalIndent(incObj, "", "  ")
	if err != nil {
		return existing
	}
	return append(out, '\n')
}

func writeMergedToolsJson(dst string, incoming []byte, overwrite bool) error {
	if overwrite {
		return writeFile(dst, incoming, false)
	}
	existing, err := os.ReadFile(dst)
	if err != nil {
		return writeFile(dst, incoming, false)
	}
	merged := mergeToolsJson(existing, incoming)
	if bytes.Equal(merged, existing) {
		return nil
	}
	return writeFile(dst, merged, false)
}

// updateFiles скачивает скрипты из релиза, если появилась новая сборка.
// n=-1 — обновление не требовалось.
func updateFiles(c config, dir string, rel release) (int, error) {
	if old, _ := os.ReadFile(filepath.Join(dir, ".version")); strings.TrimSpace(string(old)) == rel.Name {
		return -1, nil
	}
	zb, err := rel.download(c, "payload.zip", 5*time.Minute)
	if err != nil {
		return -1, err
	}
	if err := verifyAssetChecksum(c, rel, "payload.zip", zb); err != nil {
		return -1, err
	}
	zr, err := zip.NewReader(bytes.NewReader(zb), int64(len(zb)))
	if err != nil {
		return -1, err
	}
	var unpacked []string
	n := 0
	for _, f := range zr.File {
		relPath := path.Clean(strings.ReplaceAll(f.Name, "\\", "/"))
		if f.FileInfo().IsDir() || relPath == "." || strings.HasPrefix(relPath, "..") || path.IsAbs(relPath) || strings.HasSuffix(relPath, ".bat") {
			continue
		}
		rc, err := f.Open()
		if err != nil {
			return -1, err
		}
		data, err := io.ReadAll(rc)
		_ = rc.Close()
		if err != nil {
			return -1, err
		}
		dstPath := filepath.Join(dir, filepath.FromSlash(relPath))
		var writeErr error
		if relPath == "tools.json" {
			writeErr = writeMergedToolsJson(dstPath, data, c.OverwriteConfig)
		} else {
			writeErr = writeFile(dstPath, data, false)
		}
		if writeErr != nil {
			return -1, writeErr
		}
		unpacked = append(unpacked, relPath)
		n++
	}
	if n == 0 {
		return -1, fmt.Errorf("payload.zip пустой")
	}
	cleanupStalePayloadFiles(dir, unpacked)
	return n, os.WriteFile(filepath.Join(dir, ".version"), []byte(rel.Name), 0o644)
}

// selfUpdate заменяет сам exe на сборку из релиза latest.
func selfUpdate(c config, exe string, rel release) (bool, error) {
	if buildID == "dev" || rel.Name == buildID {
		return false, nil
	}
	data, err := rel.download(c, "ServiceUSB-Builder-Pro.exe", 10*time.Minute)
	if err != nil {
		return false, err
	}
	if len(data) < 1<<20 || data[0] != 'M' || data[1] != 'Z' {
		return false, fmt.Errorf("скачанный файл не похож на exe")
	}
	if err := verifyAssetChecksum(c, rel, "ServiceUSB-Builder-Pro.exe", data); err != nil {
		return false, err
	}
	if err := os.WriteFile(exe+".new", data, 0o755); err != nil {
		return false, err
	}
	_ = os.Remove(exe + ".old")
	if err := os.Rename(exe, exe+".old"); err != nil {
		return false, err
	}
	if err := os.Rename(exe+".new", exe); err != nil {
		_ = os.Rename(exe+".old", exe)
		return false, err
	}
	return true, nil
}

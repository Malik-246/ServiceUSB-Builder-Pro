package main

import (
	"archive/zip"
	"bytes"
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

type config struct {
	Repo            string `json:"repo"`
	Branch          string `json:"branch"`
	Subdir          string `json:"subdir"`
	Token           string `json:"token"` // нужен только для приватного репозитория (read-only)
	AutoUpdate      *bool  `json:"auto_update"`
	SelfUpdate      *bool  `json:"self_update"`
	OverwriteConfig bool   `json:"overwrite_tools_json"`
}

func (c config) autoUpdateOn() bool { return c.AutoUpdate == nil || *c.AutoUpdate }
func (c config) selfUpdateOn() bool { return c.SelfUpdate == nil || *c.SelfUpdate }

// update.json рядом с exe переопределяет значения, вшитые при сборке.
func loadConfig(exeDir string) config {
	c := config{Repo: repo, Branch: branch, Subdir: subdir}
	if b, err := os.ReadFile(filepath.Join(exeDir, "update.json")); err == nil {
		var o config
		if json.Unmarshal(bytes.TrimPrefix(b, []byte("\xef\xbb\xbf")), &o) == nil {
			if o.Repo != "" {
				c.Repo = o.Repo
			}
			if o.Branch != "" {
				c.Branch = o.Branch
			}
			if o.Subdir != "" {
				c.Subdir = o.Subdir
			}
			c.Token, c.AutoUpdate, c.SelfUpdate, c.OverwriteConfig = o.Token, o.AutoUpdate, o.SelfUpdate, o.OverwriteConfig
		}
	}
	return c
}

func apiBase() string {
	if v := os.Getenv("SUSB_API"); v != "" { // только для тестов
		return v
	}
	return "https://api.github.com"
}

func logf(dir, format string, a ...any) {
	f, err := os.OpenFile(filepath.Join(dir, "update.log"), os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0o644)
	if err != nil {
		return
	}
	defer f.Close()
	fmt.Fprintf(f, "%s  %s\n", time.Now().Format("2006-01-02 15:04:05"), fmt.Sprintf(format, a...))
}

func get(url, token, accept string, timeout time.Duration) ([]byte, error) {
	req, _ := http.NewRequest("GET", url, nil)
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
		return nil, fmt.Errorf("%s -> HTTP %d", url, resp.StatusCode)
	}
	return io.ReadAll(resp.Body)
}

// updateFiles скачивает последнюю версию репозитория, если коммит изменился.
// Возвращает n=-1, если обновление не требовалось.
func updateFiles(c config, dir string) (string, int, error) {
	api := apiBase() + "/repos/" + c.Repo
	if c.Branch == "" { // ветка не задана — берём ветку по умолчанию
		rb, err := get(api, c.Token, "application/vnd.github+json", 15*time.Second)
		if err != nil {
			return "", -1, err
		}
		var ri struct {
			DefaultBranch string `json:"default_branch"`
		}
		if json.Unmarshal(rb, &ri) != nil || ri.DefaultBranch == "" {
			return "", -1, fmt.Errorf("не удалось определить ветку по умолчанию")
		}
		c.Branch = ri.DefaultBranch
	}
	b, err := get(api+"/commits/"+c.Branch, c.Token, "application/vnd.github.sha", 15*time.Second)
	if err != nil {
		return "", -1, err
	}
	sha := strings.TrimSpace(string(b))
	if old, _ := os.ReadFile(filepath.Join(dir, ".version")); strings.TrimSpace(string(old)) == sha {
		return sha, -1, nil
	}
	zb, err := get(api+"/zipball/"+c.Branch, c.Token, "", 10*time.Minute)
	if err != nil {
		return "", -1, err
	}
	zr, err := zip.NewReader(bytes.NewReader(zb), int64(len(zb)))
	if err != nil {
		return "", -1, err
	}
	prefix := ""
	if c.Subdir != "" {
		prefix = strings.Trim(c.Subdir, "/") + "/"
	}
	n := 0
	for _, f := range zr.File {
		if f.FileInfo().IsDir() {
			continue
		}
		i := strings.Index(f.Name, "/") // отрезаем верхнюю папку архива
		if i < 0 {
			continue
		}
		rel := path.Clean(f.Name[i+1:])
		if prefix != "" {
			if !strings.HasPrefix(rel, prefix) {
				continue
			}
			rel = strings.TrimPrefix(rel, prefix)
		}
		if rel == "." || strings.HasPrefix(rel, "..") || path.IsAbs(rel) ||
			strings.HasPrefix(rel, ".git") || strings.HasPrefix(rel, "launcher/") ||
			strings.HasSuffix(rel, ".bat") || strings.HasSuffix(rel, ".go") {
			continue
		}
		rc, err := f.Open()
		if err != nil {
			return "", -1, err
		}
		data, err := io.ReadAll(rc)
		rc.Close()
		if err != nil {
			return "", -1, err
		}
		keep := rel == "tools.json" && !c.OverwriteConfig // пользовательские настройки не затираем
		if err := writeFile(filepath.Join(dir, filepath.FromSlash(rel)), data, keep); err != nil {
			return "", -1, err
		}
		n++
	}
	if n == 0 {
		return "", -1, fmt.Errorf("в репозитории не найдено файлов (subdir=%q)", c.Subdir)
	}
	return sha, n, os.WriteFile(filepath.Join(dir, ".version"), []byte(sha), 0o644)
}

// selfUpdate заменяет сам exe на сборку из релиза "latest" (её делает GitHub Actions).
func selfUpdate(c config, exe string) (bool, error) {
	if c.Repo == "" || buildID == "dev" {
		return false, nil
	}
	b, err := get(apiBase()+"/repos/"+c.Repo+"/releases/tags/latest", c.Token, "application/vnd.github+json", 15*time.Second)
	if err != nil {
		return false, err
	}
	var rel struct {
		Name   string `json:"name"`
		Assets []struct {
			Name string `json:"name"`
			URL  string `json:"url"`
		} `json:"assets"`
	}
	if err := json.Unmarshal(b, &rel); err != nil {
		return false, err
	}
	if rel.Name == "" || rel.Name == buildID {
		return false, nil
	}
	for _, a := range rel.Assets {
		if a.Name != "ServiceUSB-Builder-Pro.exe" {
			continue
		}
		data, err := get(a.URL, c.Token, "application/octet-stream", 10*time.Minute)
		if err != nil {
			return false, err
		}
		if len(data) < 1<<20 || data[0] != 'M' || data[1] != 'Z' {
			return false, fmt.Errorf("скачанный файл не похож на exe")
		}
		if err := os.WriteFile(exe+".new", data, 0o755); err != nil {
			return false, err
		}
		os.Remove(exe + ".old")
		if err := os.Rename(exe, exe+".old"); err != nil { // запущенный exe можно переименовать
			return false, err
		}
		if err := os.Rename(exe+".new", exe); err != nil {
			os.Rename(exe+".old", exe)
			return false, err
		}
		return true, nil
	}
	return false, nil
}

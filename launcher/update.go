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

// Релиз "latest" создаёт GitHub Actions: ServiceUSB-Builder-Pro.exe + payload.zip (скрипты).
func fetchRelease(c config) (release, error) {
	var r release
	b, err := get(apiBase()+"/repos/"+c.Repo+"/releases/tags/latest", c.Token, "application/vnd.github+json", 15*time.Second)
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
	zr, err := zip.NewReader(bytes.NewReader(zb), int64(len(zb)))
	if err != nil {
		return -1, err
	}
	n := 0
	for _, f := range zr.File {
		rel := path.Clean(strings.ReplaceAll(f.Name, "\\", "/"))
		if f.FileInfo().IsDir() || rel == "." || strings.HasPrefix(rel, "..") || path.IsAbs(rel) || strings.HasSuffix(rel, ".bat") {
			continue
		}
		rc, err := f.Open()
		if err != nil {
			return -1, err
		}
		data, err := io.ReadAll(rc)
		rc.Close()
		if err != nil {
			return -1, err
		}
		keep := rel == "tools.json" && !c.OverwriteConfig // пользовательские настройки не затираем
		if err := writeFile(filepath.Join(dir, filepath.FromSlash(rel)), data, keep); err != nil {
			return -1, err
		}
		n++
	}
	if n == 0 {
		return -1, fmt.Errorf("payload.zip пустой")
	}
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

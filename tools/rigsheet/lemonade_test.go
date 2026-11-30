package main

// boss-rig-v2 task 5.4: the lemonade client against fixtures of the draft host contract
// (2490-dalc). No network: an httptest server plays the endpoint.
//
//	cd tools/rigsheet && go test -run Lemonade .

import (
	"encoding/base64"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

var tinyPNG, _ = base64.StdEncoding.DecodeString(
	"iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")

func fixture(t *testing.T, name string) []byte {
	b, err := os.ReadFile(filepath.Join("testdata", "lemonade", name))
	if err != nil {
		t.Fatal(err)
	}
	return b
}

func writeTiny(t *testing.T, dir, name string) string {
	p := filepath.Join(dir, name)
	if err := os.WriteFile(p, tinyPNG, 0o644); err != nil {
		t.Fatal(err)
	}
	return p
}

func TestLemonadeContract(t *testing.T) {
	seen := map[string]bool{}
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		seen[r.Method+" "+r.URL.Path] = true
		switch r.URL.Path {
		case "/api/v1/models":
			w.Write(fixture(t, "models.json"))
		case "/api/v1/images/generations":
			var body map[string]any
			json.NewDecoder(r.Body).Decode(&body)
			for _, k := range []string{"model", "prompt", "size", "steps", "cfg_scale", "seed"} {
				if _, ok := body[k]; !ok {
					t.Errorf("generations: missing %s", k)
				}
			}
			w.Write(fixture(t, "images.json"))
		case "/api/v1/images/edits":
			if err := r.ParseMultipartForm(1 << 20); err != nil {
				t.Fatal(err)
			}
			if got := len(r.MultipartForm.File["image[]"]); got != 3 {
				t.Errorf("edits: %d image[] parts, want 3 (clay, depth, lineart)", got)
			}
			if len(r.MultipartForm.File["mask"]) != 1 {
				t.Errorf("edits: no mask part")
			}
			if r.FormValue("model") != "Qwen-Image-2.1-Turbo-INT8" || r.FormValue("n") != "4" || r.FormValue("seed") != "7" {
				t.Errorf("edits: fields %v", r.MultipartForm.Value)
			}
			w.Write(fixture(t, "images.json"))
		case "/api/v1/images/upscale":
			var body map[string]string
			json.NewDecoder(r.Body).Decode(&body)
			if _, err := base64.StdEncoding.DecodeString(body["image"]); err != nil || body["model"] != "RealESRGAN-x4plus" {
				t.Errorf("upscale: body %v", body)
			}
			w.Write(fixture(t, "images.json"))
		case "/api/v1/chat/completions":
			b, _ := io.ReadAll(r.Body)
			if !strings.Contains(string(b), "data:image/png;base64,") || !strings.Contains(string(b), "json_object") {
				t.Errorf("review: no data URI or json_object in %s", string(b)[:min(200, len(b))])
			}
			w.Write(fixture(t, "chat.json"))
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()
	t.Setenv("LEMONADE_BASE_URL", srv.URL+"/api/v1")
	c := NewLemonade("http://unused.invalid/api/v1", 5*time.Second)
	if c.Base != srv.URL+"/api/v1" {
		t.Fatalf("LEMONADE_BASE_URL not honoured: %s", c.Base)
	}
	ids, err := c.Models()
	if err != nil || len(ids) != 2 || ids[0] != "Qwen-Image-2.1-Turbo-INT8" {
		t.Fatalf("models: %v %v", ids, err)
	}
	dir := t.TempDir()
	j := LemonadeJob{Model: "Qwen-Image-2.1-Turbo-INT8", Prompt: "repaint", Size: "1024x1024", N: 4, Steps: 8, CFG: 1, Seed: 7,
		Refs: []string{writeTiny(t, dir, "clay.png"), writeTiny(t, dir, "depth.png"), writeTiny(t, dir, "lineart.png")},
		Mask: writeTiny(t, dir, "mask.png")}
	ims, err := c.Edit(j)
	if err != nil || len(ims) != 2 || string(ims[0][1:4]) != "PNG" {
		t.Fatalf("edit: %d images, %v", len(ims), err)
	}
	if ims, err = c.Generate(j); err != nil || len(ims) != 2 {
		t.Fatalf("generate: %v", err)
	}
	if ims, err = c.Upscale(LemonadeJob{Model: "RealESRGAN-x4plus", Image: j.Refs[0]}); err != nil || len(ims) != 2 {
		t.Fatalf("upscale: %v", err)
	}
	rv, err := c.Review(LemonadeJob{Model: "qwen3.6-moe-35b-a3b-FLM", Prompt: "pick the best", Candidates: j.Refs})
	if err != nil || rv.Pick != 1 || rv.Reason == "" {
		t.Fatalf("review: %+v %v", rv, err)
	}
	for _, k := range []string{"GET /api/v1/models", "POST /api/v1/images/edits", "POST /api/v1/images/generations",
		"POST /api/v1/images/upscale", "POST /api/v1/chat/completions"} {
		if !seen[k] {
			t.Errorf("never called %s", k)
		}
	}
}

func TestLemonadeErrors(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/api/v1/chat/completions" {
			w.Write([]byte(`{"choices":[{"message":{"content":"{\"pick\": 9, \"reason\": \"x\"}"}}]}`))
			return
		}
		w.WriteHeader(503)
		w.Write([]byte(`{"error":{"message":"busy"}}`))
	}))
	defer srv.Close()
	t.Setenv("LEMONADE_BASE_URL", "")
	c := NewLemonade(srv.URL+"/api/v1", 5*time.Second)
	if _, err := c.Models(); err == nil || !strings.Contains(err.Error(), "503") {
		t.Errorf("503 not reported: %v", err)
	}
	dir := t.TempDir()
	if _, err := c.Review(LemonadeJob{Candidates: []string{writeTiny(t, dir, "a.png")}}); err == nil {
		t.Errorf("an out-of-range pick must fail")
	}
	if NewLemonade("", time.Second).Base != lemonadeDefaultBase {
		t.Errorf("default base")
	}
}

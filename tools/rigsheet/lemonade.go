package main

// boss-rig-v2 design 5.3: the lemonade finish backend's client, written against the host's draft
// contract (Tillandsias order 2490-dalc, #1775 and #1784): an OpenAI-compatible API, by default at
// http://127.0.0.1:13305/api/v1 (a per-forge relay that may later reach a fleet GPU pool). The base
// URL and every model are job fields (LEMONADE_BASE_URL overrides the base); the client never names
// or assumes a device. PENDING: the endpoint is not live yet; lemonade_test.go exercises the client
// against fixtures only.
//
//	rigsheet lemonade probe [BASE]          exit 0 when GET /models answers (3 s), prints the model ids
//	rigsheet lemonade generate JOB.json     POST /images/generations  -> OUT_PREFIX_<k>.png
//	rigsheet lemonade edit JOB.json         POST /images/edits (multipart, image[] = the references) -> OUT_PREFIX_<k>.png
//	rigsheet lemonade upscale JOB.json      POST /images/upscale  -> OUT_PREFIX_0.png
//	rigsheet lemonade review JOB.json       POST /chat/completions (vision) -> {"pick": n, "reason": "..."}

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"mime/multipart"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"
)

const lemonadeDefaultBase = "http://127.0.0.1:13305/api/v1"

// LemonadeJob is one request; the Lua orchestrator (tools/rigkit/finish.lua) writes it.
type LemonadeJob struct {
	Base       string   `json:"base"`
	Model      string   `json:"model"`
	Prompt     string   `json:"prompt"`
	Negative   string   `json:"negative_prompt,omitempty"`
	Refs       []string `json:"refs,omitempty"` // edit: image[] files, in order (clay, depth, lineart)
	Mask       string   `json:"mask,omitempty"`
	Image      string   `json:"image,omitempty"` // upscale: the source
	Candidates []string `json:"candidates,omitempty"`
	Size       string   `json:"size,omitempty"`
	N          int      `json:"n,omitempty"`
	Steps      int      `json:"steps,omitempty"`
	CFG        float64  `json:"cfg_scale,omitempty"`
	Seed       int64    `json:"seed"`
	OutPrefix  string   `json:"out_prefix,omitempty"`
	TimeoutS   int      `json:"timeout_s,omitempty"`
}

type Lemonade struct {
	Base string
	HTTP *http.Client
}

func NewLemonade(base string, timeout time.Duration) *Lemonade {
	if env := os.Getenv("LEMONADE_BASE_URL"); env != "" {
		base = env
	}
	if base == "" {
		base = lemonadeDefaultBase
	}
	return &Lemonade{Base: strings.TrimRight(base, "/"), HTTP: &http.Client{Timeout: timeout}}
}

type imagesResponse struct {
	Data []struct {
		B64 string `json:"b64_json"`
		URL string `json:"url"`
	} `json:"data"`
	Error *struct {
		Message string `json:"message"`
	} `json:"error"`
}

func (c *Lemonade) do(req *http.Request, out any) error {
	resp, err := c.HTTP.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	b, _ := io.ReadAll(resp.Body)
	if resp.StatusCode/100 != 2 {
		return fmt.Errorf("%s %s: %d %s", req.Method, req.URL.Path, resp.StatusCode, strings.TrimSpace(string(b)))
	}
	return json.Unmarshal(b, out)
}

func (c *Lemonade) postJSON(path string, body, out any) error {
	b, _ := json.Marshal(body)
	req, _ := http.NewRequest("POST", c.Base+path, bytes.NewReader(b))
	req.Header.Set("Content-Type", "application/json")
	return c.do(req, out)
}

// Models: GET /models (the probe).
func (c *Lemonade) Models() ([]string, error) {
	req, _ := http.NewRequest("GET", c.Base+"/models", nil)
	var r struct {
		Data []struct {
			ID string `json:"id"`
		} `json:"data"`
	}
	if err := c.do(req, &r); err != nil {
		return nil, err
	}
	ids := []string{}
	for _, d := range r.Data {
		ids = append(ids, d.ID)
	}
	return ids, nil
}

func decodeImages(r imagesResponse) ([][]byte, error) {
	if r.Error != nil {
		return nil, fmt.Errorf("lemonade: %s", r.Error.Message)
	}
	out := [][]byte{}
	for _, d := range r.Data {
		if d.B64 == "" {
			return nil, fmt.Errorf("lemonade: image without b64_json (url %q); ask for response_format b64_json", d.URL)
		}
		b, err := base64.StdEncoding.DecodeString(d.B64)
		if err != nil {
			return nil, err
		}
		out = append(out, b)
	}
	return out, nil
}

// Generate: POST /images/generations (txt2img).
func (c *Lemonade) Generate(j LemonadeJob) ([][]byte, error) {
	body := map[string]any{"model": j.Model, "prompt": j.Prompt, "size": j.Size, "steps": j.Steps,
		"cfg_scale": j.CFG, "seed": j.Seed, "n": max(1, j.N), "response_format": "b64_json"}
	if j.Negative != "" {
		body["negative_prompt"] = j.Negative
	}
	var r imagesResponse
	if err := c.postJSON("/images/generations", body, &r); err != nil {
		return nil, err
	}
	return decodeImages(r)
}

// Edit: POST /images/edits, multipart: image[] = the reference images (semantic guidance only: there
// is no ControlNet), optional mask, the prompt and sampling fields. Silhouette fidelity is the
// pipeline's job (rigsheet v2matte, v2gate), not the model's.
func (c *Lemonade) Edit(j LemonadeJob) ([][]byte, error) {
	var buf bytes.Buffer
	w := multipart.NewWriter(&buf)
	field := func(k, v string) { w.WriteField(k, v) }
	field("model", j.Model)
	field("prompt", j.Prompt)
	if j.Negative != "" {
		field("negative_prompt", j.Negative)
	}
	field("size", j.Size)
	field("n", fmt.Sprint(max(1, min(10, j.N))))
	field("steps", fmt.Sprint(j.Steps))
	field("cfg_scale", fmt.Sprint(j.CFG))
	field("seed", fmt.Sprint(j.Seed))
	field("response_format", "b64_json")
	file := func(k, p string) error {
		b, err := os.ReadFile(p)
		if err != nil {
			return err
		}
		fw, _ := w.CreateFormFile(k, filepath.Base(p))
		fw.Write(b)
		return nil
	}
	for _, p := range j.Refs {
		if err := file("image[]", p); err != nil {
			return nil, err
		}
	}
	if j.Mask != "" {
		if err := file("mask", j.Mask); err != nil {
			return nil, err
		}
	}
	w.Close()
	req, _ := http.NewRequest("POST", c.Base+"/images/edits", &buf)
	req.Header.Set("Content-Type", w.FormDataContentType())
	var r imagesResponse
	if err := c.do(req, &r); err != nil {
		return nil, err
	}
	return decodeImages(r)
}

// Upscale: POST /images/upscale {model, image: base64 PNG} (shape pending the host contract).
func (c *Lemonade) Upscale(j LemonadeJob) ([][]byte, error) {
	b, err := os.ReadFile(j.Image)
	if err != nil {
		return nil, err
	}
	var r imagesResponse
	if err := c.postJSON("/images/upscale", map[string]any{"model": j.Model, "image": base64.StdEncoding.EncodeToString(b),
		"response_format": "b64_json"}, &r); err != nil {
		return nil, err
	}
	return decodeImages(r)
}

// ReviewResult is the vision model's pick among the candidates (0-based) and its reason.
type ReviewResult struct {
	Pick   int    `json:"pick"`
	Reason string `json:"reason"`
	Model  string `json:"model"`
}

// Review: POST /chat/completions with the candidates as image_url data URIs; JSON out {pick, reason}.
func (c *Lemonade) Review(j LemonadeJob) (ReviewResult, error) {
	parts := []map[string]any{{"type": "text", "text": j.Prompt + fmt.Sprintf(
		"\nThere are %d candidate images, numbered 0 to %d in order. Answer only with JSON: {\"pick\": <number>, \"reason\": \"<one sentence>\"}.",
		len(j.Candidates), len(j.Candidates)-1)}}
	for _, p := range j.Candidates {
		b, err := os.ReadFile(p)
		if err != nil {
			return ReviewResult{}, err
		}
		parts = append(parts, map[string]any{"type": "image_url", "image_url": map[string]any{
			"url": "data:image/png;base64," + base64.StdEncoding.EncodeToString(b)}})
	}
	body := map[string]any{"model": j.Model, "messages": []map[string]any{{"role": "user", "content": parts}},
		"response_format": map[string]any{"type": "json_object"}, "temperature": 0}
	var r struct {
		Choices []struct {
			Message struct {
				Content string `json:"content"`
			} `json:"message"`
		} `json:"choices"`
	}
	if err := c.postJSON("/chat/completions", body, &r); err != nil {
		return ReviewResult{}, err
	}
	if len(r.Choices) == 0 {
		return ReviewResult{}, fmt.Errorf("lemonade review: no choices")
	}
	txt := strings.TrimSpace(r.Choices[0].Message.Content)
	if i, k := strings.Index(txt, "{"), strings.LastIndex(txt, "}"); i >= 0 && k > i {
		txt = txt[i : k+1] // tolerate a fenced or chatty answer
	}
	var out ReviewResult
	if err := json.Unmarshal([]byte(txt), &out); err != nil {
		return ReviewResult{}, fmt.Errorf("lemonade review: %v in %q", err, txt)
	}
	if out.Pick < 0 || out.Pick >= len(j.Candidates) {
		return ReviewResult{}, fmt.Errorf("lemonade review: pick %d out of range", out.Pick)
	}
	out.Model = j.Model
	return out, nil
}

func readJob(p string) LemonadeJob {
	b, err := os.ReadFile(p)
	if err != nil {
		fail("%v", err)
	}
	var j LemonadeJob
	if err := json.Unmarshal(b, &j); err != nil {
		fail("%s: %v", p, err)
	}
	return j
}

func writeImages(prefix string, ims [][]byte) []string {
	out := []string{}
	for k, b := range ims {
		p := fmt.Sprintf("%s_%d.png", prefix, k)
		if err := os.WriteFile(p, b, 0o644); err != nil {
			fail("%v", err)
		}
		out = append(out, p)
	}
	return out
}

func cmdLemonade(a []string) {
	if len(a) == 0 {
		fail("lemonade probe|generate|edit|upscale|review")
	}
	if a[0] == "probe" {
		base := ""
		if len(a) > 1 {
			base = a[1]
		}
		ids, err := NewLemonade(base, 3*time.Second).Models()
		if err != nil {
			fmt.Fprintln(os.Stderr, "lemonade: unreachable:", err)
			os.Exit(1)
		}
		fmt.Println(strings.Join(ids, "\n"))
		return
	}
	j := readJob(a[1])
	c := NewLemonade(j.Base, time.Duration(max(60, j.TimeoutS))*time.Second)
	var ims [][]byte
	var err error
	switch a[0] {
	case "generate":
		ims, err = c.Generate(j)
	case "edit":
		ims, err = c.Edit(j)
	case "upscale":
		ims, err = c.Upscale(j)
	case "review":
		r, err := c.Review(j)
		if err != nil {
			fail("%v", err)
		}
		b, _ := json.Marshal(r)
		fmt.Println(string(b))
		return
	default:
		fail("lemonade: unknown verb %s", a[0])
	}
	if err != nil {
		fail("%v", err)
	}
	b, _ := json.Marshal(writeImages(j.OutPrefix, ims))
	fmt.Println(string(b))
}

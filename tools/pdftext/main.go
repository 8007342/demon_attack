// pdftext: minimal, stdlib-only text extraction for simple PDFs (Skia/Google Docs output:
// FlateDecode content streams, Type0 Identity-H fonts with ToUnicode CMaps).
// Usage: pdftext file.pdf > out.txt
package main

import (
	"bytes"
	"compress/zlib"
	"fmt"
	"io"
	"math"
	"os"
	"regexp"
	"sort"
	"strconv"
	"strings"
)

type obj struct {
	dict   string
	stream []byte
}

var objRe = regexp.MustCompile(`(?s)(\d+) 0 obj\s*(.*?)endobj`)

func parse(data []byte) map[int]*obj {
	m := map[int]*obj{}
	for _, mm := range objRe.FindAllSubmatchIndex(data, -1) {
		n, _ := strconv.Atoi(string(data[mm[2]:mm[3]]))
		body := data[mm[4]:mm[5]]
		o := &obj{}
		if i := bytes.Index(body, []byte("stream")); i >= 0 && bytes.Contains(body[:i], []byte("<<")) {
			o.dict = string(body[:i])
			s := body[i+len("stream"):]
			s = bytes.TrimLeft(s, "\r\n")
			if j := bytes.LastIndex(s, []byte("endstream")); j >= 0 {
				s = s[:j]
			}
			if strings.Contains(o.dict, "/FlateDecode") {
				r, err := zlib.NewReader(bytes.NewReader(s))
				if err == nil {
					d, _ := io.ReadAll(r)
					s = d
				}
			}
			o.stream = s
		} else {
			o.dict = string(body)
		}
		m[n] = o
	}
	return m
}

func ref(dict, key string) int {
	re := regexp.MustCompile(regexp.QuoteMeta(key) + `\s+(\d+) 0 R`)
	if mm := re.FindStringSubmatch(dict); mm != nil {
		n, _ := strconv.Atoi(mm[1])
		return n
	}
	return -1
}

func hexBytes(h string) []byte {
	h = strings.Map(func(r rune) rune {
		if strings.ContainsRune("0123456789abcdefABCDEF", r) {
			return r
		}
		return -1
	}, h)
	if len(h)%2 == 1 {
		h += "0"
	}
	b := make([]byte, len(h)/2)
	for i := range b {
		v, _ := strconv.ParseUint(h[2*i:2*i+2], 16, 8)
		b[i] = byte(v)
	}
	return b
}

func utf16hex(h string) string {
	b := hexBytes(h)
	var rs []rune
	for i := 0; i+1 < len(b); i += 2 {
		u := rune(b[i])<<8 | rune(b[i+1])
		if u >= 0xD800 && u < 0xDC00 && i+3 < len(b) {
			l := rune(b[i+2])<<8 | rune(b[i+3])
			rs = append(rs, (u-0xD800)<<10+(l-0xDC00)+0x10000)
			i += 2
			continue
		}
		rs = append(rs, u)
	}
	return string(rs)
}

func cmap(s string) map[int]string {
	m := map[int]string{}
	hx := `<([0-9A-Fa-f]+)>`
	for _, blk := range regexp.MustCompile(`(?s)beginbfchar(.*?)endbfchar`).FindAllStringSubmatch(s, -1) {
		for _, p := range regexp.MustCompile(hx+`\s*`+hx).FindAllStringSubmatch(blk[1], -1) {
			k, _ := strconv.ParseInt(p[1], 16, 64)
			m[int(k)] = utf16hex(p[2])
		}
	}
	for _, blk := range regexp.MustCompile(`(?s)beginbfrange(.*?)endbfrange`).FindAllStringSubmatch(s, -1) {
		for _, p := range regexp.MustCompile(hx+`\s*`+hx+`\s*(<[0-9A-Fa-f]+>|\[[^\]]*\])`).FindAllStringSubmatch(blk[1], -1) {
			lo, _ := strconv.ParseInt(p[1], 16, 64)
			hi, _ := strconv.ParseInt(p[2], 16, 64)
			if strings.HasPrefix(p[3], "[") {
				arr := regexp.MustCompile(hx).FindAllStringSubmatch(p[3], -1)
				for i := lo; i <= hi && int(i-lo) < len(arr); i++ {
					m[int(i)] = utf16hex(arr[i-lo][1])
				}
			} else {
				base := []rune(utf16hex(strings.Trim(p[3], "<>")))
				for i := lo; i <= hi; i++ {
					r := append([]rune{}, base...)
					r[len(r)-1] += rune(i - lo)
					m[int(i)] = string(r)
				}
			}
		}
	}
	return m
}

var tokRe = regexp.MustCompile(`(?s)<[0-9A-Fa-f\s]*>|\((?:\\.|[^\\)])*\)|\[|\]|/[^\s/\[\]()<>]+|[-+]?\d*\.?\d+|[A-Za-z'"*]+`)

func main() {
	data, err := os.ReadFile(os.Args[1])
	if err != nil {
		panic(err)
	}
	objs := parse(data)
	// pages in /Kids order of the root /Pages node(s)
	var pages []int
	var walk func(n int)
	walk = func(n int) {
		o := objs[n]
		if o == nil {
			return
		}
		if strings.Contains(o.dict, "/Type /Page\n") || regexp.MustCompile(`/Type\s*/Page\b[^s]`).MatchString(o.dict) {
			pages = append(pages, n)
			return
		}
		if mm := regexp.MustCompile(`(?s)/Kids\s*\[(.*?)\]`).FindStringSubmatch(o.dict); mm != nil {
			for _, k := range regexp.MustCompile(`(\d+) 0 R`).FindAllStringSubmatch(mm[1], -1) {
				v, _ := strconv.Atoi(k[1])
				walk(v)
			}
		}
	}
	var roots []int
	for n, o := range objs {
		if regexp.MustCompile(`/Type\s*/Pages`).MatchString(o.dict) && !strings.Contains(o.dict, "/Parent") {
			roots = append(roots, n)
		}
	}
	sort.Ints(roots)
	for _, r := range roots {
		walk(r)
	}
	for pi, pn := range pages {
		pd := objs[pn].dict
		fonts := map[string]map[int]string{}
		if mm := regexp.MustCompile(`(?s)/Font\s*<<(.*?)>>`).FindStringSubmatch(pd); mm != nil {
			for _, f := range regexp.MustCompile(`/(\w+)\s+(\d+) 0 R`).FindAllStringSubmatch(mm[1], -1) {
				fn, _ := strconv.Atoi(f[2])
				if tu := ref(objs[fn].dict, "/ToUnicode"); tu >= 0 {
					fonts[f[1]] = cmap(string(objs[tu].stream))
				}
			}
		}
		content := objs[ref(pd, "/Contents")].stream
		var out strings.Builder
		var stack []string
		cur := map[int]string{}
		lastY := math.NaN()
		ty, tmF, cmY := 0.0, 0.0, 0.0
		decode := func(t string) string {
			if strings.HasPrefix(t, "<") {
				b := hexBytes(t[1 : len(t)-1])
				var s strings.Builder
				for i := 0; i+1 < len(b); i += 2 {
					c := int(b[i])<<8 | int(b[i+1])
					if u, ok := cur[c]; ok {
						s.WriteString(u)
					} else {
						fmt.Fprintf(&s, "�")
					}
				}
				return s.String()
			}
			return t[1 : len(t)-1]
		}
		newY := func() {
			y := cmY + 0.75*(tmF-ty)
			if !math.IsNaN(lastY) && math.Abs(y-lastY) > 3 {
				out.WriteString("\n")
			}
			lastY = y
		}
		toks := tokRe.FindAllString(string(content), -1)
		for i := 0; i < len(toks); i++ {
			t := toks[i]
			switch t {
			case "cm":
				if len(stack) >= 6 {
					cmY, _ = strconv.ParseFloat(stack[len(stack)-1], 64)
				}
				stack = nil
			case "BT":
				ty = 0
				stack = nil
			case "Tf":
				if len(stack) >= 2 {
					cur = fonts[strings.TrimPrefix(stack[len(stack)-2], "/")]
				}
				stack = nil
			case "Tm":
				if len(stack) >= 6 {
					tmF, _ = strconv.ParseFloat(stack[len(stack)-1], 64)
					ty = 0
				}
				stack = nil
			case "Td", "TD":
				if len(stack) >= 2 {
					dy, _ := strconv.ParseFloat(stack[len(stack)-1], 64)
					ty += dy
				}
				stack = nil
			case "T*":
				out.WriteString("\n")
				stack = nil
			case "Tj", "'", "\"":
				if len(stack) > 0 {
					newY()
					out.WriteString(decode(stack[len(stack)-1]))
				}
				stack = nil
			case "[":
				var parts []string
				j := i + 1
				for ; j < len(toks) && toks[j] != "]"; j++ {
					parts = append(parts, toks[j])
				}
				i = j
				stack = append(stack, "\x00ARR")
				arr := parts
				if i+1 < len(toks) && toks[i+1] == "TJ" {
					for _, p := range arr {
						if strings.HasPrefix(p, "<") || strings.HasPrefix(p, "(") {
							out.WriteString(decode(p))
						} else if v, err := strconv.ParseFloat(p, 64); err == nil && v < -200 {
							out.WriteString(" ")
						}
					}
					i++
					stack = nil
				}
			default:
				if strings.HasPrefix(t, "/") || strings.HasPrefix(t, "<") || strings.HasPrefix(t, "(") || (len(t) > 0 && (t[0] == '-' || t[0] == '+' || t[0] == '.' || (t[0] >= '0' && t[0] <= '9'))) {
					stack = append(stack, t)
				} else {
					stack = nil
				}
			}
		}
		fmt.Printf("=== page %d ===\n%s\n", pi+1, out.String())
	}
}

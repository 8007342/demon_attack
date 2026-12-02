package main

// boss-rig-v2 (openspec/changes/boss-rig-v2): the layer pipeline after tools/rigkit/layers.py.
//
//	rigsheet v2lineart OUT HULL                     lineart per view (composite) and per layer, from nd + mat
//	rigsheet v2shade OUT HULL                       the rig-only finish backend: shaded RGBA per view and layer
//	rigsheet v2matte OUT HULL VIEW FIN.png          project a finished view onto its layers (hard matte) + gate
//	rigsheet v2gate OUT HULL VIEW FIN.png [KEY] [--windows R.png]  silhouette IoU (FIN) and anchor gate (R, else FIN)
//	rigsheet v2windows OUT HULL VIEW FIN.png R.png [KEY]  hard matte + the rig's functional windows restored (v2windows.go)
//	rigsheet v2winsheet OUT SHEET.png TITLE KEY HULL:VIEW:FIN:R:LABEL...  before/after sheet of v2windows
//	rigsheet v2manifest OUT HULL                    parts.json (demon-attack.boss-parts/v1): layers, draw order, debris
//	rigsheet v2budget OUT HULL                      resident RGBA of the stored layers, per candidate grid
//	rigsheet v2sheet OUT HULL SHEET.png             contact sheet: tilt parallax + exploded breakaway layers
//	rigsheet v2bench OUT HULL DIR SIZE VIEW...      benchmark bundle: clay, depth, lineart, id at SIZE^2 + bundle.json
//
// OUT is the layers.py output root; everything reads OUT/<hull>/v2/parts.raw.json.

import (
	"encoding/json"
	"fmt"
	"image"
	"image/color"
	"image/draw"
	"image/png"
	"math"
	"os"
	"path/filepath"
	"sort"
	"strings"
)

type v2Comp struct {
	Root    [2]float64 `json:"root"`
	Axis    [2]float64 `json:"axis"`
	Length  float64    `json:"length"`
	Size    string     `json:"size"`
	Release string     `json:"release"`
	Rect    [4]int     `json:"rect_px"`
}

type v2Layer struct {
	Rect  [4]int     `json:"rect_px"`
	Pivot [2]float64 `json:"pivot"`
	Root  [2]float64 `json:"root"`
	Depth float64    `json:"depth"`
	Comps []v2Comp   `json:"components"`
}

type v2Group struct {
	ID      string     `json:"id"`
	Inst    string     `json:"inst"`
	Slot    string     `json:"slot"`
	Set     string     `json:"set"`
	Kind    string     `json:"kind"`
	Release string     `json:"release"`
	Seq     int        `json:"seq"`
	Thin    bool       `json:"thin"`
	Mount   string     `json:"mount"`
	Mirror  int        `json:"mirror"`
	Core    bool       `json:"core"`
	Pivot3  [3]float64 `json:"pivot3"`
	Root3   [3]float64 `json:"root3"`
}

type v2View struct {
	Pitch   float64                    `json:"pitch"`
	Heading float64                    `json:"heading"`
	Bank    float64                    `json:"bank"`
	Hero    bool                       `json:"hero"`
	Anchors map[string]json.RawMessage `json:"anchors"`
	Layers  map[string]v2Layer         `json:"layers"`
}

type v2Raw struct {
	Family   string             `json:"family"`
	Hull     string             `json:"hull"`
	Title    string             `json:"title"`
	Tour     int                `json:"tour"`
	Texel    map[string]float64 `json:"texel"`
	PPU      float64            `json:"ppu"`
	Frame    [4]float64         `json:"frame"`
	Size     [2]int             `json:"size"`
	Codes    map[string]int     `json:"material_codes"`
	Stages   []string           `json:"stages"`
	Hero     string             `json:"hero"`
	Groups   []v2Group          `json:"groups"`
	Views    map[string]v2View  `json:"views"`
	Timing   map[string]float64 `json:"timing"`
	PeakRSS  float64            `json:"peak_rss_mb"`
	dir      string
	fam      map[string]any
	tagOf    map[int]string
	groupIdx map[string]int
}

func readV2(out, hull string) *v2Raw {
	d := filepath.Join(out, hull, "v2")
	b, err := os.ReadFile(filepath.Join(d, "parts.raw.json"))
	if err != nil {
		fail("%v", err)
	}
	var r v2Raw
	if err := json.Unmarshal(b, &r); err != nil {
		fail("%v", err)
	}
	r.dir = d
	fb, err := os.ReadFile(filepath.Join(repoRoot(), r.Family))
	if err != nil {
		fail("%v", err)
	}
	json.Unmarshal(fb, &r.fam)
	r.tagOf = map[int]string{}
	for t, c := range r.Codes {
		r.tagOf[c] = t
	}
	r.groupIdx = map[string]int{}
	for i, g := range r.Groups {
		r.groupIdx[g.ID] = i
	}
	return &r
}

func (r *v2Raw) group(id string) *v2Group { return &r.Groups[r.groupIdx[id]] }

func (r *v2Raw) viewTags() []string {
	ts := make([]string, 0, len(r.Views))
	for t := range r.Views {
		ts = append(ts, t)
	}
	sort.Strings(ts)
	return ts
}

// texel of a group's instance (its texel class: the prow and gates are core, the rest mass)
func (r *v2Raw) texelOf(g *v2Group) float64 {
	cls := "mass"
	if sl, ok := r.fam["slots"].(map[string]any)[g.Slot].(map[string]any); ok {
		if t, ok := sl["texel"].(string); ok {
			cls = t
		}
	}
	if v, ok := r.Texel[cls]; ok {
		return v
	}
	return r.Texel["mass"]
}

func (r *v2Raw) finish() map[string]any { return r.fam["finish"].(map[string]any) }

// nd: a decoded normal+depth pass. nx, ny in [-1, 1], depth in [0, 1] (1 = near), a = covered.
type nd struct {
	w, h      int
	nx, ny, d []float64
	a         []bool
}

func loadND(p string) *nd {
	f, err := os.Open(p)
	if err != nil {
		fail("%v", err)
	}
	defer f.Close()
	im, err := png.Decode(f)
	if err != nil {
		fail("%s: %v", p, err)
	}
	b := im.Bounds()
	o := &nd{w: b.Dx(), h: b.Dy()}
	n := o.w * o.h
	o.nx, o.ny, o.d, o.a = make([]float64, n), make([]float64, n), make([]float64, n), make([]bool, n)
	if im64, ok := im.(*image.NRGBA64); ok { // the fast path: Blender writes 16-bit straight RGBA
		for y := 0; y < o.h; y++ {
			for x := 0; x < o.w; x++ {
				p := im64.Pix[y*im64.Stride+x*8:]
				i := y*o.w + x
				if int(p[6])<<8|int(p[7]) < 0x8000 {
					continue
				}
				o.a[i] = true
				o.nx[i] = 2*float64(int(p[0])<<8|int(p[1]))/65535 - 1
				o.ny[i] = 2*float64(int(p[2])<<8|int(p[3]))/65535 - 1
				o.d[i] = float64(int(p[4])<<8|int(p[5])) / 65535
			}
		}
		return o
	}
	for y := 0; y < o.h; y++ {
		for x := 0; x < o.w; x++ {
			rr, gg, bb, al := im.At(b.Min.X+x, b.Min.Y+y).RGBA()
			i := y*o.w + x
			if al < 0x8000 {
				continue
			}
			o.a[i] = true
			o.nx[i] = 2*float64(rr)/float64(al) - 1
			o.ny[i] = 2*float64(gg)/float64(al) - 1
			o.d[i] = float64(bb) / float64(al)
		}
	}
	return o
}

// lineart: silhouette, depth steps, creases and material/group borders, black on white
// (alpha = coverage dilated by one pixel), the reference the edit models take.
func lineart(n0 *nd, mat *image.NRGBA, depthStep, crease float64) *image.NRGBA {
	n := smoothND(n0, 2) // the displaced surfaces' texel-scale normal noise is not a crease
	out := image.NewNRGBA(image.Rect(0, 0, n.w, n.h))
	edge := func(i, j int) bool {
		if n.a[i] != n.a[j] {
			return true
		}
		if !n.a[i] {
			return false
		}
		if math.Abs(n.d[i]-n.d[j]) > depthStep {
			return true
		}
		zi := math.Sqrt(math.Max(0, 1-n.nx[i]*n.nx[i]-n.ny[i]*n.ny[i]))
		zj := math.Sqrt(math.Max(0, 1-n.nx[j]*n.nx[j]-n.ny[j]*n.ny[j]))
		if n.nx[i]*n.nx[j]+n.ny[i]*n.ny[j]+zi*zj < crease {
			return true
		}
		if mat != nil { // material and part borders
			pi, pj := mat.Pix[i*4:i*4+2], mat.Pix[j*4:j*4+2]
			return pi[0] != pj[0] || pi[1] != pj[1]
		}
		return false
	}
	for y := 0; y < n.h; y++ {
		for x := 0; x < n.w; x++ {
			i := y*n.w + x
			e := (x+1 < n.w && edge(i, i+1)) || (y+1 < n.h && edge(i, i+n.w))
			c := uint8(255)
			if e {
				c = 0
			}
			k := i * 4
			out.Pix[k], out.Pix[k+1], out.Pix[k+2], out.Pix[k+3] = c, c, c, 255
		}
	}
	return out
}

func cmdV2Lineart(a []string) {
	r := readV2(a[0], a[1])
	for _, t := range r.viewTags() {
		d := filepath.Join(r.dir, t)
		saveFast(filepath.Join(d, "comp_lineart.png"), lineart(loadND(filepath.Join(d, "comp_nd.png")), load(filepath.Join(d, "comp_mat.png")), 0.012, 0.6))
		for id := range r.Views[t].Layers {
			saveFast(filepath.Join(d, "L_"+id+"_lineart.png"), lineart(loadND(filepath.Join(d, "L_"+id+"_nd.png")), load(filepath.Join(d, "L_"+id+"_mat.png")), 0.012, 0.6))
		}
	}
	fmt.Printf("%s: lineart for %d views\n", r.Hull, len(r.Views))
}

// saveFast: intermediate outputs (lineart, finished layers) at the default PNG compression
func saveFast(p string, im image.Image) {
	f, err := os.Create(p)
	if err != nil {
		fail("%v", err)
	}
	if err := png.Encode(f, im); err != nil {
		fail("%v", err)
	}
	f.Close()
}

// smoothND: a (2r+1)^2 box blur of the normals inside the coverage (depth kept).
func smoothND(n *nd, r int) *nd {
	o := &nd{w: n.w, h: n.h, nx: make([]float64, len(n.nx)), ny: make([]float64, len(n.ny)), d: n.d, a: n.a}
	tmpx, tmpy := make([]float64, len(n.nx)), make([]float64, len(n.ny))
	pass := func(sx, sy, dx, dy []float64, horiz bool) {
		for y := 0; y < n.h; y++ {
			for x := 0; x < n.w; x++ {
				i := y*n.w + x
				if !n.a[i] {
					continue
				}
				var ax, ay, c float64
				for k := -r; k <= r; k++ {
					xx, yy := x, y
					if horiz {
						xx += k
					} else {
						yy += k
					}
					if xx < 0 || yy < 0 || xx >= n.w || yy >= n.h {
						continue
					}
					j := yy*n.w + xx
					if n.a[j] {
						ax, ay, c = ax+sx[j], ay+sy[j], c+1
					}
				}
				dx[i], dy[i] = ax/c, ay/c
			}
		}
	}
	pass(n.nx, n.ny, tmpx, tmpy, true)
	pass(tmpx, tmpy, o.nx, o.ny, false)
	return o
}

// ---------------------------------------------------------------- rig-only finish

type shader struct {
	ramps  map[string][]color.NRGBA
	rampOf map[string]string
	glow   map[string]bool
	light  [3]float64
	rim    float64
	ink    color.NRGBA
	tagOf  map[int]string
}

func newShader(r *v2Raw) *shader {
	f := r.finish()
	s := &shader{ramps: map[string][]color.NRGBA{}, rampOf: map[string]string{}, glow: map[string]bool{}, tagOf: r.tagOf}
	for k, v := range r.fam["palettes"].(map[string]any)["ramps"].(map[string]any) {
		for _, h := range v.([]any) {
			s.ramps[k] = append(s.ramps[k], hex(h.(string)))
		}
	}
	for k, v := range f["ramp_of"].(map[string]any) {
		s.rampOf[k] = v.(string)
	}
	for _, v := range f["glow"].([]any) {
		s.glow[v.(string)] = true
	}
	l := f["light"].([]any)
	ln := math.Sqrt(l[0].(float64)*l[0].(float64) + l[1].(float64)*l[1].(float64) + l[2].(float64)*l[2].(float64))
	for i := range s.light {
		s.light[i] = l[i].(float64) / ln
	}
	s.rim = f["rim"].(float64)
	s.ink = hex(f["ink"].(string))
	return s
}

// shade: a stylised cel ramp from the normal, depth and lineart; alpha = the mat alpha (hard matte).
func (s *shader) shade(n *nd, mat, line *image.NRGBA) *image.NRGBA {
	out := image.NewNRGBA(image.Rect(0, 0, n.w, n.h))
	N := n.w * n.h
	val := make([]float64, N)
	ok := func(i int) bool { return mat.Pix[i*4+3] >= 128 && n.a[i] }
	for i := 0; i < N; i++ {
		if !ok(i) {
			continue
		}
		nz := math.Sqrt(math.Max(0, 1-n.nx[i]*n.nx[i]-n.ny[i]*n.ny[i]))
		lam := math.Max(0, n.nx[i]*s.light[0]+n.ny[i]*s.light[1]+nz*s.light[2])
		val[i] = 0.10 + 0.62*lam + 0.22*n.d[i] + s.rim*math.Pow(1-nz, 3)
	}
	// a 5 x 5 box blur inside each material (the displaced surfaces' normals are noisy at texel
	// scale; the painted look wants their shading, not their speckle)
	sm := make([]float64, N)
	for y := 0; y < n.h; y++ {
		for x := 0; x < n.w; x++ {
			i := y*n.w + x
			if !ok(i) {
				continue
			}
			code := mat.Pix[i*4]
			var acc, cnt float64
			for dy := -2; dy <= 2; dy++ {
				for dx := -2; dx <= 2; dx++ {
					xx, yy := x+dx, y+dy
					if xx < 0 || yy < 0 || xx >= n.w || yy >= n.h {
						continue
					}
					j := yy*n.w + xx
					if ok(j) && mat.Pix[j*4] == code {
						acc += val[j]
						cnt++
					}
				}
			}
			sm[i] = acc / cnt
		}
	}
	for i := 0; i < N; i++ {
		k := i * 4
		if !ok(i) {
			continue
		}
		tag := s.tagOf[int(mat.Pix[k])]
		ramp := s.ramps[s.rampOf[tag]]
		if len(ramp) == 0 {
			ramp = s.ramps["chitin"]
		}
		v := sm[i]
		if s.glow[tag] {
			v = 0.55 + 0.45*v
		}
		// two-level posterised lerp along the ramp: painted bands, not hard cel steps
		f := math.Max(0, math.Min(1, v)) * float64(len(ramp)-1)
		a := int(f)
		b := min(a+1, len(ramp)-1)
		t := math.Round((f-float64(a))*2) / 2
		ca, cb := ramp[a], ramp[b]
		lerp := func(x, y uint8) uint8 { return uint8(float64(x)*(1-t) + float64(y)*t) }
		c := color.NRGBA{lerp(ca.R, cb.R), lerp(ca.G, cb.G), lerp(ca.B, cb.B), 255}
		if line != nil && line.Pix[k] == 0 && !s.glow[tag] {
			c = color.NRGBA{uint8((int(c.R) + int(s.ink.R)) / 2), uint8((int(c.G) + int(s.ink.G)) / 2), uint8((int(c.B) + int(s.ink.B)) / 2), 255}
		}
		out.Pix[k], out.Pix[k+1], out.Pix[k+2], out.Pix[k+3] = c.R, c.G, c.B, 255
	}
	return out
}

func cmdV2Shade(a []string) {
	r := readV2(a[0], a[1])
	s := newShader(r)
	n := 0
	for _, t := range r.viewTags() {
		d := filepath.Join(r.dir, t)
		ld := func(p string) *image.NRGBA {
			if _, err := os.Stat(p); err != nil {
				return nil
			}
			return load(p)
		}
		saveFast(filepath.Join(d, "fin_comp.png"), s.shade(loadND(filepath.Join(d, "comp_nd.png")), load(filepath.Join(d, "comp_mat.png")), ld(filepath.Join(d, "comp_lineart.png"))))
		for id := range r.Views[t].Layers {
			saveFast(filepath.Join(d, "fin_L_"+id+".png"), s.shade(loadND(filepath.Join(d, "L_"+id+"_nd.png")), load(filepath.Join(d, "L_"+id+"_mat.png")), ld(filepath.Join(d, "L_"+id+"_lineart.png"))))
			n++
		}
	}
	fmt.Printf("%s: rig-only finish, %d views, %d layers\n", r.Hull, len(r.Views), n)
}

// ---------------------------------------------------------------- matte and gate

// v2matte: the projection bake for a generative finish. The finished view (any backend, in the
// render frame) is cut by each layer's own mat alpha (hard matte); where a layer is occluded in the
// composite, its texels come from the rig-only under-paint (fin_L_ from v2shade), so a released
// part never shows a hole.
func cmdV2Matte(a []string) {
	r := readV2(a[0], a[1])
	t, fin := a[2], load(a[3])
	d := filepath.Join(r.dir, t)
	comp := load(filepath.Join(d, "comp_mat.png"))
	if fin.Bounds() != comp.Bounds() {
		fin = resize(fin, comp.Bounds().Dx(), comp.Bounds().Dy())
	}
	for id, L := range r.Views[t].Layers {
		gi := uint8(r.groupIdx[id] + 1)
		m := load(filepath.Join(d, "L_"+id+"_mat.png"))
		under := load(filepath.Join(d, "fin_L_"+id+".png"))
		out := image.NewNRGBA(m.Bounds())
		for y := 0; y < m.Bounds().Dy(); y++ {
			for x := 0; x < m.Bounds().Dx(); x++ {
				k := y*m.Stride + x*4
				if m.Pix[k+3] < 128 {
					continue
				}
				gx, gy := L.Rect[0]+x, L.Rect[1]+y
				ck := gy*comp.Stride + gx*4
				src := under.Pix[k : k+4]
				if gx < comp.Bounds().Dx() && gy < comp.Bounds().Dy() && comp.Pix[ck+1] == gi && comp.Pix[ck+3] >= 128 {
					src = fin.Pix[ck : ck+4] // visible in the composite: the finished pixel
				}
				copy(out.Pix[k:k+4], src)
				out.Pix[k+3] = 255
			}
		}
		saveFast(filepath.Join(d, "fin_L_"+id+".png"), out)
	}
	fmt.Printf("%s %s: %d layers matted from %s\n", r.Hull, t, len(r.Views[t].Layers), a[3])
}

type gateResult struct {
	IoU     float64            `json:"iou"`
	Anchors map[string]float64 `json:"anchor_err_px"`
	Windows bool               `json:"windows_restored,omitempty"`
	Pass    bool               `json:"pass"`
	Notes   []string           `json:"notes,omitempty"`
}

// gateView: the finished image's own silhouette (alpha, or not-key when a key colour is given) against
// the mat alpha, and each dark functional window (core, bays) found back within anchor_px. With
// win (the v2windows output), the anchors are read on it instead: the rig owns the windows, the
// model's silhouette is still what IoU measures.
func gateView(r *v2Raw, t string, fin *image.NRGBA, key *color.NRGBA, win *image.NRGBA) gateResult {
	d := filepath.Join(r.dir, t)
	m := load(filepath.Join(d, "comp_mat.png"))
	if fin.Bounds() != m.Bounds() {
		fin = resize(fin, m.Bounds().Dx(), m.Bounds().Dy())
	}
	gt := r.finish()["gate"].(map[string]any)
	inter, uni := 0, 0
	keyed := keyTest(fin, key)
	solid := func(k int) bool {
		if key != nil {
			return !keyed(k)
		}
		return fin.Pix[k+3] >= 128
	}
	for k := 0; k < len(m.Pix); k += 4 {
		A, B := m.Pix[k+3] >= 128, solid(k)
		if A && B {
			inter++
		}
		if A || B {
			uni++
		}
	}
	res := gateResult{IoU: float64(inter) / math.Max(1, float64(uni))}
	if win != nil {
		if win.Bounds() != m.Bounds() {
			fail("v2gate --windows: %v, want %v", win.Bounds(), m.Bounds())
		}
		res.Anchors = anchorErrors(m, win, funcWindows(r, t), r.Codes["dark"], func(k int) bool { return win.Pix[k+3] >= 128 })
		res.Windows = true
	} else {
		res.Anchors = anchorErrors(m, fin, funcWindows(r, t), r.Codes["dark"], solid)
	}
	res.Pass = res.IoU >= gt["iou"].(float64)
	names := []string{}
	for n := range res.Anchors {
		names = append(names, n)
	}
	sort.Strings(names)
	for _, n := range names {
		if e := res.Anchors[n]; e > gt["anchor_px"].(float64) {
			res.Pass = false
			res.Notes = append(res.Notes, fmt.Sprintf("%s off by %.1f px", n, e))
		}
	}
	return res
}

// rigsheet v2gate OUT HULL VIEW FIN.png [KEY] [--windows RESTORED.png]
func cmdV2Gate(a []string) {
	var win *image.NRGBA
	rest := []string{}
	for i := 0; i < len(a); i++ {
		if a[i] == "--windows" && i+1 < len(a) {
			win = load(a[i+1])
			i++
			continue
		}
		rest = append(rest, a[i])
	}
	a = rest
	r := readV2(a[0], a[1])
	var key *color.NRGBA
	if len(a) > 4 {
		k := hex(a[4])
		key = &k
	}
	res := gateView(r, a[2], load(a[3]), key, win)
	b, _ := json.Marshal(res)
	fmt.Println(string(b))
	if !res.Pass {
		os.Exit(3)
	}
}

// ---------------------------------------------------------------- manifest (demon-attack.boss-parts/v1)

type partsLayer struct {
	ID    string     `json:"id"`
	File  string     `json:"file"`
	Texel float64    `json:"texel"`
	Size  [2]int     `json:"size"`
	DXY   [2]float64 `json:"dxy"`
	Pivot [2]float64 `json:"pivot"`
	Root  [2]float64 `json:"root"`
	Order int        `json:"order"`
	Pack  string     `json:"pack"`
	Bytes int        `json:"bytes"`
	Comps []v2Comp   `json:"components,omitempty"`
}

type partsView struct {
	Tag     string       `json:"tag"`
	Pitch   float64      `json:"pitch"`
	Heading float64      `json:"heading"`
	Bank    float64      `json:"bank"`
	Stores  string       `json:"stores"`
	Layers  []partsLayer `json:"layers"`
}

type partsManifest struct {
	Schema   string         `json:"schema"`
	Notes    string         `json:"notes"`
	Family   string         `json:"family"`
	Hull     string         `json:"hull"`
	Title    string         `json:"title"`
	Tour     int            `json:"tour"`
	Backend  string         `json:"backend"`
	Stages   []string       `json:"stages"`
	Hero     string         `json:"hero"`
	Mirror   string         `json:"mirror"`
	Parts    []partsPart    `json:"parts"`
	Views    []partsView    `json:"views"`
	Resident map[string]any `json:"resident"`
}

type partsPart struct {
	ID      string     `json:"id"`
	Inst    string     `json:"inst"`
	Slot    string     `json:"slot"`
	Set     string     `json:"set"`
	Kind    string     `json:"kind"`
	Release string     `json:"release"`
	Seq     int        `json:"seq"`
	Thin    bool       `json:"thin"`
	Mirror  string     `json:"mirror_of,omitempty"`
	Pivot3  [3]float64 `json:"pivot3"`
	Root3   [3]float64 `json:"root3"`
}

// drawOrder: back to front, from the per-pixel depth of every overlapping pair of layers (the one
// nearer the camera on most shared texels draws later), topologically sorted; ties and cycles fall
// back to the mean depth.
func drawOrder(r *v2Raw, t string) []string {
	d := filepath.Join(r.dir, t)
	ids := []string{}
	nds := map[string]*nd{}
	for id := range r.Views[t].Layers {
		ids = append(ids, id)
		nds[id] = loadND(filepath.Join(d, "L_"+id+"_nd.png"))
	}
	// ties (a mirrored pair at h = 0, b = 0 has one depth) break on the id: the map's order is random,
	// and an unstable tie made parts.json, and so lib/game/boss_rig_parts.dart, differ run to run
	sort.Slice(ids, func(i, j int) bool {
		di, dj := r.Views[t].Layers[ids[i]].Depth, r.Views[t].Layers[ids[j]].Depth
		if di != dj {
			return di < dj
		}
		return ids[i] < ids[j]
	})
	before := map[string]map[string]bool{} // before[a][b]: a draws before b
	for _, a := range ids {
		before[a] = map[string]bool{}
	}
	for i, a := range ids {
		ra := r.Views[t].Layers[a].Rect
		for _, b := range ids[i+1:] {
			rb := r.Views[t].Layers[b].Rect
			x0, y0 := max(ra[0], rb[0]), max(ra[1], rb[1])
			x1, y1 := min(ra[0]+ra[2], rb[0]+rb[2]), min(ra[1]+ra[3], rb[1]+rb[3])
			if x0 >= x1 || y0 >= y1 {
				continue
			}
			na, nb := nds[a], nds[b]
			aFront, bFront := 0, 0
			for y := y0; y < y1; y++ {
				for x := x0; x < x1; x++ {
					ia, ib := (y-ra[1])*na.w+(x-ra[0]), (y-rb[1])*nb.w+(x-rb[0])
					if ia < 0 || ib < 0 || ia >= len(na.a) || ib >= len(nb.a) || !na.a[ia] || !nb.a[ib] {
						continue
					}
					if na.d[ia] > nb.d[ib] {
						aFront++
					} else if nb.d[ib] > na.d[ia] {
						bFront++
					}
				}
			}
			if aFront > bFront {
				before[b][a] = true
			} else if bFront > aFront {
				before[a][b] = true
			}
		}
	}
	// Kahn's sort, picking the farthest (lowest mean depth) ready layer first
	indeg := map[string]int{}
	for _, a := range ids {
		for b := range before[a] {
			indeg[b]++
		}
	}
	out, done := []string{}, map[string]bool{}
	for len(out) < len(ids) {
		pick := ""
		for _, a := range ids {
			if !done[a] && indeg[a] == 0 {
				pick = a
				break
			}
		}
		if pick == "" { // a cycle: break it at the farthest remaining layer
			for _, a := range ids {
				if !done[a] {
					pick = a
					break
				}
			}
		}
		done[pick] = true
		out = append(out, pick)
		for b := range before[pick] {
			indeg[b]--
		}
	}
	return out
}

func cmdV2Manifest(a []string) {
	r := readV2(a[0], a[1])
	backend := "rig-only"
	if len(a) > 2 {
		backend = a[2]
	}
	m := partsManifest{Schema: "demon-attack.boss-parts/v1", Family: r.Family, Hull: r.Hull, Title: r.Title, Tour: r.Tour,
		Backend: backend, Stages: r.Stages, Hero: r.Hero,
		Notes:  "openspec/changes/boss-rig-v2/design.md section 1. Arena units, x right, y down, from the carrier centre in the given view. A layer is drawn at dxy scaled by 1/texel, in order (back to front). Each part leaves at its release stage; components of a thin layer may leave earlier (their own release) and are cut from the layer by rect_px. Views not listed are mirrors: (p, -h, -b) draws (p, h, b) flipped about x = 0 with L/R ids swapped.",
		Mirror: "x-mirror: view (p,-h,-b) = flip of (p,h,b); part id suffix L <-> R"}
	for _, g := range r.Groups {
		p := partsPart{ID: g.ID, Inst: g.Inst, Slot: g.Slot, Set: g.Set, Kind: g.Kind, Release: g.Release, Seq: g.Seq,
			Thin: g.Thin, Pivot3: g.Pivot3, Root3: g.Root3}
		if g.Mirror < 0 {
			p.Mirror = strings.TrimSuffix(g.Inst, "L") + "R" + g.ID[len(g.Inst):]
		}
		m.Parts = append(m.Parts, p)
	}
	total := 0
	perView := map[string]float64{}
	for _, t := range r.viewTags() {
		v := r.Views[t]
		pv := partsView{Tag: t, Pitch: v.Pitch, Heading: v.Heading, Bank: v.Bank, Stores: "thin"}
		if v.Hero {
			pv.Stores = "all"
		}
		for oi, id := range drawOrder(r, t) {
			L := v.Layers[id]
			g := r.group(id)
			tex := r.texelOf(g)
			if !v.Hero { // views_v2.tilt_density: the tilt layers are stored below their class density
				if d, ok := r.fam["views_v2"].(map[string]any)["tilt_density"].(float64); ok {
					tex *= d
				}
			}
			k := tex / r.PPU
			w, h := int(math.Ceil(float64(L.Rect[2])*k)), int(math.Ceil(float64(L.Rect[3])*k))
			// a mirrored pair at a mirror-symmetric view (h = 0, b = 0) is stored once (the R)
			stored := !(v.Heading == 0 && v.Bank == 0 && g.Mirror < 0)
			comps := make([]v2Comp, len(L.Comps))
			cbytes := 0
			for i, c := range L.Comps {
				c.Rect = [4]int{int(float64(c.Rect[0]) * k), int(float64(c.Rect[1]) * k), int(math.Ceil(float64(c.Rect[2]) * k)), int(math.Ceil(float64(c.Rect[3]) * k))}
				// clip to the layer: a component may reach past the envelope, where the layer stops
				cr := image.Rect(c.Rect[0], c.Rect[1], c.Rect[0]+c.Rect[2], c.Rect[1]+c.Rect[3]).Intersect(image.Rect(0, 0, w, h))
				c.Rect = [4]int{cr.Min.X, cr.Min.Y, cr.Dx(), cr.Dy()}
				comps[i] = c
				cbytes += (c.Rect[2] + 2) * (c.Rect[3] + 2) * 4
			}
			// a thin layer is packed as its components (a row of spikes is mostly air); the others whole
			pack, bytes := "layer", (w+2)*(h+2)*4
			if g.Thin && len(comps) > 1 && cbytes < bytes {
				pack, bytes = "components", cbytes
			}
			if !stored || g.Kind == "runtime" {
				bytes = 0
			}
			total += bytes
			perView[t] += float64(bytes)
			pv.Layers = append(pv.Layers, partsLayer{ID: id, File: filepath.Join(t, "fin_L_"+id+".png"), Texel: tex, Size: [2]int{w, h},
				DXY:   [2]float64{r.Frame[0] + float64(L.Rect[0])/r.PPU, r.Frame[1] + float64(L.Rect[1])/r.PPU},
				Pivot: L.Pivot, Root: L.Root, Order: oi, Pack: pack, Bytes: bytes, Comps: comps})
		}
		m.Views = append(m.Views, pv)
	}
	m.Resident = map[string]any{"bytes": total, "mb": math.Round(float64(total)/(1<<20)*100) / 100,
		"notes": "stored layers at their texel class, RGBA, 2 px pad; runtime slots (gates, hatches) are counted with their painters, not here"}
	b, _ := json.MarshalIndent(m, "", " ")
	os.WriteFile(filepath.Join(r.dir, "parts.json"), b, 0o644)
	fmt.Printf("%s: parts.json, %d parts, %d views, %.2f MB resident\n", r.Hull, len(m.Parts), len(m.Views), float64(total)/(1<<20))
}

// ---------------------------------------------------------------- budget per candidate grid

func cmdV2Budget(a []string) {
	r := readV2(a[0], a[1])
	b, err := os.ReadFile(filepath.Join(r.dir, "parts.json"))
	if err != nil {
		fail("run v2manifest first: %v", err)
	}
	var m partsManifest
	json.Unmarshal(b, &m)
	type grid struct {
		name              string
		pitch, head, bank []float64
	}
	grids := []grid{
		{"G24 pitch 43/45/47 x heading 0/1.5/3 x bank -2.5/0/2.5", []float64{43, 45, 47}, []float64{0, 1.5, 3}, []float64{-2.5, 0, 2.5}},
		{"G15 pitch 43/45/47 x heading 0/3 x bank -2.5/0/2.5", []float64{43, 45, 47}, []float64{0, 3}, []float64{-2.5, 0, 2.5}},
		{"G8 pitch 45 x heading 0/1.5/3 x bank -2.5/0/2.5", []float64{45}, []float64{0, 1.5, 3}, []float64{-2.5, 0, 2.5}},
		{"G5 pitch 45 x heading 0/3 x bank -2.5/0/2.5", []float64{45}, []float64{0, 3}, []float64{-2.5, 0, 2.5}},
		{"G1 hero only (carrier-v3 today)", []float64{45}, []float64{0}, []float64{0}},
	}
	in := func(v float64, s []float64) bool {
		for _, x := range s {
			if x == v {
				return true
			}
		}
		return false
	}
	hero, thin := 0, 0
	for _, v := range m.Views {
		for _, l := range v.Layers {
			if v.Stores == "all" {
				hero += l.Bytes
			} else {
				thin += l.Bytes
			}
		}
	}
	mb := func(x int) float64 { return float64(x) / (1 << 20) }
	fmt.Printf("%s: hero layers %.2f MB, thin tilt layers %.2f MB over %d tilt views\n", r.Hull, mb(hero), mb(thin), len(m.Views)-1)
	fmt.Printf("  %-58s %5s  %8s %8s %8s   (tilt layers at x1.0 / x0.75 / x0.5 of their stored density)\n", "grid", "views", "x1.0", "x0.75", "x0.5")
	for _, gd := range grids {
		hb, tb, nv := 0, 0, 0
		for _, v := range m.Views {
			if !(in(v.Pitch, gd.pitch) && in(v.Heading, gd.head) && in(v.Bank, gd.bank)) {
				continue
			}
			nv++
			for _, l := range v.Layers {
				if v.Stores == "all" {
					hb += l.Bytes
				} else {
					tb += l.Bytes
				}
			}
		}
		want := 0 // stored views of the grid: heading > 0 with every bank, heading 0 with bank >= 0
		for range gd.pitch {
			for _, h := range gd.head {
				for _, bk := range gd.bank {
					if h > 0 || (h == 0 && bk >= 0) {
						want++
					}
				}
			}
		}
		if nv < want {
			fmt.Printf("  %-58s %5d  (not rendered on this grid: %d of %d views)\n", gd.name, want, nv, want)
			continue
		}
		fmt.Printf("  %-58s %5d  %8.2f %8.2f %8.2f\n", gd.name, nv, mb(hb+tb), mb(hb)+mb(tb)*0.5625, mb(hb)+mb(tb)*0.25)
	}
}

// ---------------------------------------------------------------- contact sheet

var stageCol = map[string]color.NRGBA{
	"hatch:1": hex("#3CC8D8"), "hatch:2": hex("#1C7C90"), "hatch:3": hex("#A8F4FF"), "hatch:4": hex("#0B3A4A"),
	"armour:1": hex("#FFC85A"), "armour:2": hex("#E8501A"), "armour:3": hex("#B8260F"), "collapse": hex("#A868F0"),
	"runtime": hex("#606060"), "shield": hex("#3CC8D8"),
}

func cmdV2Sheet(a []string) {
	r := readV2(a[0], a[1])
	b, err := os.ReadFile(filepath.Join(r.dir, "parts.json"))
	if err != nil {
		fail("run v2manifest first: %v", err)
	}
	var m partsManifest
	json.Unmarshal(b, &m)
	bg, white := hex("#14121A"), hex("#E8E4F0")
	tilts := []string{"p45_h+000_b+000", "p45_h+030_b+000", "p45_h+000_b+025", "p43_h+000_b+000", "p47_h+000_b+000"}
	labels := []string{"HERO 45/0/0", "HEADING +3", "BANK +2.5", "PITCH 43", "PITCH 47"}
	// two close-ups: the longest thin components of the hero view (distinct layers)
	type pick struct {
		id string
		c  v2Comp
	}
	cands := []pick{}
	for id, L := range r.Views[r.Hero].Layers {
		if g := r.group(id); !g.Thin || g.Kind == "runtime" {
			continue
		}
		for _, c := range L.Comps {
			cands = append(cands, pick{id, c})
		}
	}
	sort.Slice(cands, func(i, j int) bool { return cands[i].c.Length > cands[j].c.Length })
	picks := []pick{}
	for _, c := range cands {
		dup := false
		for _, p := range picks {
			if strings.TrimRight(strings.SplitN(p.id, ".", 2)[0], "LR") == strings.TrimRight(strings.SplitN(c.id, ".", 2)[0], "LR") {
				dup = true
			}
		}
		if !dup {
			picks = append(picks, c)
		}
		if len(picks) == 2 {
			break
		}
	}
	tile := 280
	fw := int((r.Frame[2] - r.Frame[0]) * 0.55)
	fh := int((r.Frame[3] - r.Frame[1]) * 0.55)
	ew := int(float64(fw) * 1.45)
	W := max(5*(tile+8)+8, fw+ew+24)
	H := 24 + len(picks)*(tile+26) + 10 + fh + 30
	sheet := newCanvas(W, H, bg)
	text(sheet, 8, 6, 2, strings.ToUpper(r.Title)+"  BOSS-RIG-V2  TILT PARALLAX OF THIN LAYERS (RED: HERO EDGES)  AND THE BREAKAWAY LAYERS EXPLODED", white)
	heroLine := lineart(loadND(filepath.Join(r.dir, r.Hero, "comp_nd.png")), nil, 0.03, 0.6)
	for pi, pk := range picks {
		mid := [2]float64{pk.c.Root[0] + pk.c.Axis[0]*pk.c.Length/2, pk.c.Root[1] + pk.c.Axis[1]*pk.c.Length/2}
		half := math.Max(0.7*pk.c.Length, 45)
		cx, cy := (mid[0]-r.Frame[0])*r.PPU, (mid[1]-r.Frame[1])*r.PPU
		hp := int(half * r.PPU)
		crop := image.Rect(int(cx)-hp, int(cy)-hp, int(cx)+hp, int(cy)+hp).Intersect(image.Rect(0, 0, r.Size[0], r.Size[1]))
		y0 := 24 + pi*(tile+26)
		for i, t := range tilts {
			if _, ok := r.Views[t]; !ok {
				continue
			}
			clay := load(filepath.Join(r.dir, t, "comp_clay.png"))
			sub := image.NewNRGBA(image.Rect(0, 0, crop.Dx(), crop.Dy()))
			for y := 0; y < crop.Dy(); y++ {
				copy(sub.Pix[y*sub.Stride:(y+1)*sub.Stride], clay.Pix[(crop.Min.Y+y)*clay.Stride+crop.Min.X*4:(crop.Min.Y+y)*clay.Stride+crop.Max.X*4])
			}
			k := float64(tile) / float64(max(crop.Dx(), crop.Dy()))
			x0 := 8 + i*(tile+8)
			fill(sheet, image.Rect(x0, y0, x0+tile, y0+tile), hex("#221E2C"))
			if k >= 1 {
				blit(sheet, sub, x0, y0, k)
			} else {
				blit(sheet, areaScale(sub, k), x0, y0, 1)
			}
			if i > 0 {
				for y := 0; y < tile; y++ {
					for x := 0; x < tile; x++ {
						sx, sy := crop.Min.X+int(float64(x)/k), crop.Min.Y+int(float64(y)/k)
						if sx < crop.Max.X && sy < crop.Max.Y && heroLine.Pix[sy*heroLine.Stride+sx*4] == 0 {
							over(sheet, x0+x, y0+y, color.NRGBA{255, 70, 70, 210})
						}
					}
				}
			}
			lab := labels[i]
			if i == 0 {
				lab += "  " + strings.ToUpper(pk.id)
			}
			text(sheet, x0+2, y0+tile+6, 2, lab, white)
		}
	}
	y2 := 24 + len(picks)*(tile+26) + 10
	S := 0.55 / r.PPU // render px -> sheet px
	if _, err := os.Stat(filepath.Join(r.dir, r.Hero, "fin_comp.png")); err == nil {
		f := load(filepath.Join(r.dir, r.Hero, "fin_comp.png"))
		blit(sheet, areaScale(f, S), 8, y2, 1)
		text(sheet, 12, y2+fh+8, 2, "RIG-ONLY FINISH, HERO VIEW", white)
	}
	// exploded: every hero layer, in draw order, pushed out from the centre by 0.3 x its pivot and
	// lifted by how early it is released; outlined in its release colour; clipped to its panel
	ex := newCanvas(ew, fh, hex("#1A1622"))
	cxp := float64(ew)/2 - (r.Frame[0]+(r.Frame[2]-r.Frame[0])/2)*0.55 // arena x 0 -> panel x
	for _, v := range m.Views {
		if v.Tag != r.Hero {
			continue
		}
		for _, l := range v.Layers {
			g := r.group(l.ID)
			L := r.Views[v.Tag].Layers[l.ID]
			push := 0.3
			if g.Core && g.Kind == "body" {
				push = 0
			}
			si := len(r.Stages)
			for i, s := range r.Stages {
				if s == g.Release {
					si = i
				}
			}
			dx := l.Pivot[0] * push
			dy := l.Pivot[1]*push*0.5 - float64(len(r.Stages)-si)*5
			sm := areaScale(load(filepath.Join(r.dir, v.Tag, "fin_L_"+l.ID+".png")), S)
			px := int(cxp + (r.Frame[0]+float64(L.Rect[0])/r.PPU+dx)*0.55)
			py := int((float64(L.Rect[1])/r.PPU + dy) * 0.55)
			blit(ex, sm, px, py, 1)
			c := stageCol[g.Release]
			if bb := alphaBounds(sm); !bb.Empty() {
				rectOutline(ex, px+bb.Min.X, py+bb.Min.Y, px+bb.Max.X, py+bb.Max.Y, color.NRGBA{c.R, c.G, c.B, 170})
			}
		}
	}
	ox := 8 + fw + 8
	blit(sheet, ex, ox, y2, 1)
	lx := ox + 4
	for _, s := range r.Stages {
		if s == "shield" {
			continue
		}
		fill(sheet, image.Rect(lx, y2+fh+8, lx+10, y2+fh+18), stageCol[s])
		text(sheet, lx+13, y2+fh+9, 2, strings.ToUpper(s), white)
		lx += 13 + 8*len(s) + 12
	}
	// committed under art/contact: an adaptive 256-colour palette keeps the sheet small
	save(a[2], adaptive256(sheet))
	fmt.Printf("%s: sheet %s (%dx%d)\n", r.Hull, a[2], W, H)
}

// adaptive256: the 256 most used colours at 5 bits per channel, nearest-colour mapped (no dither).
func adaptive256(im *image.NRGBA) *image.Paletted {
	count := map[uint16]int{}
	key := func(r, g, b uint8) uint16 { return uint16(r>>3)<<10 | uint16(g>>3)<<5 | uint16(b>>3) }
	for i := 0; i < len(im.Pix); i += 4 {
		count[key(im.Pix[i], im.Pix[i+1], im.Pix[i+2])]++
	}
	keys := make([]uint16, 0, len(count))
	for k := range count {
		keys = append(keys, k)
	}
	sort.Slice(keys, func(i, j int) bool { return count[keys[i]] > count[keys[j]] })
	pal := color.Palette{}
	for _, k := range keys[:min(256, len(keys))] {
		pal = append(pal, color.NRGBA{uint8(k>>10) << 3, uint8(k>>5&31) << 3, uint8(k&31) << 3, 255})
	}
	out := image.NewPaletted(im.Bounds(), pal)
	cache := map[uint16]uint8{}
	for i, j := 0, 0; i < len(im.Pix); i, j = i+4, j+1 {
		k := key(im.Pix[i], im.Pix[i+1], im.Pix[i+2])
		idx, ok := cache[k]
		if !ok {
			idx = uint8(pal.Index(color.NRGBA{im.Pix[i], im.Pix[i+1], im.Pix[i+2], 255}))
			cache[k] = idx
		}
		out.Pix[j] = idx
	}
	return out
}

// ---------------------------------------------------------------- benchmark bundle

func squareFit(src *image.NRGBA, size int, bg color.NRGBA) (*image.NRGBA, float64, int, int) {
	w, h := src.Bounds().Dx(), src.Bounds().Dy()
	k := float64(size) / float64(max(w, h))
	sm := areaScale(src, k)
	out := newCanvas(size, size, bg)
	ox, oy := (size-sm.Bounds().Dx())/2, (size-sm.Bounds().Dy())/2
	for y := 0; y < sm.Bounds().Dy(); y++ {
		for x := 0; x < sm.Bounds().Dx(); x++ {
			i := y*sm.Stride + x*4
			al := float64(sm.Pix[i+3]) / 255
			j := (oy+y)*out.Stride + (ox+x)*4
			for c := 0; c < 3; c++ {
				out.Pix[j+c] = uint8(float64(sm.Pix[i+c])*al + float64(out.Pix[j+c])*(1-al))
			}
		}
	}
	return out, k, ox, oy
}

func cmdV2Bench(a []string) {
	r := readV2(a[0], a[1])
	dir, size := a[2], 1024
	fmt.Sscanf(a[3], "%d", &size)
	os.MkdirAll(dir, 0o755)
	f := r.finish()
	prompts := r.fam["prompts"].(map[string]any)
	hullP := ""
	if s, ok := prompts["hero_set_thorn"].(string); ok && strings.Contains(r.Hull, "thorn") {
		hullP = " " + s
	}
	type bview struct {
		Tag     string                `json:"view"`
		Pitch   float64               `json:"pitch"`
		Heading float64               `json:"heading"`
		Bank    float64               `json:"bank"`
		Files   map[string]string     `json:"files"`
		Anchors map[string][2]float64 `json:"anchors_px"`
		Scale   float64               `json:"render_px_to_bundle_px"`
	}
	ramps := map[string]any{}
	for k, v := range f["ramp_of"].(map[string]any) {
		ramps[k] = r.fam["palettes"].(map[string]any)["ramps"].(map[string]any)[v.(string)]
	}
	out := map[string]any{
		"schema": "demon-attack.boss-bench/v1", "hull": r.Hull, "title": r.Title, "family": r.Family,
		"prompt": prompts["hero"].(string) + hullP, "negative_prompt": prompts["negative_v3"],
		"seed": 2490001, "size": [2]int{size, size}, "palette": ramps,
		"background": "#00FF00 key in clay; white in lineart; black in depth and id",
		"gate":       f["gate"], "lemonade": f["lemonade"],
		"notes": "boss-rig-v2 benchmark bundle 1 (openspec/changes/boss-rig-v2/design.md section 6): per view the clay (Workbench, on the key green), depth (1 = near, white), lineart (black on white) and id (flat material colours; R = material code, G = part index + 1) at 1024 x 1024, the hull letterboxed. Job: an edit/image model repaints the clay from these references; the pipeline hard-mattes the result with the id alpha and gates IoU >= 0.95 against it and the core and bay windows within 3 px.",
	}
	views := []bview{}
	for _, t := range a[4:] {
		v, ok := r.Views[t]
		if !ok {
			fail("no view %s", t)
		}
		d := filepath.Join(r.dir, t)
		bv := bview{Tag: t, Pitch: v.Pitch, Heading: v.Heading, Bank: v.Bank, Files: map[string]string{}, Anchors: map[string][2]float64{}}
		clay := load(filepath.Join(d, "comp_clay.png"))
		n := loadND(filepath.Join(d, "comp_nd.png"))
		dep := image.NewNRGBA(clay.Bounds())
		for i := 0; i < n.w*n.h; i++ {
			if n.a[i] {
				c := uint8(math.Round(n.d[i] * 255))
				dep.Pix[i*4], dep.Pix[i*4+1], dep.Pix[i*4+2], dep.Pix[i*4+3] = c, c, c, 255
			}
		}
		line := load(filepath.Join(d, "comp_lineart.png"))
		idm := load(filepath.Join(d, "comp_mat.png"))
		var k float64
		var ox, oy int
		for name, pair := range map[string]struct {
			im *image.NRGBA
			bg color.NRGBA
		}{"clay": {clay, hex("#00FF00")}, "depth": {dep, hex("#000000")}, "lineart": {line, hex("#FFFFFF")}, "id": {idm, hex("#000000")}} {
			im, kk, x, y := squareFit(pair.im, size, pair.bg)
			if name == "id" { // ids stay exact: nearest, not area-averaged
				im = newCanvas(size, size, pair.bg)
				for yy := 0; yy < size; yy++ {
					for xx := 0; xx < size; xx++ {
						sx, sy := int(float64(xx-x)/kk), int(float64(yy-y)/kk)
						if xx < x || yy < y || sx >= idm.Bounds().Dx() || sy >= idm.Bounds().Dy() {
							continue
						}
						si := sy*idm.Stride + sx*4
						if idm.Pix[si+3] >= 128 {
							copy(im.Pix[yy*im.Stride+xx*4:], idm.Pix[si:si+3])
						}
					}
				}
			}
			k, ox, oy = kk, x, y
			fn := fmt.Sprintf("%s_%s.png", t, name)
			save(filepath.Join(dir, fn), im)
			bv.Files[name] = fn
		}
		bv.Scale = math.Round(k*1e6) / 1e6
		for name, raw := range v.Anchors {
			var an struct{ X, Y float64 }
			if json.Unmarshal(raw, &an) == nil && (an.X != 0 || an.Y != 0) {
				bv.Anchors[name] = [2]float64{math.Round(((an.X-r.Frame[0])*r.PPU*k+float64(ox))*10) / 10, math.Round(((an.Y-r.Frame[1])*r.PPU*k+float64(oy))*10) / 10}
			}
		}
		views = append(views, bv)
	}
	out["views"] = views
	b, _ := json.MarshalIndent(out, "", " ")
	os.WriteFile(filepath.Join(dir, "bundle.json"), b, 0o644)
	fmt.Printf("%s: bundle %s, %d views at %d^2\n", r.Hull, dir, len(views), size)
}

// v2place: a backend's square image (the letterboxed SIZE^2 of v2bench) back into the render frame
// of VIEW, so v2gate and v2matte can read it: OUT/<hull>/v2/<view>/<OUT.png>.
//
//	rigsheet v2place OUT HULL VIEW RAW.png FIN.png
func cmdV2Place(a []string) {
	r := readV2(a[0], a[1])
	raw := load(a[3])
	W, H := r.Size[0], r.Size[1]
	size := raw.Bounds().Dx()
	k := float64(size) / float64(max(W, H))
	sw, sh := int(math.Round(float64(W)*k)), int(math.Round(float64(H)*k))
	ox, oy := (size-sw)/2, (size-sh)/2
	crop := image.NewNRGBA(image.Rect(0, 0, sw, sh))
	for y := 0; y < sh; y++ {
		copy(crop.Pix[y*crop.Stride:(y+1)*crop.Stride], raw.Pix[(oy+y)*raw.Stride+ox*4:(oy+y)*raw.Stride+(ox+sw)*4])
	}
	placed := resize(crop, W, H)
	note := ""
	// boss-live-a5000: `bbox` registers the candidate's subject box to the clay's silhouette box
	// (Qwen-Image-Edit reframes: it zooms the subject by a few percent, which the gate reads as lost
	// IoU although the shape is kept). The same registration as `rigsheet fit ... bbox` (carrier-v3).
	if len(a) > 5 && a[5] == "bbox" {
		clay := load(filepath.Join(r.dir, a[2], "comp_clay.png"))
		ref, okR := subjectBox(clay, func(c color.NRGBA) bool { return c.A > 127 })
		got, okG := subjectBox(placed, func(c color.NRGBA) bool { return c.A > 127 && !isKey(c) })
		if okR && okG {
			placed = registerBox(placed, got, ref)
			note = fmt.Sprintf(", bbox %v -> %v", got, ref)
		}
	}
	save(filepath.Join(r.dir, a[2], a[4]), placed)
	fmt.Printf("%s %s: placed %s (%d^2 -> %dx%d%s)\n", r.Hull, a[2], a[3], size, W, H, note)
}

// subjectBox: the bounding box of the texels that pass [in] (false when none does).
func subjectBox(m *image.NRGBA, in func(color.NRGBA) bool) (image.Rectangle, bool) {
	b := m.Bounds()
	x0, y0, x1, y1 := b.Max.X, b.Max.Y, b.Min.X-1, b.Min.Y-1
	for y := b.Min.Y; y < b.Max.Y; y++ {
		for x := b.Min.X; x < b.Max.X; x++ {
			if in(m.NRGBAAt(x, y)) {
				x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x), max(y1, y)
			}
		}
	}
	if x1 < x0 {
		return image.Rectangle{}, false
	}
	return image.Rect(x0, y0, x1+1, y1+1), true
}

// registerBox maps the [from] box of [src] onto the [to] box (independent x and y scale), on a
// key-green canvas of src's size.
func registerBox(src *image.NRGBA, from, to image.Rectangle) *image.NRGBA {
	sub := image.NewNRGBA(image.Rect(0, 0, from.Dx(), from.Dy()))
	draw.Draw(sub, sub.Bounds(), src, from.Min, draw.Src)
	scaled := resize(sub, to.Dx(), to.Dy())
	out := image.NewNRGBA(src.Bounds())
	draw.Draw(out, out.Bounds(), &image.Uniform{color.NRGBA{0, 255, 0, 255}}, image.Point{}, draw.Src)
	draw.Draw(out, to, scaled, image.Point{}, draw.Src)
	return out
}

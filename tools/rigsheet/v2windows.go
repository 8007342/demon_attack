package main

// boss-rig-v2 design 8 (openspec/changes/boss-rig-v2/design.md): restore the functional windows.
//
//	rigsheet v2windows OUT HULL VIEW PLACED.png RESTORED.png [KEY]
//
// The core maw and the bay mouths are gameplay targets, so the rig owns their pixels and positions.
// After the hard matte (alpha = the composite mat alpha), every functional window of VIEW (anchors
// core and bay*, the ones v2gate checks) is composited back from the rig-only finish (the v2shade cel
// ramp, shaded in memory, so a fin_comp.png that collect overwrote is never read):
//
//  1. mouth: the dark-code texels in the anchor's gate window (half side 14 x PPU), flood-filled
//     through dark texels up to twice that reach, holes filled (the bay pads inside a mouth);
//  2. weight: 1 out to rim_px from the mouth (the rim belongs to the rig too), then a smoothstep
//     feather to 0 over feather_px, so the generated surface blends into rig-exact rims;
//  3. colour match: per restored region, the rig pixels are moved to the generated surface's
//     mean and standard deviation (per channel, gain clamped to gain) measured on the ring
//     (rim_px, rim_px + feather_px + ring_px] around it, so the patch carries the candidate's tone.
//
// With KEY, texels inside the mat that the model left on the key colour take the rig-only
// under-paint, colour-matched the same way, so no key green reaches the layers. The anchor gate
// (v2gate --windows) then reads RESTORED; IoU stays on the model's own silhouette (PLACED).

import (
	"encoding/json"
	"fmt"
	"image"
	"image/color"
	"math"
	"os"
	"path/filepath"
	"sort"
	"strings"
)

type windowParams struct {
	Rim     float64    `json:"rim_px"`
	Feather float64    `json:"feather_px"`
	Ring    float64    `json:"ring_px"`
	Gain    [2]float64 `json:"gain"`
	Despill float64    `json:"despill_px"`
}

var defaultWindowParams = windowParams{Rim: 4, Feather: 8, Ring: 12, Gain: [2]float64{0.5, 1.6}, Despill: 8}

// fwin: one functional window in render-frame px (centre and the gate's half side)
type fwin struct {
	Name      string
	CX, CY, R float64
}

// funcWindows: the anchors the gate checks (core and bay*), in render-frame px, sorted by name.
func funcWindows(r *v2Raw, t string) []fwin {
	ws := []fwin{}
	for name, raw := range r.Views[t].Anchors {
		var an struct{ X, Y float64 }
		if json.Unmarshal(raw, &an) != nil || !(name == "core" || strings.HasPrefix(name, "bay")) {
			continue
		}
		ws = append(ws, fwin{name, (an.X - r.Frame[0]) * r.PPU, (an.Y - r.Frame[1]) * r.PPU, 14 * r.PPU})
	}
	sort.Slice(ws, func(i, j int) bool { return ws[i].Name < ws[j].Name })
	return ws
}

func (r *v2Raw) windowParams() windowParams {
	p := defaultWindowParams
	if w, ok := r.finish()["windows"]; ok {
		b, _ := json.Marshal(w)
		json.Unmarshal(b, &p)
	}
	return p
}

// anchorErrors: per window, the distance between the centroid of the rig's dark texels and the
// centroid of the finished image's texels no brighter than the 75th percentile of the finished
// image over those dark texels (the v2gate anchor check). 1e9 when nothing dark is found.
func anchorErrors(m, fin *image.NRGBA, ws []fwin, darkCode int, solid func(k int) bool) map[string]float64 {
	out := map[string]float64{}
	W, H := m.Bounds().Dx(), m.Bounds().Dy()
	for _, w := range ws {
		var ex, ey, en, fx, fy, fn float64
		lum := []float64{}
		for y := int(w.CY - w.R); y <= int(w.CY+w.R); y++ {
			for x := int(w.CX - w.R); x <= int(w.CX+w.R); x++ {
				if x < 0 || y < 0 || x >= W || y >= H {
					continue
				}
				k := y*m.Stride + x*4
				if int(m.Pix[k]) == darkCode && m.Pix[k+3] >= 128 {
					ex, ey, en = ex+float64(x), ey+float64(y), en+1
					lum = append(lum, float64(fin.Pix[k])+float64(fin.Pix[k+1])+float64(fin.Pix[k+2]))
				}
			}
		}
		if en == 0 {
			continue
		}
		sort.Float64s(lum)
		th := lum[len(lum)*3/4]
		for y := int(w.CY - w.R); y <= int(w.CY+w.R); y++ {
			for x := int(w.CX - w.R); x <= int(w.CX+w.R); x++ {
				if x < 0 || y < 0 || x >= W || y >= H {
					continue
				}
				k := y*m.Stride + x*4
				if solid(k) && float64(fin.Pix[k])+float64(fin.Pix[k+1])+float64(fin.Pix[k+2]) <= th {
					fx, fy, fn = fx+float64(x), fy+float64(y), fn+1
				}
			}
		}
		if fn == 0 {
			out[w.Name] = 1e9
			continue
		}
		out[w.Name] = math.Round(math.Hypot(fx/fn-ex/en, fy/fn-ey/en)*100) / 100
	}
	return out
}

type windowStat struct {
	Windows  []string   `json:"windows"`
	Texels   int        `json:"restored_texels"`
	RigMean  [3]float64 `json:"rig_ring_mean"`
	GenMean  [3]float64 `json:"gen_ring_mean"`
	Gain     [3]float64 `json:"gain"`
	RingSize int        `json:"ring_texels"`
}

// restoreWindows: the core of v2windows, on in-memory images of one size. fin = the placed
// candidate, m = comp_mat (R = material code, A = coverage), rig = the rig-only finish, keyed(k) =
// true where the candidate left the key colour. Returns the matted, restored RGBA and per-region stats.
func restoreWindows(fin, m, rig *image.NRGBA, ws []fwin, darkCode int, keyed func(k int) bool, p windowParams) (*image.NRGBA, []windowStat) {
	W, H := m.Bounds().Dx(), m.Bounds().Dy()
	N := W * H
	in := func(i int) bool { return m.Pix[i*4+3] >= 128 }
	dark := func(i int) bool { return in(i) && int(m.Pix[i*4]) == darkCode }

	// 1. the mouths: dark texels seeded in each gate window, flooded through dark texels within 2 x reach
	mouth := make([]bool, N)
	owner := make([]int, N) // window index + 1 that claimed the texel first
	for wi, w := range ws {
		reach := 2 * w.R
		q := []int{}
		for y := max(0, int(w.CY-w.R)); y <= min(H-1, int(w.CY+w.R)); y++ {
			for x := max(0, int(w.CX-w.R)); x <= min(W-1, int(w.CX+w.R)); x++ {
				i := y*W + x
				if dark(i) && !mouth[i] {
					mouth[i], owner[i] = true, wi+1
					q = append(q, i)
				}
			}
		}
		for len(q) > 0 {
			i := q[len(q)-1]
			q = q[:len(q)-1]
			x, y := i%W, i/W
			for _, d := range [4][2]int{{1, 0}, {-1, 0}, {0, 1}, {0, -1}} {
				xx, yy := x+d[0], y+d[1]
				if xx < 0 || yy < 0 || xx >= W || yy >= H || math.Abs(float64(xx)-w.CX) > reach || math.Abs(float64(yy)-w.CY) > reach {
					continue
				}
				j := yy*W + xx
				if dark(j) && !mouth[j] {
					mouth[j], owner[j] = true, wi+1
					q = append(q, j)
				}
			}
		}
	}
	// holes: texels not reachable from the image border without crossing a mouth (the bay pads)
	outside := make([]bool, N)
	q := []int{}
	for x := 0; x < W; x++ {
		q = append(q, x, (H-1)*W+x)
	}
	for y := 0; y < H; y++ {
		q = append(q, y*W, y*W+W-1)
	}
	for len(q) > 0 {
		i := q[len(q)-1]
		q = q[:len(q)-1]
		if outside[i] || mouth[i] {
			continue
		}
		outside[i] = true
		x, y := i%W, i/W
		if x > 0 {
			q = append(q, i-1)
		}
		if x < W-1 {
			q = append(q, i+1)
		}
		if y > 0 {
			q = append(q, i-W)
		}
		if y < H-1 {
			q = append(q, i+W)
		}
	}
	for i := 0; i < N; i++ {
		if !outside[i] && !mouth[i] && in(i) {
			mouth[i] = true
		}
	}

	// 2. distance to the mouth (nearest-seed propagation, Euclidean to the carried seed), out to the ring
	far := p.Rim + p.Feather + p.Ring
	dist := make([]float64, N)
	seed := make([]int32, N)
	for i := range dist {
		dist[i], seed[i] = math.Inf(1), -1
	}
	front := []int{}
	for i := 0; i < N; i++ {
		if mouth[i] {
			dist[i], seed[i] = 0, int32(i)
			front = append(front, i)
		}
	}
	for len(front) > 0 {
		next := []int{}
		for _, i := range front {
			x, y := i%W, i/W
			sx, sy := float64(int(seed[i])%W), float64(int(seed[i])/W)
			for dy := -1; dy <= 1; dy++ {
				for dx := -1; dx <= 1; dx++ {
					xx, yy := x+dx, y+dy
					if (dx == 0 && dy == 0) || xx < 0 || yy < 0 || xx >= W || yy >= H {
						continue
					}
					j := yy*W + xx
					d := math.Hypot(float64(xx)-sx, float64(yy)-sy)
					if d < dist[j] && d <= far {
						if math.IsInf(dist[j], 1) {
							next = append(next, j)
						}
						dist[j], seed[j] = d, seed[i]
					}
				}
			}
		}
		front = next
	}

	// regions: 8-connected components of the restored area (dist <= rim + feather); each gets its own ring
	reg := make([]int, N)
	nreg := 0
	for i := 0; i < N; i++ {
		if reg[i] != 0 || dist[i] > p.Rim+p.Feather {
			continue
		}
		nreg++
		st := []int{i}
		reg[i] = nreg
		for len(st) > 0 {
			k := st[len(st)-1]
			st = st[:len(st)-1]
			x, y := k%W, k/W
			for dy := -1; dy <= 1; dy++ {
				for dx := -1; dx <= 1; dx++ {
					xx, yy := x+dx, y+dy
					if xx < 0 || yy < 0 || xx >= W || yy >= H {
						continue
					}
					j := yy*W + xx
					if reg[j] == 0 && dist[j] <= p.Rim+p.Feather {
						reg[j] = nreg
						st = append(st, j)
					}
				}
			}
		}
	}
	regOf := func(i int) int { // the region of a ring texel: the region of its nearest mouth texel
		if seed[i] < 0 {
			return 0
		}
		return reg[seed[i]]
	}

	// 3. ring statistics, rig against generated, per region
	type acc struct{ n, rs, rq, gs, gq [3]float64 }
	A := make([]acc, nreg+1)
	ringN := make([]int, nreg+1)
	for i := 0; i < N; i++ {
		if dist[i] <= p.Rim || dist[i] > far || !in(i) || keyed(i*4) {
			continue
		}
		g := regOf(i)
		if g == 0 {
			continue
		}
		ringN[g]++
		for c := 0; c < 3; c++ {
			rv, gv := float64(rig.Pix[i*4+c]), float64(fin.Pix[i*4+c])
			A[g].n[c]++
			A[g].rs[c] += rv
			A[g].rq[c] += rv * rv
			A[g].gs[c] += gv
			A[g].gq[c] += gv * gv
		}
	}
	type xfer struct{ mr, mg, k [3]float64 }
	X := make([]xfer, nreg+1)
	stats := make([]windowStat, nreg)
	for g := 1; g <= nreg; g++ {
		st := &stats[g-1]
		st.RingSize = ringN[g]
		for c := 0; c < 3; c++ {
			if A[g].n[c] < 16 { // too small a ring to measure: the rig pixels as they are
				X[g].k[c] = 1
				continue
			}
			n := A[g].n[c]
			mr, mg := A[g].rs[c]/n, A[g].gs[c]/n
			sr := math.Sqrt(math.Max(0, A[g].rq[c]/n-mr*mr))
			sg := math.Sqrt(math.Max(0, A[g].gq[c]/n-mg*mg))
			k := 1.0
			if sr > 1 {
				k = math.Max(p.Gain[0], math.Min(p.Gain[1], sg/sr))
			}
			X[g].mr[c], X[g].mg[c], X[g].k[c] = mr, mg, k
			st.RigMean[c], st.GenMean[c], st.Gain[c] = math.Round(mr*10)/10, math.Round(mg*10)/10, math.Round(k*1000)/1000
		}
	}
	matched := func(i, g int) [3]uint8 {
		var o [3]uint8
		for c := 0; c < 3; c++ {
			v := X[g].mg[c] + (float64(rig.Pix[i*4+c])-X[g].mr[c])*X[g].k[c]
			if X[g].mr[c] == 0 && X[g].mg[c] == 0 {
				v = float64(rig.Pix[i*4+c])
			}
			o[c] = uint8(math.Max(0, math.Min(255, math.Round(v))))
		}
		return o
	}

	// composite: hard matte, key holes from the under-paint, then the feathered windows
	out := image.NewNRGBA(m.Bounds())
	seen := map[int]map[string]bool{}
	for i := 0; i < N; i++ {
		if !in(i) {
			continue
		}
		k := i * 4
		px := [3]float64{float64(fin.Pix[k]), float64(fin.Pix[k+1]), float64(fin.Pix[k+2])}
		g := 0
		if dist[i] <= p.Rim+p.Feather {
			g = reg[i]
		} else {
			g = regOf(i)
		}
		if keyed(k) { // the model left the key inside the mat: rig under-paint (matched when near a window)
			for c := 0; c < 3; c++ {
				px[c] = float64(rig.Pix[k+c])
			}
			if g > 0 {
				mc := matched(i, g)
				for c := 0; c < 3; c++ {
					px[c] = float64(mc[c])
				}
			}
		}
		if dist[i] <= p.Rim+p.Feather {
			w := 1.0
			if dist[i] > p.Rim {
				t := (dist[i] - p.Rim) / p.Feather
				w = 1 - t*t*(3-2*t)
			}
			mc := matched(i, g)
			for c := 0; c < 3; c++ {
				px[c] = w*float64(mc[c]) + (1-w)*px[c]
			}
			stats[g-1].Texels++
			if mouth[i] && owner[i] > 0 {
				if seen[g] == nil {
					seen[g] = map[string]bool{}
				}
				seen[g][ws[owner[i]-1].Name] = true
			}
		}
		for c := 0; c < 3; c++ {
			out.Pix[k+c] = uint8(math.Max(0, math.Min(255, math.Round(px[c]))))
		}
		out.Pix[k+3] = 255
	}
	for g, names := range seen {
		for n := range names {
			stats[g-1].Windows = append(stats[g-1].Windows, n)
		}
		sort.Strings(stats[g-1].Windows)
	}
	return out, stats
}

func keyTest(fin *image.NRGBA, key *color.NRGBA) func(k int) bool {
	if key == nil {
		return func(k int) bool { return false }
	}
	return func(k int) bool {
		c := fin.Pix[k : k+3]
		return math.Abs(float64(c[0])-float64(key.R))+math.Abs(float64(c[1])-float64(key.G))+math.Abs(float64(c[2])-float64(key.B)) <= 90
	}
}

func cmdV2Windows(a []string) {
	if len(a) < 5 {
		fail("usage: rigsheet v2windows OUT HULL VIEW PLACED.png RESTORED.png [KEY]")
	}
	r := readV2(a[0], a[1])
	t := a[2]
	d := filepath.Join(r.dir, t)
	m := load(filepath.Join(d, "comp_mat.png"))
	fin := load(a[3])
	if fin.Bounds() != m.Bounds() {
		fin = resize(fin, m.Bounds().Dx(), m.Bounds().Dy())
	}
	var key *color.NRGBA
	if len(a) > 5 {
		k := hex(a[5])
		key = &k
	}
	var line *image.NRGBA
	if lp := filepath.Join(d, "comp_lineart.png"); fileExists(lp) {
		line = load(lp)
	}
	rig := newShader(r).shade(loadND(filepath.Join(d, "comp_nd.png")), m, line)
	p := r.windowParams()
	out, stats := restoreWindows(fin, m, rig, funcWindows(r, t), r.Codes["dark"], keyTest(fin, key), p)
	if key != nil {
		despill(out, m, *key, p.Despill)
	}
	saveFast(a[4], out)
	b, _ := json.Marshal(map[string]any{"view": t, "regions": stats, "params": r.windowParams()})
	fmt.Println(string(b))
}

// despill: within band px of the silhouette edge (the matte line, where the upscaled candidate
// blends into its key), the key's dominant channel is held to the larger of the other two, so no
// key-tinted fringe survives the hard matte.
func despill(out, m *image.NRGBA, key color.NRGBA, band float64) int {
	W, H := m.Bounds().Dx(), m.Bounds().Dy()
	kc := [3]uint8{key.R, key.G, key.B}
	dom := 0
	for c := 1; c < 3; c++ {
		if kc[c] > kc[dom] {
			dom = c
		}
	}
	in := func(i int) bool { return m.Pix[i*4+3] >= 128 }
	depth := make([]int, W*H)
	front := []int{}
	for i := range depth {
		depth[i] = -1
		if !in(i) {
			continue
		}
		x, y := i%W, i/W
		for _, d := range [4][2]int{{1, 0}, {-1, 0}, {0, 1}, {0, -1}} {
			xx, yy := x+d[0], y+d[1]
			if xx < 0 || yy < 0 || xx >= W || yy >= H || !in(yy*W+xx) {
				depth[i] = 0
				front = append(front, i)
				break
			}
		}
	}
	n := 0
	for step := 0; len(front) > 0; step++ {
		next := []int{}
		for _, i := range front {
			k := i * 4
			o1, o2 := out.Pix[k+(dom+1)%3], out.Pix[k+(dom+2)%3]
			if lim := max(o1, o2); out.Pix[k+dom] > lim {
				out.Pix[k+dom] = lim
				n++
			}
			if float64(step+1) > band {
				continue
			}
			x, y := i%W, i/W
			for _, d := range [4][2]int{{1, 0}, {-1, 0}, {0, 1}, {0, -1}} {
				xx, yy := x+d[0], y+d[1]
				if xx < 0 || yy < 0 || xx >= W || yy >= H {
					continue
				}
				j := yy*W + xx
				if in(j) && depth[j] < 0 {
					depth[j] = step + 1
					next = append(next, j)
				}
			}
		}
		front = next
	}
	return n
}

func fileExists(p string) bool { _, err := os.Stat(p); return err == nil }

// v2winsheet: the before/after review sheet of v2windows. Per candidate a row: the restored view
// (whole), then the prow crop around the functional windows before (the placed candidate on its
// key, as the gate saw it) and after (restored, on grey), anchors crossed, gate numbers above.
//
//	rigsheet v2winsheet OUT SHEET.png TITLE KEY HULL:VIEW:PLACED:RESTORED:LABEL...
func cmdV2WinSheet(a []string) {
	if len(a) < 5 {
		fail("usage: rigsheet v2winsheet OUT SHEET.png TITLE KEY HULL:VIEW:PLACED:RESTORED:LABEL...")
	}
	key := hex(a[3])
	const thumbH, cropH, pad, head = 240, 240, 12, 34
	type row struct {
		label               string
		before, after       gateResult
		thumb, cropB, cropA *image.NRGBA
		marks               [][2]int
	}
	rows := []row{}
	W := 0
	grey := color.NRGBA{0x80, 0x80, 0x84, 255}
	for _, spec := range a[4:] {
		f := strings.SplitN(spec, ":", 5)
		if len(f) != 5 {
			fail("v2winsheet: bad row %q", spec)
		}
		r := readV2(a[0], f[0])
		placed, rest := load(f[2]), load(f[3])
		rw := row{label: f[4], before: gateView(r, f[1], placed, &key, nil), after: gateView(r, f[1], placed, &key, rest)}
		ws := funcWindows(r, f[1])
		x0, x1, cy := math.Inf(1), math.Inf(-1), 0.0
		for _, w := range ws {
			x0, x1, cy = math.Min(x0, w.CX-w.R), math.Max(x1, w.CX+w.R), cy+w.CY/float64(len(ws))
		}
		cx0, cy0 := int(x0)-40, int(cy)-cropH/2
		cw := int(x1-x0) + 80
		crop := func(src *image.NRGBA, bg color.NRGBA) *image.NRGBA {
			o := newCanvas(cw, cropH, bg)
			for y := 0; y < cropH; y++ {
				for x := 0; x < cw; x++ {
					sx, sy := cx0+x, cy0+y
					if sx < 0 || sy < 0 || sx >= src.Bounds().Dx() || sy >= src.Bounds().Dy() {
						continue
					}
					k := sy*src.Stride + sx*4
					al := float64(src.Pix[k+3]) / 255
					j := y*o.Stride + x*4
					for c := 0; c < 3; c++ {
						o.Pix[j+c] = uint8(float64(src.Pix[k+c])*al + float64(o.Pix[j+c])*(1-al))
					}
				}
			}
			return o
		}
		rw.cropB, rw.cropA = crop(placed, grey), crop(rest, grey)
		for _, w := range ws {
			rw.marks = append(rw.marks, [2]int{int(w.CX) - cx0, int(w.CY) - cy0})
		}
		flat := newCanvas(rest.Bounds().Dx(), rest.Bounds().Dy(), grey)
		blit(flat, rest, 0, 0, 1)
		rw.thumb = areaScale(flat, float64(thumbH)/float64(rest.Bounds().Dy()))
		W = max(W, pad+rw.thumb.Bounds().Dx()+pad+2*(cw+pad))
		rows = append(rows, rw)
	}
	H := 40 + len(rows)*(head+max(thumbH, cropH)+pad)
	sheet := newCanvas(W, H, color.NRGBA{0x16, 0x14, 0x1c, 255})
	white, cyan := color.NRGBA{0xee, 0xee, 0xf2, 255}, color.NRGBA{0x30, 0xe8, 0xff, 255}
	text(sheet, pad, 12, 3, a[2], white)
	fmtG := func(g gateResult) string {
		return fmt.Sprintf("IOU %.3f  BAYL %.2f BAYR %.2f CORE %.2f", g.IoU, g.Anchors["bayL"], g.Anchors["bayR"], g.Anchors["core"])
	}
	y := 40
	for _, rw := range rows {
		text(sheet, pad, y+4, 2, rw.label, white)
		tw := rw.thumb.Bounds().Dx()
		bx := pad + tw + pad
		ax := bx + rw.cropB.Bounds().Dx() + pad
		text(sheet, bx, y+18, 2, "BEFORE "+fmtG(rw.before), white)
		text(sheet, ax, y+18, 2, "AFTER "+fmtG(rw.after), white)
		blit(sheet, rw.thumb, pad, y+head, 1)
		blit(sheet, rw.cropB, bx, y+head, 1)
		blit(sheet, rw.cropA, ax, y+head, 1)
		for _, mk := range rw.marks {
			cross(sheet, bx+mk[0], y+head+mk[1], 6, cyan)
			cross(sheet, ax+mk[0], y+head+mk[1], 6, cyan)
		}
		y += head + max(thumbH, cropH) + pad
	}
	save(a[1], adaptive256(sheet))
	fmt.Printf("v2winsheet: %s, %d rows, %dx%d\n", a[1], len(rows), W, H)
}

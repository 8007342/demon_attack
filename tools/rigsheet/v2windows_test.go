package main

// boss-rig-v2 design 8: v2windows on a synthetic fixture (no files, no rig run).
//
//	cd tools/rigsheet && go test -run Windows .

import (
	"image"
	"image/color"
	"math"
	"testing"
)

const (
	fxW, fxH                        = 240, 160
	codeChitin, codeDark, codePlate = 20, 180, 40
)

// a hull (ellipse-ish box) with a dark mouth at (90..150, 60..100) holding a plate pad (110..130, 72..88)
func windowFixture() (m, rig, fin *image.NRGBA, ws []fwin) {
	m = image.NewNRGBA(image.Rect(0, 0, fxW, fxH))
	rig = image.NewNRGBA(m.Bounds())
	fin = image.NewNRGBA(m.Bounds())
	set := func(im *image.NRGBA, x, y int, c color.NRGBA) { im.SetNRGBA(x, y, c) }
	for y := 0; y < fxH; y++ {
		for x := 0; x < fxW; x++ {
			hull := x >= 20 && x < 220 && y >= 20 && y < 140
			mouth := x >= 90 && x < 150 && y >= 60 && y < 100
			pad := x >= 110 && x < 130 && y >= 72 && y < 88
			// the model's mouth: drawn 8 px to the right and 5 px low, on a darker, greener surface
			gmouth := x >= 98 && x < 158 && y >= 65 && y < 105
			switch {
			case !hull:
				set(fin, x, y, color.NRGBA{0, 255, 0, 255})
				continue
			case pad:
				set(m, x, y, color.NRGBA{codePlate, 1, 0, 255})
				set(rig, x, y, color.NRGBA{140, 130, 150, 255})
			case mouth:
				set(m, x, y, color.NRGBA{codeDark, 1, 0, 255})
				set(rig, x, y, color.NRGBA{7, 5, 12, 255})
			default:
				set(m, x, y, color.NRGBA{codeChitin, 1, 0, 255})
				v := uint8(90 + (x+y)%20) // some texture, so the ring has a variance
				set(rig, x, y, color.NRGBA{v, v - 10, v + 20, 255})
			}
			if gmouth {
				set(fin, x, y, color.NRGBA{4, 4, 4, 255})
			} else {
				v := uint8(50 + (x*3+y)%10)
				set(fin, x, y, color.NRGBA{v, v + 6, v, 255})
			}
		}
	}
	// the model's silhouette leaves a key hole inside the mat, and a green fringe on its edge
	for y := 30; y < 34; y++ {
		for x := 30; x < 34; x++ {
			set(fin, x, y, color.NRGBA{0, 255, 0, 255})
		}
	}
	for x := 20; x < 220; x++ {
		set(fin, x, 139, color.NRGBA{40, 160, 40, 255})
	}
	ws = []fwin{{"core", 120, 80, 42}}
	return
}

func TestWindowsRestoreFixesAnchors(t *testing.T) {
	m, rig, fin, ws := windowFixture()
	key := hex("#00FF00")
	keyed := keyTest(fin, &key)
	before := anchorErrors(m, fin, ws, codeDark, func(k int) bool { return !keyed(k) })
	if before["core"] < 3 {
		t.Fatalf("fixture: the shifted mouth should fail the gate, core %.2f", before["core"])
	}
	p := defaultWindowParams
	out, stats := restoreWindows(fin, m, rig, ws, codeDark, keyed, p)
	after := anchorErrors(m, out, ws, codeDark, func(k int) bool { return out.Pix[k+3] >= 128 })
	if after["core"] > 0.5 {
		t.Fatalf("after restore core off by %.2f (before %.2f)", after["core"], before["core"])
	}
	if len(stats) != 1 || len(stats[0].Windows) != 1 || stats[0].Windows[0] != "core" {
		t.Fatalf("stats: %+v", stats)
	}
	px := func(im *image.NRGBA, x, y int) color.NRGBA { return im.NRGBAAt(x, y) }
	// the mouth is the rig's (moved to the ring's tone: stays the darkest thing there)
	if c := px(out, 95, 65); c.R > 20 || c.G > 20 || c.B > 20 {
		t.Errorf("mouth texel not restored dark: %v", c)
	}
	// the pad inside the mouth is a hole of the dark mask: restored, brighter than the mouth
	if c, d := px(out, 120, 80), px(out, 95, 65); int(c.R)+int(c.G)+int(c.B) < int(d.R)+int(d.G)+int(d.B)+60 {
		t.Errorf("pad not restored: %v vs mouth %v", c, d)
	}
	// far from the window the candidate is untouched; outside the mat alpha is 0
	if px(out, 40, 120) != px(fin, 40, 120) {
		t.Errorf("far texel changed: %v -> %v", px(fin, 40, 120), px(out, 40, 120))
	}
	if px(out, 5, 5).A != 0 {
		t.Errorf("outside the mat is not transparent")
	}
	// the key hole inside the mat takes the rig under-paint, never the key
	if c := px(out, 31, 31); c.G > 200 {
		t.Errorf("key hole kept the key: %v", c)
	}
	// colour match: the restored rim carries the candidate's tone, not the rig's (rig ~100, gen ~55)
	if c := px(out, 88, 80); c.R > 85 {
		t.Errorf("rim not colour-matched: %v (stats %+v)", c, stats[0])
	}
	// feather: the blend is monotone from the rim out to the candidate
	prev := -1.0
	for x := 150 + int(p.Rim); x <= 150+int(p.Rim+p.Feather)+1; x++ {
		d := math.Abs(float64(px(out, x, 80).R) - float64(px(fin, x, 80).R))
		if prev >= 0 && d > prev+1 {
			t.Errorf("feather not monotone at x=%d: %.0f after %.0f", x, d, prev)
		}
		prev = d
	}
}

func TestWindowsDespill(t *testing.T) {
	m, rig, fin, ws := windowFixture()
	key := hex("#00FF00")
	out, _ := restoreWindows(fin, m, rig, ws, codeDark, keyTest(fin, &key), defaultWindowParams)
	if c := out.NRGBAAt(60, 139); c.G <= c.R {
		t.Fatalf("fixture: expected a green fringe before despill, got %v", c)
	}
	n := despill(out, m, key, defaultWindowParams.Despill)
	if c := out.NRGBAAt(60, 139); c.G > max(c.R, c.B) {
		t.Errorf("fringe kept its green: %v", c)
	}
	if n == 0 {
		t.Errorf("despill changed nothing")
	}
	// deep inside the hull (beyond the band) a greenish candidate texel is left alone
	if c, f := out.NRGBAAt(60, 110), fin.NRGBAAt(60, 110); c != f {
		t.Errorf("despill reached beyond its band: %v -> %v", f, c)
	}
}

package main

import (
	"image"
	"image/color"
	"testing"
)

// A 16^2 raw (key with an 8^2 violet square) and a soft x4 whose edge bleeds green: v2keyup keeps the
// raw's key area exactly, writes key texels as the pure key and despills the solid edge.
func TestV2KeyUp(t *testing.T) {
	key := color.NRGBA{0, 255, 0, 255}
	raw := image.NewNRGBA(image.Rect(0, 0, 16, 16))
	up := image.NewNRGBA(image.Rect(0, 0, 64, 64))
	solid := func(x, y, n int) bool { return x >= 4*n && x < 12*n && y >= 4*n && y < 12*n }
	for y := 0; y < 16; y++ {
		for x := 0; x < 16; x++ {
			c := key
			if solid(x, y, 1) {
				c = color.NRGBA{90, 40, 120, 255}
			}
			raw.SetNRGBA(x, y, c)
		}
	}
	for y := 0; y < 64; y++ {
		for x := 0; x < 64; x++ {
			c := color.NRGBA{60, 200, 60, 255} // softened key: not key to the gate's tolerance
			if solid(x, y, 4) {
				c = color.NRGBA{90, 140, 120, 255} // green spill on the hull
			}
			up.SetNRGBA(x, y, c)
		}
	}
	out := keyUp(raw, up, key, 2)
	nKey := 0
	for y := 0; y < 64; y++ {
		for x := 0; x < 64; x++ {
			if out.NRGBAAt(x, y) == key {
				nKey++
			}
		}
	}
	// the bilinear cut rounds the four corners by a texel or two; the straight edges sit on the raw's
	if want := 64*64 - 32*32; nKey < want || nKey > want+16 {
		t.Fatalf("key texels %d, want %d (+16 for the corners)", nKey, want)
	}
	for _, p := range [][2]int{{32, 16}, {32, 47}, {16, 32}, {47, 32}} {
		c := out.NRGBAAt(p[0], p[1])
		if c == key || c.G > max(c.R, c.B) {
			t.Fatalf("edge texel %v keyed or not despilled: %v", p, c)
		}
		if k := out.NRGBAAt(p[0]+(p[0]-32)/8, p[1]+(p[1]-32)/8); k != key {
			t.Fatalf("texel outside %v not the pure key: %v", p, k)
		}
	}
}

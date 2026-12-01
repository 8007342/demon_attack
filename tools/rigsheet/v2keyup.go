package main

// v2keyup (boss-rig-v2, bench 2): an upscaled candidate whose key comes from its own low-resolution raw.
//
//	rigsheet v2keyup RAW.png UP.png OUT.png [KEY] [DESPILL_PX]
//
// RealESRGAN-x4plus softens the #00FF00 key edge into a band of half-green texels; v2gate counts every
// texel farther than its key tolerance from the key as silhouette, so the x4 lost IoU against its own raw
// (carrier1-thorn 9B s2490001: 0.982 raw, 0.937 x4). Here only the RGB of UP is kept: the key mask is the
// raw's own (keyTest, the gate's tolerance), scaled to UP's size bilinearly and cut at one half (a smooth
// contour with the raw's area), key texels written as the exact key colour, and solid texels within
// DESPILL_PX (default 8, UP px) of the key despilled (the key's dominant channel held to the larger of the
// other two). No model runs; the result goes to v2place like any raw.

import (
	"fmt"
	"image"
	"image/color"
	"math"
)

func keyUp(raw, up *image.NRGBA, key color.NRGBA, despill int) *image.NRGBA {
	rw, rh := raw.Bounds().Dx(), raw.Bounds().Dy()
	W, H := up.Bounds().Dx(), up.Bounds().Dy()
	k := keyTest(raw, &key)
	m := make([]float64, rw*rh) // 1 = key
	for i := range m {
		if k(i * 4) {
			m[i] = 1
		}
	}
	at := func(x, y int) float64 {
		x = min(max(x, 0), rw-1)
		y = min(max(y, 0), rh-1)
		return m[y*rw+x]
	}
	isK := make([]bool, W*H)
	for y := 0; y < H; y++ {
		fy := (float64(y)+0.5)*float64(rh)/float64(H) - 0.5
		y0 := int(math.Floor(fy))
		ty := fy - float64(y0)
		for x := 0; x < W; x++ {
			fx := (float64(x)+0.5)*float64(rw)/float64(W) - 0.5
			x0 := int(math.Floor(fx))
			tx := fx - float64(x0)
			v := (at(x0, y0)*(1-tx)+at(x0+1, y0)*tx)*(1-ty) + (at(x0, y0+1)*(1-tx)+at(x0+1, y0+1)*tx)*ty
			isK[y*W+x] = v >= 0.5
		}
	}
	near := dilate(isK, W, H, despill)
	out := image.NewNRGBA(image.Rect(0, 0, W, H))
	copy(out.Pix, up.Pix)
	dom := 1 // the key's dominant channel
	if key.R >= key.G && key.R >= key.B {
		dom = 0
	} else if key.B > key.G {
		dom = 2
	}
	for i := 0; i < W*H; i++ {
		p := out.Pix[i*4 : i*4+4]
		if isK[i] {
			p[0], p[1], p[2], p[3] = key.R, key.G, key.B, 255
			continue
		}
		p[3] = 255
		if near[i] {
			o := max(p[(dom+1)%3], p[(dom+2)%3])
			if p[dom] > o {
				p[dom] = o
			}
		}
	}
	return out
}

func cmdV2KeyUp(a []string) {
	if len(a) < 3 {
		fail("usage: rigsheet v2keyup RAW.png UP.png OUT.png [KEY] [DESPILL_PX]")
	}
	key := hex("#00FF00")
	if len(a) > 3 {
		key = hex(a[3])
	}
	despill := 8
	if len(a) > 4 {
		fmt.Sscan(a[4], &despill)
	}
	raw, up := load(a[0]), load(a[1])
	if raw.Bounds().Dx() != raw.Bounds().Dy() || up.Bounds().Dx() != up.Bounds().Dy() {
		fail("v2keyup: square images expected, got %v and %v", raw.Bounds(), up.Bounds())
	}
	save(a[2], keyUp(raw, up, key, despill))
	fmt.Printf("v2keyup: %s key on %s RGB -> %s (%d^2, despill %d px)\n", a[0], a[1], a[2], up.Bounds().Dx(), despill)
}

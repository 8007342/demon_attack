package main

// v2silfill (boss-live-a5000): the refine input for a candidate whose silhouette drifts from the
// clay (Qwen-Image-Edit on carrier1-thorn): the candidate registered to the clay's subject box and
// kept inside the clay silhouette; the texels it leaves empty there are filled from the clay, or
// with `paint` from the nearest painted texel (repeated 1-px dilation, at most 64 passes), and the
// result is refined at denoise 0.5 (carrier-hero-qwen-fast.json). Both images are green-keyed squares.
//
//	rigsheet v2silfill CLAY.png CAND.png SIZE OUT.png [paint]

import (
	"fmt"
	"image"
	"image/color"
	"image/draw"
	"image/png"
	"os"
	"strconv"

	xdraw "golang.org/x/image/draw"
)

func silKey(c color.NRGBA) bool { return int(c.G) > int(c.R)+60 && int(c.G) > int(c.B)+60 }

func silBox(m *image.NRGBA) image.Rectangle {
	b := m.Bounds()
	x0, y0, x1, y1 := b.Max.X, b.Max.Y, -1, -1
	for y := 0; y < b.Dy(); y++ {
		for x := 0; x < b.Dx(); x++ {
			if !silKey(m.NRGBAAt(x, y)) {
				x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x), max(y1, y)
			}
		}
	}
	return image.Rect(x0, y0, x1+1, y1+1)
}

func silScale(src image.Image, r image.Rectangle, w, h int) *image.NRGBA {
	out := image.NewNRGBA(image.Rect(0, 0, w, h))
	xdraw.CatmullRom.Scale(out, out.Bounds(), src, r, xdraw.Src, nil)
	return out
}

func cmdV2SilFill(args []string) {
	n, _ := strconv.Atoi(args[3-1])
	clay := silScale(silLoad(args[1-1]), silLoad(args[1-1]).Bounds(), n, n)
	cand0 := silLoad(args[2-1])
	cb, kb := silBox(clay), silBox(cand0)
	reg := image.NewNRGBA(image.Rect(0, 0, n, n))
	draw.Draw(reg, reg.Bounds(), &image.Uniform{color.NRGBA{0, 255, 0, 255}}, image.Point{}, draw.Src)
	draw.Draw(reg, cb, silScale(cand0, kb, cb.Dx(), cb.Dy()), image.Point{}, draw.Src)
	out := image.NewNRGBA(reg.Bounds())
	filled := 0
	for y := 0; y < n; y++ {
		for x := 0; x < n; x++ {
			c, k := clay.NRGBAAt(x, y), reg.NRGBAAt(x, y)
			switch {
			case silKey(c):
				out.SetNRGBA(x, y, color.NRGBA{0, 255, 0, 255})
			case silKey(k):
				out.SetNRGBA(x, y, c)
				filled++
			default:
				out.SetNRGBA(x, y, k)
			}
		}
	}
	// Fill the clay-filled band from the nearest painted texel (repeated 1-px dilation of the
	// painted region into it), so the refine starts from chitin, not grey clay.
	if len(args) > 4 && args[5-1] == "paint" {
		need := make([]bool, n*n)
		for y := 0; y < n; y++ {
			for x := 0; x < n; x++ {
				need[y*n+x] = !silKey(clay.NRGBAAt(x, y)) && silKey(reg.NRGBAAt(x, y))
			}
		}
		for pass := 0; pass < 64; pass++ {
			changed := 0
			next := append([]bool(nil), need...)
			for y := 0; y < n; y++ {
				for x := 0; x < n; x++ {
					if !need[y*n+x] {
						continue
					}
					var r, g, b, k int
					for _, d := range [][2]int{{1, 0}, {-1, 0}, {0, 1}, {0, -1}} {
						xx, yy := x+d[0], y+d[1]
						if xx < 0 || yy < 0 || xx >= n || yy >= n || need[yy*n+xx] || silKey(out.NRGBAAt(xx, yy)) {
							continue
						}
						c := out.NRGBAAt(xx, yy)
						r, g, b, k = r+int(c.R), g+int(c.G), b+int(c.B), k+1
					}
					if k > 0 {
						out.SetNRGBA(x, y, color.NRGBA{uint8(r / k), uint8(g / k), uint8(b / k), 255})
						next[y*n+x] = false
						changed++
					}
				}
			}
			need = next
			if changed == 0 {
				break
			}
		}
	}
	f, _ := os.Create(args[4-1])
	png.Encode(f, out)
	f.Close()
	fmt.Printf("clay box %v, cand box %v, clay-filled texels %d\n", cb, kb, filled)
}
func silLoad(p string) *image.NRGBA {
	f, err := os.Open(p)
	if err != nil {
		panic(err)
	}
	defer f.Close()
	i, err := png.Decode(f)
	if err != nil {
		panic(err)
	}
	n := image.NewNRGBA(i.Bounds())
	draw.Draw(n, n.Bounds(), i, i.Bounds().Min, draw.Src)
	return n
}

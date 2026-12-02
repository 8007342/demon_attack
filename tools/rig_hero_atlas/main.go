// Command rig_hero_atlas packs the boss-rig-v2 hero view's finished layers
// (the matted generative hero, `finish.lua --collect`) into the game's
// rig-hero atlas (boss-fight-console 4.5 / boss-rig-v2 4.6, change
// boss-live-a5000).
//
// Inputs, per hull with a pick under art/sprites/sources/boss-rig-v2/<hull>/
// (recipe*.json; the one with an Apache-2.0 model ships): OUT/<hull>/v2/parts.json (demon-attack.boss-parts/v1) and its
// hero view's fin_L_<id>.png, OUT = ~/.cache/tillandsias-project/boss-rig-v2
// (rebuilt from the committed pick: plan/render-runs/boss-rig-v2.md, "A5000
// run 1"). Gate layers are skipped (painted live). A `components` pack (thin
// spikes) becomes one sprite per component (id `<layer>#<k>`, the ids of
// lib/game/boss_rig_parts.dart), so the fight hides each piece as it flies.
//
// A pick whose recipe licence is not Apache-2.0 is refused: FLUX art stays
// provisional and never reaches the game (licence spec, 2026-12-01).
//
//	go run . pack    -> assets/images/boss-<hull>-rig-<n>.png,
//	                    lib/game/boss_rig_hero_atlas.dart
//	go run . check   regenerate in memory and compare (exit 1 on a difference)
//
// Run from tools/rig_hero_atlas (the repo root is ../..; -root and -out
// override). Go standard library only; deterministic.
package main

import (
	"bytes"
	"encoding/json"
	"flag"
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

const (
	dartFile = "lib/game/boss_rig_hero_atlas.dart"
	pageSide = 2048 // phone-safe texture side
	heroPPU  = 2.0  // px per arena unit of every packed sprite (the bake's S0 density)
	pad      = 1    // px between sprites
)

type component struct {
	RectPx  [4]int     `json:"rect_px"`
	Release string     `json:"release"`
	Root    [2]float64 `json:"root"`
}

type layer struct {
	ID         string      `json:"id"`
	File       string      `json:"file"`
	Texel      float64     `json:"texel"`
	Size       [2]int      `json:"size"`
	Dxy        [2]float64  `json:"dxy"`
	Order      int         `json:"order"`
	Pack       string      `json:"pack"`
	Components []component `json:"components"`
}

type view struct {
	Tag    string  `json:"tag"`
	Layers []layer `json:"layers"`
}

type parts struct {
	Hero  string `json:"hero"`
	Views []view `json:"views"`
}

type recipe struct {
	Hull  string `json:"hull"`
	Model struct {
		Name    string `json:"name"`
		Licence string `json:"licence"`
	} `json:"model"`
}

// sprite is one packed piece: its id, draw order, trimmed pixels and where
// its top-left sits in hull-local arena units.
type sprite struct {
	id     string
	order  int
	img    *image.NRGBA
	dx, dy float64
	ppu    float64
	page   int
	x, y   int
}

func main() {
	root := flag.String("root", "../..", "repository root")
	out := flag.String("out", filepath.Join(os.Getenv("HOME"), ".cache/tillandsias-project/boss-rig-v2"), "rig-v2 output root")
	flag.Parse()
	cmd := flag.Arg(0)
	if cmd != "pack" && cmd != "check" {
		fmt.Fprintln(os.Stderr, "usage: rig_hero_atlas [-root R] [-out OUT] pack|check")
		os.Exit(2)
	}
	files, err := build(*root, *out)
	if err != nil {
		fmt.Fprintln(os.Stderr, "rig_hero_atlas:", err)
		os.Exit(1)
	}
	names := make([]string, 0, len(files))
	for k := range files {
		names = append(names, k)
	}
	sort.Strings(names)
	bad := 0
	for _, k := range names {
		p := filepath.Join(*root, k)
		if cmd == "check" {
			old, err := os.ReadFile(p)
			if err != nil || !bytes.Equal(old, files[k]) {
				fmt.Println("differs:", k)
				bad++
			}
			continue
		}
		if err := os.WriteFile(p, files[k], 0o644); err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		fmt.Printf("%s %d bytes\n", k, len(files[k]))
	}
	if bad > 0 {
		os.Exit(1)
	}
}

func build(root, out string) (map[string][]byte, error) {
	picks, _ := filepath.Glob(filepath.Join(root, "art/sprites/sources/boss-rig-v2/*/recipe*.json"))
	shipped := map[string]string{} // hull -> its one Apache-2.0 recipe
	sort.Strings(picks)
	files := map[string][]byte{}
	var dart strings.Builder
	dart.WriteString(header)
	dart.WriteString("const bossRigHeroHulls = <String, BossRigHero>{\n")
	for _, rp := range picks {
		var r recipe
		if err := readJSON(rp, &r); err != nil {
			return nil, err
		}
		lic := strings.ToLower(r.Model.Licence)
		if !strings.Contains(lic, "apache") {
			fmt.Fprintf(os.Stderr, "skip %s: pick licence %q is not Apache-2.0 (provisional art stays out of the game)\n", r.Hull, r.Model.Licence)
			continue
		}
		if prev, ok := shipped[r.Hull]; ok {
			return nil, fmt.Errorf("%s: two Apache-2.0 picks (%s, %s); keep one", r.Hull, prev, rp)
		}
		shipped[r.Hull] = rp
		sprites, hidden, err := hullSprites(filepath.Join(out, r.Hull, "v2"))
		if err != nil {
			return nil, fmt.Errorf("%s: %w", r.Hull, err)
		}
		pages := packPages(sprites)
		var assets []string
		for i, pg := range pages {
			name := fmt.Sprintf("assets/images/boss-%s-rig-%d.png", r.Hull, i)
			var b bytes.Buffer
			enc := png.Encoder{CompressionLevel: png.BestCompression}
			if err := enc.Encode(&b, pg); err != nil {
				return nil, err
			}
			files[name] = b.Bytes()
			assets = append(assets, strings.TrimPrefix(name, "assets/images/")) // Flame-relative, like BossHeroHull.pages
		}
		fmt.Fprintf(&dart, "  '%s': BossRigHero(\n    '%s',\n    [%s],\n    [\n", r.Hull, r.Hull, quoteAll(assets))
		for _, s := range sprites {
			b := s.img.Bounds()
			fmt.Fprintf(&dart, "      BossRigHeroLayer('%s', %d, %d, %d, %d, %d, %s, %s, %s),\n",
				s.id, s.page, s.x, s.y, b.Dx(), b.Dy(), num(s.dx), num(s.dy), num(s.ppu))
		}
		dart.WriteString("    ],\n    hidden: [")
		dart.WriteString(quoteAll(hidden))
		dart.WriteString("],\n  ),\n")
	}
	dart.WriteString("};\n")
	files[dartFile] = []byte(dart.String())
	return files, nil
}

func hullSprites(dir string) ([]*sprite, []string, error) {
	var p parts
	if err := readJSON(filepath.Join(dir, "parts.json"), &p); err != nil {
		return nil, nil, err
	}
	var hero *view
	for i := range p.Views {
		if p.Views[i].Tag == p.Hero {
			hero = &p.Views[i]
		}
	}
	if hero == nil {
		return nil, nil, fmt.Errorf("no hero view %q in parts.json", p.Hero)
	}
	ls := append([]layer(nil), hero.Layers...)
	sort.SliceStable(ls, func(i, j int) bool {
		if ls[i].Order != ls[j].Order {
			return ls[i].Order < ls[j].Order
		}
		return ls[i].ID < ls[j].ID
	})
	var out []*sprite
	var hidden []string // pieces with no opaque texel in the hero view (occluded)
	for _, l := range ls {
		if strings.HasPrefix(l.ID, "gate") {
			continue
		}
		img, err := readPNG(filepath.Join(dir, l.File))
		if err != nil {
			return nil, nil, err
		}
		// The finished layer file may be denser than the manifest's texel (v2matte writes the
		// render frame's resolution): k file px per manifest px, so the file holds texel*k px per
		// unit; every sprite is resampled to [heroPPU].
		k := float64(img.Bounds().Dx()) / float64(l.Size[0])
		ppu := l.Texel * k
		add := func(s *sprite, id string) {
			s.id = id
			s.order = l.Order
			s.dx = l.Dxy[0] + float64(s.x)/ppu
			s.dy = l.Dxy[1] + float64(s.y)/ppu
			if f := heroPPU / ppu; f < 1 {
				b := s.img.Bounds()
				s.img = downscale(s.img, max(1, int(math.Round(float64(b.Dx())*f))), max(1, int(math.Round(float64(b.Dy())*f))))
				s.ppu = heroPPU
			} else {
				s.ppu = ppu
			}
			out = append(out, s)
		}
		if l.Pack == "components" {
			for c, comp := range l.Components {
				q := comp.RectPx
				r := image.Rect(int(float64(q[0])*k), int(float64(q[1])*k), int(math.Ceil(float64(q[0]+q[2])*k)), int(math.Ceil(float64(q[1]+q[3])*k)))
				if r.Empty() {
					continue
				}
				if s := trimmed(img, r); s != nil {
					add(s, fmt.Sprintf("%s#%d", l.ID, c))
				} else {
					hidden = append(hidden, fmt.Sprintf("%s#%d", l.ID, c))
				}
			}
			continue
		}
		if s := trimmed(img, img.Bounds()); s != nil {
			add(s, l.ID)
		} else {
			hidden = append(hidden, l.ID)
		}
	}
	return out, hidden, nil
}

// trimmed copies the opaque bounding box of src within r; x, y hold the
// box's top-left in src pixels (until packing overwrites them).
func trimmed(src *image.NRGBA, r image.Rectangle) *sprite {
	r = r.Intersect(src.Bounds())
	minX, minY, maxX, maxY := r.Max.X, r.Max.Y, r.Min.X-1, r.Min.Y-1
	for y := r.Min.Y; y < r.Max.Y; y++ {
		for x := r.Min.X; x < r.Max.X; x++ {
			if src.NRGBAAt(x, y).A > 0 {
				minX, minY = min(minX, x), min(minY, y)
				maxX, maxY = max(maxX, x), max(maxY, y)
			}
		}
	}
	if maxX < minX {
		return nil
	}
	b := image.Rect(minX, minY, maxX+1, maxY+1)
	dst := image.NewNRGBA(image.Rect(0, 0, b.Dx(), b.Dy()))
	draw.Draw(dst, dst.Bounds(), src, b.Min, draw.Src)
	return &sprite{img: dst, x: minX, y: minY}
}

// packPages shelf-packs the sprites (tallest first, ties on id) into
// pageSide pages and records each sprite's page and position.
func packPages(ss []*sprite) []*image.NRGBA {
	idx := make([]*sprite, len(ss))
	copy(idx, ss)
	sort.SliceStable(idx, func(i, j int) bool {
		hi, hj := idx[i].img.Bounds().Dy(), idx[j].img.Bounds().Dy()
		if hi != hj {
			return hi > hj
		}
		return idx[i].id < idx[j].id
	})
	var pages []*image.NRGBA
	page, x, y, shelf := -1, 0, 0, 0
	newPage := func() {
		pages = append(pages, image.NewNRGBA(image.Rect(0, 0, pageSide, pageSide)))
		page, x, y, shelf = len(pages)-1, 0, 0, 0
	}
	newPage()
	for _, s := range idx {
		b := s.img.Bounds()
		if b.Dx() > pageSide || b.Dy() > pageSide {
			panic(fmt.Sprintf("sprite %s (%dx%d) exceeds the page", s.id, b.Dx(), b.Dy()))
		}
		if x+b.Dx() > pageSide {
			x, y, shelf = 0, y+shelf+pad, 0
		}
		if y+b.Dy() > pageSide {
			newPage()
		}
		s.page, s.x, s.y = page, x, y
		draw.Draw(pages[page], image.Rect(x, y, x+b.Dx(), y+b.Dy()), s.img, image.Point{}, draw.Src)
		x += b.Dx() + pad
		shelf = max(shelf, b.Dy())
	}
	// Crop each page to its used height (rounded up to 4 px).
	for i, pg := range pages {
		h := 0
		for _, s := range ss {
			if s.page == i {
				h = max(h, s.y+s.img.Bounds().Dy())
			}
		}
		h = (h + 3) / 4 * 4
		c := image.NewNRGBA(image.Rect(0, 0, pageSide, h))
		draw.Draw(c, c.Bounds(), pg, image.Point{}, draw.Src)
		pages[i] = c
	}
	return pages
}

// downscale: an area average (alpha-premultiplied) of src to w x h, w and h no larger than src.
func downscale(src *image.NRGBA, w, h int) *image.NRGBA {
	b := src.Bounds()
	sw, sh := b.Dx(), b.Dy()
	out := image.NewNRGBA(image.Rect(0, 0, w, h))
	fx, fy := float64(sw)/float64(w), float64(sh)/float64(h)
	for y := 0; y < h; y++ {
		y0, y1 := float64(y)*fy, float64(y+1)*fy
		for x := 0; x < w; x++ {
			x0, x1 := float64(x)*fx, float64(x+1)*fx
			var r, g, bl, a, wt float64
			for sy := int(y0); sy < int(math.Ceil(y1)) && sy < sh; sy++ {
				wy := math.Min(y1, float64(sy+1)) - math.Max(y0, float64(sy))
				for sx := int(x0); sx < int(math.Ceil(x1)) && sx < sw; sx++ {
					wx := math.Min(x1, float64(sx+1)) - math.Max(x0, float64(sx))
					c := src.NRGBAAt(b.Min.X+sx, b.Min.Y+sy)
					ww := wx * wy
					al := float64(c.A) * ww
					r, g, bl, a, wt = r+float64(c.R)*al, g+float64(c.G)*al, bl+float64(c.B)*al, a+al, wt+ww
				}
			}
			if a <= 0 {
				continue
			}
			out.SetNRGBA(x, y, color.NRGBA{uint8(r/a + .5), uint8(g/a + .5), uint8(bl/a + .5), uint8(a/wt + .5)})
		}
	}
	return out
}

func readJSON(p string, v any) error {
	b, err := os.ReadFile(p)
	if err != nil {
		return err
	}
	return json.Unmarshal(b, v)
}

func readPNG(p string) (*image.NRGBA, error) {
	f, err := os.Open(p)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	img, err := png.Decode(f)
	if err != nil {
		return nil, fmt.Errorf("%s: %w", p, err)
	}
	if n, ok := img.(*image.NRGBA); ok {
		return n, nil
	}
	n := image.NewNRGBA(img.Bounds())
	draw.Draw(n, n.Bounds(), img, img.Bounds().Min, draw.Src)
	return n, nil
}

func num(f float64) string {
	s := fmt.Sprintf("%.2f", f)
	if s == "-0.00" {
		s = "0.00"
	}
	return s
}

func quoteAll(ss []string) string {
	q := make([]string, len(ss))
	for i, s := range ss {
		q[i] = "'" + s + "'"
	}
	return strings.Join(q, ", ")
}

const header = `// GENERATED by tools/rig_hero_atlas (go run . pack) from the boss-rig-v2
// hero view's finished layers of each hull's committed pick
// (art/sprites/sources/boss-rig-v2/<hull>/recipe*.json). Do not edit:
// regenerate (CLAUDE.md section 4). Only Apache-2.0 picks are packed.
// --- boss-live-a5000: the rig-v2 hero layer art (boss-fight-console 4.5)

/// One packed piece of a hull's rig-v2 hero view: its rig id (the ids of
/// lib/game/boss_rig_parts.dart: ` + "`wingR`, `carapace.spikes#3`" + `), atlas page and
/// source rect (px), the top-left of its destination in hull-local arena
/// units, and its pixels per unit. Listed in draw order.
class BossRigHeroLayer {
  const BossRigHeroLayer(
    this.id,
    this.page,
    this.x,
    this.y,
    this.w,
    this.h,
    this.dx,
    this.dy,
    this.ppu,
  );
  final String id;
  final int page, x, y, w, h;
  final double dx, dy, ppu;
}

/// A hull's rig-v2 hero art: its key (BossHeroHull.key), page assets and
/// layers in draw order.
class BossRigHero {
  const BossRigHero(this.key, this.pages, this.layers, {this.hidden = const []});
  final String key;
  final List<String> pages;
  final List<BossRigHeroLayer> layers;

  /// Rig pieces with no visible texel in the hero view (occluded): the hull
  /// never draws them, so their debris falls unseen (boss-debris-edges).
  final List<String> hidden;
}

/// The hulls with rig-v2 hero art, by hero hull key.
abstract final class BossRigHeroAtlas {
  static const hulls = bossRigHeroHulls;
}

`

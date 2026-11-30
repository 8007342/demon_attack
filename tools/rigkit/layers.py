# boss-rig-v2 (design 1-2): breakaway part layers on the v2 tilt grid, in headless Blender (bpy).
# Python only because bpy forces it (forge order: Lua > Rust > Go). Run through tools/rigkit/v2.lua.
#
#   PY=$(lua tools/boss_rig/setup_bpy.lua)
#   forge-guard run --need-mb 2500 --threads 8 -- $PY -I tools/rigkit/layers.py FAMILY.json OUT --hull HULL
#        [--views stored|hero|all] [--tilt thin|all] [--render-scale 2] [--threads 8]
#
# One hull per process. Per stored view of views_v2 it writes OUT/<hull>/v2/<view>/:
#   comp_clay.png  the whole hull, Workbench clay with cavity (review, finish reference)
#   comp_mat.png   the whole hull, flat, no AA: R = material code, G = group index + 1, B = 255
#   comp_nd.png    the whole hull, Cycles, 16 bit: R, G = camera-space normal x, y (0.5 + n/2), B = depth (1 = near)
#   L_<group>_nd.png, L_<group>_mat.png   one fracture group alone (un-occluded), cropped to its rect
# and OUT/<hull>/v2/parts.raw.json (schema demon-attack.boss-parts-raw/v1): frame, ppu, the groups with
# their release stage, and per view each layer's pixel rect, pivot, root, depth and debris components.
# rigsheet v2manifest turns it into the parts manifest (demon-attack.boss-parts/v1).
import json, math, os, resource, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import rigkit as K  # noqa: E402
from mathutils import Vector  # noqa: E402


def opts(argv):
    args, opt, i = [], {}, 0
    while i < len(argv):
        if argv[i].startswith('--'):
            opt[argv[i][2:]] = argv[i + 1]; i += 2
        else:
            args.append(argv[i]); i += 1
    return args, opt


def base_prim(ob):
    p = ob['prim']
    return p[:-2] if p.endswith('.m') else p


def islands(ob):
    """Vertex-index islands of a mesh (one per array element), by union-find over faces."""
    me = ob.data; par = list(range(len(me.vertices)))
    def find(a):
        while par[a] != a:
            par[a] = par[par[a]]; a = par[a]
        return a
    for poly in me.polygons:
        vs = list(poly.vertices)
        for v in vs[1:]:
            ra, rb = find(vs[0]), find(v)
            if ra != rb:
                par[rb] = ra
    out = {}
    for v in range(len(me.vertices)):
        out.setdefault(find(v), []).append(v)
    return [sorted(x) for x in out.values()]


def island_root(ob, idx, mount, ring):
    """Root of one component: a horn's first ring centre (its lowest vertex indices); otherwise the
    mount-facing tenth of its vertices (dorsal: lowest, ventral: highest, else nearest the centreline)."""
    vs = [ob.matrix_world @ ob.data.vertices[i].co for i in idx]
    if ring and len(vs) > ring:
        band = vs[:ring]
    else:
        key = {'dorsal': lambda v: v.z, 'ventral': lambda v: -v.z}.get(mount, lambda v: abs(v.x))
        band = sorted(vs, key=key)[:max(1, len(vs) // 10)]
    return sum(band, Vector()) / len(band), vs


def size_class(length):
    return 's' if length <= 20 else ('m' if length <= 60 else 'l')  # carrier_breakup.dart BreakupSize


def nd_material(near, far):
    """Camera-space normal x, y in R, G and depth (1 = near) in B: one Cycles render per layer."""
    def b(nt, em):
        geo = nt.nodes.new('ShaderNodeNewGeometry')
        vt = nt.nodes.new('ShaderNodeVectorTransform')
        vt.vector_type = 'NORMAL'; vt.convert_from = 'WORLD'; vt.convert_to = 'CAMERA'
        ma = nt.nodes.new('ShaderNodeVectorMath'); ma.operation = 'MULTIPLY_ADD'
        ma.inputs[1].default_value = (0.5, 0.5, 0.5); ma.inputs[2].default_value = (0.5, 0.5, 0.5)
        sp = nt.nodes.new('ShaderNodeSeparateXYZ'); cb = nt.nodes.new('ShaderNodeCombineXYZ')
        cd = nt.nodes.new('ShaderNodeCameraData'); mr = nt.nodes.new('ShaderNodeMapRange')
        mr.inputs['From Min'].default_value = near; mr.inputs['From Max'].default_value = far
        mr.inputs['To Min'].default_value = 1.0; mr.inputs['To Max'].default_value = 0.0
        nt.links.new(geo.outputs['Normal'], vt.inputs['Vector'])
        nt.links.new(vt.outputs['Vector'], ma.inputs[0])
        nt.links.new(ma.outputs['Vector'], sp.inputs['Vector'])
        nt.links.new(sp.outputs['X'], cb.inputs['X']); nt.links.new(sp.outputs['Y'], cb.inputs['Y'])
        nt.links.new(cd.outputs['View Z Depth'], mr.inputs['Value'])
        nt.links.new(mr.outputs['Result'], cb.inputs['Z'])
        nt.links.new(cb.outputs['Vector'], em.inputs['Color'])
    return K.emission_material('nd', b)


def render(sc, path, kind, obs, ctx, border=None):
    rs = sc.render
    rs.use_border = bool(border); rs.use_crop_to_border = bool(border)
    if border:
        rs.border_min_x, rs.border_max_x, rs.border_min_y, rs.border_max_y = border
    if kind == 'nd':
        rs.engine = 'CYCLES'; sc.cycles.samples = 1
        sc.view_settings.view_transform = 'Raw'; rs.image_settings.color_depth = '16'
        K.set_override({'_': obs}, lambda ob: ctx['nd'])
    else:
        rs.engine = 'BLENDER_WORKBENCH'; rs.image_settings.color_depth = '8'
        sh = sc.display.shading; sh.show_shadows = False
        if kind == 'clay':
            sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_cavity = True; sh.cavity_type = 'BOTH'
            sc.display.render_aa = '8'; sc.view_settings.view_transform = 'Standard'
            K.set_override({'_': obs}, lambda ob: ctx['mats'][ob['tag']])
        else:  # mat: flat ids, no AA
            sh.light = 'FLAT'; sh.color_type = 'OBJECT'; sh.show_cavity = False
            sc.display.render_aa = 'OFF'; sc.view_settings.view_transform = 'Raw'
            for ob in obs:
                ob.color = (ctx['tagcode'][ob['tag']] / 255, (ctx['gindex'][ob['group']] + 1) / 255, 1.0, 1.0)
    rs.image_settings.color_mode = 'RGBA'; rs.filepath = path
    bpy.ops.render.render(write_still=True)


def v2_frame(g, hull, objs, ppu):
    """One frame for every v2 view (stored and mirrored), clipped to the hull's envelope."""
    verts = list(K.all_verts(objs)); x0 = y0 = 1e9; x1 = y1 = -1e9
    for v3 in K.views_v2(g, 'all'):
        b = K.view_basis3(*v3)
        for v in verts:
            sx, sy = K.project(v, b)
            x0, x1, y0, y1 = min(x0, sx), max(x1, sx), min(y0, sy), max(y1, sy)
    m = g.get('render', {}).get('margin', 6)
    x0, y0 = math.floor(x0 - m), math.floor(y0 - m); x1, y1 = math.ceil(x1 + m), math.ceil(y1 + m)
    env = K.envelope(g, hull)
    if env:
        x0, y0, x1, y1 = max(x0, env[0]), max(y0, env[1]), min(x1, env[2]), min(y1, env[3])
    W = math.ceil((x1 - x0) * ppu / 2) * 2; H = math.ceil((y1 - y0) * ppu / 2) * 2
    return (x0, y0, x0 + W / ppu, y0 + H / ppu), W, H, max(v.length for v in verts)


def main(argv):
    args, opt = opts(argv)
    g = K.load_family(args[0]); out = args[1]; hull = opt['hull']; h = g['hulls'][hull]
    v2 = g['views_v2']; scale = float(opt.get('render-scale', v2['render_scale']))
    tilt = opt.get('tilt', v2['store']['tilt']); which = opt.get('views', 'stored')
    t0 = time.time()
    sc, cam = K.setup_scene(int(opt.get('threads', 8)))
    sc.render.dither_intensity = 0.0  # the mat ids and the 16-bit nd values must be exact (dither adds +-1 noise)
    ppu = max(h['texel'].values()) * scale
    K.clear_scene(); objs = K.build_hull(g, hull, 'S0'); bpy.context.view_layer.update()
    frame, W, H, radius = v2_frame(g, hull, objs, ppu)
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = W, H, 100
    near, far = K.DIST - radius, K.DIST + radius
    insts = {i['id']: i for i in K.instances(g, hull)}
    groups = K.fracture_groups(g, hull)
    for iid, i in insts.items():  # runtime slots (gates, hatches): drawn by their painters, never shed
        if i['slot'] in g['breakaway']['runtime']:
            groups.append({'id': iid, 'inst': iid, 'slot': i['slot'], 'set': i['set'], 'kind': 'runtime',
                           'prims': sorted({base_prim(ob) for ob in objs.get(iid, [])}), 'release': 'runtime',
                           'seq': 0, 'thin': False, 'mount': i['def'].get('mount'), 'mirror': i['sign'], 'core': False})
    by = {(gr['inst'], pn): gr for gr in groups for pn in gr['prims']}
    gobs = {gr['id']: [] for gr in groups}
    for iid, lst in objs.items():
        for ob in lst:
            gr = by[(iid, base_prim(ob))]; ob['group'] = gr['id']; gobs[gr['id']].append(ob)
    groups = [gr for gr in groups if gobs[gr['id']]]  # a prim may build nothing (cleared arrays)
    prim_def = {(iid, p['name']): p for iid, i in insts.items() for p in i['def']['prims']}
    tags = list(g['materials'].keys())
    ctx = {'mats': K.clay_materials(g), 'nd': nd_material(near, far),
           'tagcode': {t: (k + 1) * 20 for k, t in enumerate(tags)},
           'gindex': {gr['id']: k for k, gr in enumerate(groups)}}
    allobs = [ob for lst in objs.values() for ob in lst]
    hero = tuple(v2['hero'])
    raw = {'schema': 'demon-attack.boss-parts-raw/v1', 'family': g['_path'], 'hull': hull, 'title': h['title'],
           'tour': h.get('tour'), 'extent': h.get('extent', 1.0), 'texel': h['texel'], 'render_scale': scale,
           'ppu': ppu, 'frame': frame, 'size': [W, H], 'envelope': K.envelope(g, hull),
           'origin_px': [round(-frame[0] * ppu, 3), round(-frame[1] * ppu, 3)],
           'depth': {'near': near, 'far': far, 'map': 'B = 1 - (viewZ - near) / (far - near), 16 bit'},
           'material_codes': ctx['tagcode'], 'stages': g['breakaway']['stages'], 'tilt_store': tilt,
           'hero': K.view_tag3(*hero), 'generated': h.get('generated'), 'groups': groups, 'views': {}, 'timing': {}}
    # hero roots settle the hatch releases and the debris components (hull-local, hero view)
    hb = K.view_basis3(*hero)
    for gr in groups:
        obs = gobs[gr['id']]
        comps = []
        for ob in obs:
            pd = prim_def.get((gr['inst'], base_prim(ob)), {})
            child = pd.get('child', pd) if pd.get('type') == 'array' else pd
            ring = child.get('seg', 8) if child.get('type') == 'horn' else 0
            for idx in (islands(ob) if gr['thin'] else [list(range(len(ob.data.vertices)))]):
                root, vs = island_root(ob, idx, gr['mount'], ring)
                tip = max(vs, key=lambda v: (v - root).length)
                comps.append((root, tip, vs))
        allv = [v for c in comps for v in c[2]]
        root = sum((c[0] for c in comps), Vector()) / len(comps)
        gr['_comps'] = comps; gr['_pivot'] = sum(allv, Vector()) / len(allv); gr['_root'] = root
        # hatch tiers settle per component (a spine row spans several tiers); the layer keeps its
        # rule release, which is when its last component goes
        gr['_crel'] = [gr['release'] if gr['release'] == 'runtime' else K.hatch_release(g, hull, gr, K.project(c[0], hb))
                       for c in comps]
        if gr['release'] != 'runtime':
            gr['release'] = max(gr['_crel'] + [gr['release']], key=lambda s: g['breakaway']['stages'].index(s))
    stage_ix = {s: k for k, s in enumerate(g['breakaway']['stages'])}
    nrend = 0
    for v3 in K.views_v2(g, which):
        tv = time.time()
        basis = K.view_basis3(*v3); K.place_camera(cam, basis, frame); bpy.context.view_layer.update()
        tag = K.view_tag3(*v3); d = os.path.join(out, hull, 'v2', tag); os.makedirs(d, exist_ok=True)
        for ob in allobs:
            ob.hide_render = False
        for kind in ('clay', 'mat', 'nd'):
            render(sc, os.path.join(d, 'comp_%s.png' % kind), kind, allobs, ctx); nrend += 1
        gate, fails = K.gate_view(g, objs, basis, sc)
        right, up, back = basis
        P = lambda v: K.project(v, basis)
        pxy = lambda q: ((q[0] - frame[0]) * ppu, (q[1] - frame[1]) * ppu)
        vrec = {'pitch': v3[0], 'heading': v3[1], 'bank': v3[2], 'hero': v3 == hero,
                'camera': {'right': [round(c, 6) for c in right], 'up': [round(c, 6) for c in up],
                           'back': [round(c, 6) for c in back]},
                'anchors': gate, 'gate_fail': fails, 'layers': {}}
        for gr in groups:
            if v3 != hero and tilt == 'thin' and not gr['thin']:
                continue
            obs = gobs[gr['id']]
            pr = [P(v) for c in gr['_comps'] for v in c[2]]
            mpx = 4
            px0 = max(0, math.floor((min(q[0] for q in pr) - frame[0]) * ppu) - mpx)
            py0 = max(0, math.floor((min(q[1] for q in pr) - frame[1]) * ppu) - mpx)
            px1 = min(W, math.ceil((max(q[0] for q in pr) - frame[0]) * ppu) + mpx)
            py1 = min(H, math.ceil((max(q[1] for q in pr) - frame[1]) * ppu) + mpx)
            if px1 - px0 < 2 or py1 - py0 < 2:
                continue  # wholly outside the envelope in this view
            for ob in allobs:
                ob.hide_render = ob['group'] != gr['id']
            border = (px0 / W, px1 / W, 1 - py1 / H, 1 - py0 / H)
            for kind in ('nd', 'mat'):
                render(sc, os.path.join(d, 'L_%s_%s.png' % (gr['id'], kind)), kind, obs, ctx, border); nrend += 1
            comps = []
            for ci, (root, tip, vs) in enumerate(gr['_comps']):
                r2, t2 = P(root), P(tip); ln = math.hypot(t2[0] - r2[0], t2[1] - r2[1])
                cx = [P(v) for v in vs]
                a0, b0 = pxy((min(q[0] for q in cx), min(q[1] for q in cx)))
                a1, b1 = pxy((max(q[0] for q in cx), max(q[1] for q in cx)))
                comps.append({'root': [round(r2[0], 2), round(r2[1], 2)],
                              'axis': [round((t2[0] - r2[0]) / ln, 4), round((t2[1] - r2[1]) / ln, 4)] if ln > 1e-6 else [0, -1],
                              'length': round(ln, 2), 'size': size_class(ln), 'release': gr['_crel'][ci],
                              'rect_px': [max(0, math.floor(a0) - px0 - 1), max(0, math.floor(b0) - py0 - 1),
                                          math.ceil(a1 - a0) + 2, math.ceil(b1 - b0) + 2]})
            vrec['layers'][gr['id']] = {
                'rect_px': [px0, py0, px1 - px0, py1 - py0],
                'pivot': [round(c, 2) for c in P(gr['_pivot'])], 'root': [round(c, 2) for c in P(gr['_root'])],
                'depth': round(sum(v.dot(back) for c in gr['_comps'] for v in c[2]) / len(pr), 2),
                'components': comps}
        for ob in allobs:
            ob.hide_render = False
        raw['views'][tag] = vrec; raw['timing'][tag] = round(time.time() - tv, 2)
        print('%s %s: %d layers, %.1f s' % (hull, tag, len(vrec['layers']), time.time() - tv), flush=True)
    for gr in groups:
        gr['pivot3'] = [round(c, 2) for c in gr.pop('_pivot')]; gr['root3'] = [round(c, 2) for c in gr.pop('_root')]
        gr['components'] = len(gr.pop('_comps')); gr.pop('_crel'); gr['stage_index'] = stage_ix.get(gr['release'], -1)
    raw['timing']['total_s'] = round(time.time() - t0, 1); raw['timing']['renders'] = nrend
    raw['peak_rss_mb'] = round(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / 1024, 1)
    with open(os.path.join(out, hull, 'v2', 'parts.raw.json'), 'w') as fh:
        json.dump(raw, fh, indent=1)
    hf = raw['views'].get(raw['hero'], {}).get('gate_fail', [])
    print('%s: %d views, %d groups, %d renders in %.1f s, peak RSS %.0f MB, hero gate %s' % (
        hull, len(raw['views']), len(groups), nrend, raw['timing']['total_s'], raw['peak_rss_mb'],
        'ok' if not hf else '%d failures %s' % (len(hf), hf[:3])), flush=True)
    return 2 if hf else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))

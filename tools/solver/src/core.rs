//! 谜题规则核心。与 synodia/src/core/puzzle_core.gd 逐条对应，两边用随机回放做一致性校验。
use crate::level::*;

pub const NO: u8 = 255;
pub const HELD: u8 = 250; // il = HELD + 身体编号

#[derive(Clone, PartialEq, Eq, Debug)]
pub struct St {
    pub bc: [u8; 3],  // 身体所在格；骑乘时为 NO
    pub bh: [u8; 3],  // 手持物品编号
    pub br: [u8; 3],  // 骑在谁身上
    pub il: [u8; 10], // 物品位置
    pub lf: [u16; 10], // 连接器 -> 固定光节点
    pub li: [u16; 10], // 连接器/火种 <-> 物品
    pub ja: [u8; 10], // 干扰目标（装置编号）
    pub co: [u8; 10], // 火种颜色
    pub dev: u32,
    pub tilt: u16,
}

pub struct Seg { pub c: u16, pub lo: i64, pub hi: i64 }
pub struct Core {
    pub lv: Level, pub n: usize, pub nb: usize, pub wi: usize,
    pub adj: Vec<Vec<usize>>, pub paths: Vec<Option<(i64, Vec<Seg>)>>, pub dead: Vec<bool>,
    pub special: Vec<bool>, // 踩上去会改变世界的格子
    pub locsp: Vec<bool>,   // 只有“站在这里”才有意义的格子
    pub has_light: bool, pub has_violet: bool, pub has_eye: bool, pub has_chronos: bool,
}

pub struct Beam { pub u: usize, pub v: End, pub a: usize, pub b: usize, pub za: i64, pub zb: i64 }
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum End { Node(usize), Item(usize) }

impl Core {
    pub fn new(lv: Level, nb: usize) -> Core {
        let n = lv.cells.len(); let w = lv.w as usize; let h = lv.hgt as usize;
        let mut adj = vec![vec![]; n];
        for y in 0..h { for x in 0..w { let i = y * w + x;
            if y > 0 { adj[i].push(i - w) } if x + 1 < w { adj[i].push(i + 1) } if y + 1 < h { adj[i].push(i + w) } if x > 0 { adj[i].push(i - 1) } } }
        let special = lv.cells.iter().map(|c| c.plate.is_some() || c.vent.is_some() || c.scale.is_some()).collect();
        let locsp = lv.cells.iter().map(|c| c.goal || c.pad.is_some()).collect();
        let wi = lv.items.len();
        let has_light = lv.nodes.iter().any(|n| n.emitter.is_none());
        let has_violet = lv.nodes.iter().any(|n| n.emitter.is_none() && n.color == 3);
        let has_eye = lv.devs.iter().any(|d| d.kind == DevKind::Eye);
        let has_chronos = lv.plates.iter().any(|p| p.chronos);
        let mut c = Core { lv, n, nb, wi, adj, paths: vec![], dead: vec![], special, locsp, has_light, has_violet, has_eye, has_chronos };
        c.paths = (0..n * n).map(|_| None).collect();
        for a in 0..n { for b in 0..n { if a != b && c.optical(a) && c.optical(b) { c.paths[a * n + b] = Some(c.path(a, b)); } } }
        c.dead = vec![false; n * n]; let nbox = c.lv.items.iter().filter(|i| i.0 == Item::Box).count();
        for k in 0..n * n { if let Some((_, segs)) = &mut c.paths[k] { let lv = &c.lv; if segs.iter().any(|g| lv.cells[g.c as usize].kind == Kind::Wall) { c.dead[k] = true; }
            segs.retain(|g| { let ce = &lv.cells[g.c as usize]; ce.gate.map_or(false, |d| lv.devs[d].kind == DevKind::Door) || ce.scale.is_some() || (!matches!(ce.kind, Kind::Grille | Kind::Water) && (ce.h > 0 || ce.kind == Kind::Altar || nbox > 1)) }); } }
        c
    }
    fn optical(&self, a: usize) -> bool { let c = &self.lv.cells[a]; !(c.kind == Kind::Wall && c.node.is_none()) || self.lv.devs.iter().any(|d| d.cells.contains(&a)) }

    fn path(&self, a: usize, b: usize) -> (i64, Vec<Seg>) {
        let w = self.lv.w as i64; let (ax, ay, bx, by) = (a as i64 % w, a as i64 / w, b as i64 % w, b as i64 / w);
        let dx = 2 * (bx - ax); let dy = 2 * (by - ay);
        let dxa = if dx == 0 { 1 } else { dx.abs() }; let dya = if dy == 0 { 1 } else { dy.abs() };
        let d = dxa * dya; let mut out = vec![];
        for cy in ay.min(by)..=ay.max(by) { for cx in ax.min(bx)..=ax.max(bx) {
            let c = (cy * w + cx) as usize; if c == a || c == b { continue; }
            let (mut lo, mut hi) = (0i64, d);
            if dx != 0 { let s = dx.signum(); let m = s * 2 * (cx - ax); lo = lo.max((m - 1) * dya); hi = hi.min((m + 1) * dya); }
            if dy != 0 { let s = dy.signum(); let m = s * 2 * (cy - ay); lo = lo.max((m - 1) * dxa); hi = hi.min((m + 1) * dxa); }
            if lo <= hi { out.push(Seg { c: c as u16, lo, hi }); }
        } }
        (d, out)
    }

    pub fn init(&self) -> St {
        let mut s = St { bc: [NO; 3], bh: [NO; 3], br: [NO; 3], il: [NO; 10], lf: [0; 10], li: [0; 10], ja: [NO; 10], co: [0; 10], dev: 0, tilt: 0 };
        for b in 0..self.nb { s.bc[b] = self.lv.spawns[b] as u8; }
        for (i, it) in self.lv.items.iter().enumerate() { s.il[i] = it.1 as u8; s.co[i] = it.2; }
        for (i, chs) in &self.lv.links { for (k, n) in self.lv.nodes.iter().enumerate() { if chs.contains(&self.lv.cells[n.cell].ch) { s.lf[*i] |= 1 << k; } }
            for j in 0..self.wi { if j != *i && chs.contains(&self.lv.cells[self.lv.items[j].1].ch) { s.li[*i] |= 1 << j; s.li[j] |= 1 << *i; } } }
        // 初始装置状态：全部断电，然后结算到稳定
        self.settle(&mut s); s
    }
    pub fn on(&self, s: &St, d: usize) -> bool { s.dev >> d & 1 == 1 }
    pub fn boxes(&self, s: &St, c: usize) -> i32 { let mut k = 0; for i in 0..self.wi { if s.il[i] as usize == c && self.lv.items[i].0 == Item::Box { k += 1; } } k }
    pub fn small_at(&self, s: &St, c: usize) -> Option<usize> { (0..self.wi).find(|&i| s.il[i] as usize == c && self.lv.items[i].0 != Item::Box) }
    /// 地面高度（不含箱子）
    pub fn ground(&self, s: &St, c: usize) -> i32 {
        let ce = &self.lv.cells[c];
        if let Some((k, side)) = ce.scale { let sc = &self.lv.scales[k]; let t = s.tilt >> (2 * k) & 3;
            return match t { 0 => (sc.lo + sc.hi) / 2, 1 => if side == 0 { sc.lo } else { sc.hi }, _ => if side == 1 { sc.lo } else { sc.hi } }; }
        ce.h + if ce.kind == Kind::Altar { 1 } else { 0 }
    }
    pub fn surf(&self, s: &St, c: usize) -> i32 { self.ground(s, c) + self.boxes(s, c) }
    pub fn opaque(&self, s: &St, c: usize) -> bool { let ce = &self.lv.cells[c]; ce.kind == Kind::Wall || ce.gate.map_or(false, |g| self.lv.devs[g].kind == DevKind::Door && !self.on(s, g)) }
    pub fn gate_ok(&self, s: &St, c: usize) -> bool { self.lv.cells[c].gate.map_or(true, |g| self.on(s, g)) }

    pub fn los(&self, s: &St, a: usize, za: i64, b: usize, zb: i64) -> bool {
        if a == b { return true; }
        if self.dead[a * self.n + b] { return false; }
        let (d, segs) = self.paths[a * self.n + b].as_ref().unwrap();
        let dz = zb - za;
        for g in segs { let c = g.c as usize;
            if self.opaque(s, c) { return false; }
            let ce = &self.lv.cells[c]; if ce.kind == Kind::Grille || ce.kind == Kind::Water { continue; }
            let t = if dz >= 0 { g.lo } else { g.hi };
            if za * d + dz * t < 2 * self.surf(s, c) as i64 * d { return false; }
        }
        true
    }
    pub fn item_z(&self, s: &St, i: usize) -> i64 { let c = s.il[i] as usize; 2 * self.surf(s, c) as i64 + 3 }
    pub fn placed(&self, s: &St, i: usize) -> bool { (s.il[i] as usize) < self.n }
    pub fn dev_los(&self, s: &St, a: usize, za: i64, d: usize) -> bool {
        let dv = &self.lv.devs[d];
        dv.cells.iter().any(|&c| { let h = match dv.kind { DevKind::Eye => dv.h, DevKind::Emitter => { let nz = self.lv.nodes.iter().find(|n| n.cell == c).unwrap().z; return self.los(s, a, za, c, nz as i64); } _ => self.lv.cells[c].h }; self.los(s, a, za, c, 2 * h as i64 + 3) })
    }

    /// 光网求解。返回被点亮的接收器节点掩码
    pub fn light(&self, s: &St) -> u32 { self.light_col(s).0 }
    pub fn light_col(&self, s: &St) -> (u32, [u8; 10]) {
        let mut es: Vec<Beam> = Vec::with_capacity(12);
        for i in 0..self.wi {
            if self.lv.items[i].0 != Item::Connector || !self.placed(s, i) { continue; }
            let a = s.il[i] as usize; let za = self.item_z(s, i);
            for (k, nd) in self.lv.nodes.iter().enumerate() { if s.lf[i] >> k & 1 == 1 && self.los(s, a, za, nd.cell, nd.z as i64) { es.push(Beam { u: i, v: End::Node(k), a, b: nd.cell, za, zb: nd.z as i64 }); } }
            for j in 0..self.wi { if s.li[i] >> j & 1 == 1 && self.placed(s, j) && (self.lv.items[j].0 == Item::Ember || j > i) {
                let b = s.il[j] as usize; let zb = self.item_z(s, j); if self.los(s, a, za, b, zb) { es.push(Beam { u: i, v: End::Item(j), a, b, za, zb }); } } }
        }
        if es.is_empty() { return (0, [0; 10]); }
        let w = self.lv.w as i64; let xy = |c: usize| (c as i64 % w, c as i64 / w);
        struct X { e: usize, f: usize, te: (i64, i64), tf: (i64, i64) }
        let mut xs: Vec<X> = vec![];
        for e in 0..es.len() { for f in e + 1..es.len() {
            let (p, p2, q, q2) = (xy(es[e].a), xy(es[e].b), xy(es[f].a), xy(es[f].b));
            let r = (p2.0 - p.0, p2.1 - p.1); let d = (q2.0 - q.0, q2.1 - q.1); let qp = (q.0 - p.0, q.1 - p.1);
            let cr = |a: (i64, i64), b: (i64, i64)| a.0 * b.1 - a.1 * b.0;
            let rs = cr(r, d);
            let (te, tf);
            if rs != 0 {
                let (mut tn, mut un, mut den) = (cr(qp, d), cr(qp, r), rs); if den < 0 { tn = -tn; un = -un; den = -den; }
                if tn < 0 || tn > den || un < 0 || un > den { continue; }
                // 端点碰端点（共用同一节点）不算相交；光束穿过别的连接器本体算相交
                if (tn == 0 || tn == den) && (un == 0 || un == den) { continue; }
                te = (tn, den); tf = (un, den);
            } else {
                if cr(qp, r) != 0 { continue; }
                let rr = r.0 * r.0 + r.1 * r.1; let dot = |a: (i64, i64)| a.0 * r.0 + a.1 * r.1;
                let t0 = dot(qp); let t1 = dot((q2.0 - p.0, q2.1 - p.1)); let lo = t0.min(t1).max(0); let hi = t0.max(t1).min(rr);
                if lo >= hi { continue; }
                let dd = d.0 * d.0 + d.1 * d.1; // 重叠区中点
                te = (lo + hi, 2 * rr);
                // 中点在 f 上的参数: ((p + r*te - q)·d)/dd
                let num = 2 * rr * (-(qp.0 * d.0 + qp.1 * d.1)) + (lo + hi) * (r.0 * d.0 + r.1 * d.1);
                tf = (num, 2 * rr * dd);
            }
            // 高度差 < 1 半格单位才算相交
            let ze = es[e].za * te.1 + (es[e].zb - es[e].za) * te.0; let zf = es[f].za * tf.1 + (es[f].zb - es[f].za) * tf.0;
            if (ze * tf.1 - zf * te.1).abs() < te.1 * tf.1 { xs.push(X { e, f, te, tf }); }
        } }
        let lt = |a: (i64, i64), b: (i64, i64)| a.0 * b.1 < b.0 * a.1;
        let mut cuts = vec![false; xs.len()]; let mut acc = vec![false; xs.len()];
        let mut col = [0u8; 10];
        let mut it = 0;
        loop {
            let ecut: Vec<bool> = (0..es.len()).map(|e| xs.iter().enumerate().any(|(k, x)| cuts[k] && (x.e == e || x.f == e))).collect();
            // 连通分量颜色
            let mut par: [usize; 10] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9];
            fn find(p: &mut [usize; 10], mut i: usize) -> usize { while p[i] != i { i = p[i]; } i }
            for (k, e) in es.iter().enumerate() { if ecut[k] { continue; } if let End::Item(j) = e.v { if self.lv.items[j].0 == Item::Connector { let (a, b) = (find(&mut par, e.u), find(&mut par, j)); par[a] = b; } } }
            let mut cc = [0u8; 10];
            for (k, e) in es.iter().enumerate() { if ecut[k] { continue; } let c = self.src(s, e.v); if c != 0 { let r = find(&mut par, e.u); cc[r] |= c; } }
            for i in 0..self.wi { let r = find(&mut par, i); col[i] = cc[r]; }
            if it >= 32 || xs.is_empty() { break; }
            let reach = |e: usize, t: (i64, i64), k: usize| -> [u8; 2] {
                let ca = match es[e].v { End::Node(n) if self.lv.nodes[n].emitter.is_some() => 0, End::Item(j) if self.lv.items[j].0 == Item::Ember => 0, _ => col[es[e].u] };
                let cb = match es[e].v { End::Item(j) if self.lv.items[j].0 == Item::Connector => col[j], v => self.src(s, v) };
                let (mut ra, mut rb) = (ca, cb);
                for (q, x) in xs.iter().enumerate() { if q == k || !cuts[q] { continue; } let tt = if x.e == e { x.te } else if x.f == e { x.tf } else { continue }; if lt(tt, t) { ra = 0; } if lt(t, tt) { rb = 0; } }
                [ra, rb] };
            let new: Vec<bool> = xs.iter().enumerate().map(|(k, x)| { let a = reach(x.e, x.te, k); let b = reach(x.f, x.tf, k); a.iter().any(|&p| p != 0 && b.iter().any(|&q| q != 0 && q != p)) }).collect();
            if new == cuts { break; }
            it += 1;
            if it >= 24 { for k in 0..new.len() { acc[k] |= new[k]; } }
            cuts = if it >= 32 { acc.clone() } else { new };
        }
        let mut lit = 0u32;
        for (k, e) in es.iter().enumerate() { if let End::Node(n) = e.v { if self.lv.nodes[n].emitter.is_none() {
            let cut = xs.iter().enumerate().any(|(q, x)| cuts[q] && (x.e == k || x.f == k));
            if !cut && col[e.u] == self.lv.nodes[n].color { lit |= 1 << n; } } } }
        (lit, col)
    }
    /// 连接器 i 是否至少能碰到一处光（粗略上界，用于剪枝）
    pub fn light_any(&self, s: &St, i: usize) -> u8 { let (_, col) = self.light_col(s); let mut a = col[i]; for (k, n) in self.lv.nodes.iter().enumerate() { if n.emitter.is_some() && s.lf[i] >> k & 1 == 1 { a |= n.color; } } for j in 0..self.wi { if s.li[i] >> j & 1 == 1 { a |= col[j] | s.co[j]; } } a }
    fn src(&self, s: &St, v: End) -> u8 { match v { End::Node(n) => match self.lv.nodes[n].emitter { Some(d) if self.on(s, d) => self.lv.nodes[n].color, _ => 0 }, End::Item(j) => if self.lv.items[j].0 == Item::Ember { s.co[j] } else { 0 } } }

    pub fn body_weight(&self, s: &St, b: usize) -> i32 { let mut w = 1 + (s.bh[b] != NO) as i32; for r in 0..self.nb { if s.br[r] as usize == b { w += self.body_weight(s, r); } } w }
    pub fn weight(&self, s: &St, c: usize) -> i32 { let mut w = 0; for i in 0..self.wi { w += (s.il[i] as usize == c) as i32; } for b in 0..self.nb { if s.bc[b] as usize == c { w += self.body_weight(s, b); } } w }
    fn wsum(&self, s: &St, cs: &[usize]) -> i32 { cs.iter().map(|&c| self.weight(s, c)).sum() }
    pub fn frozen(&self, s: &St) -> bool { self.has_chronos && self.lv.plates.iter().any(|p| p.chronos && self.wsum(s, &p.cells) >= p.need) }

    fn eval(&self, e: &Expr, sg: u64) -> bool { match e { Expr::True => true, Expr::Sig(i) => sg >> i & 1 == 1, Expr::Not(a) => !self.eval(a, sg), Expr::And(a, b) => self.eval(a, sg) && self.eval(b, sg), Expr::Or(a, b) => self.eval(a, sg) || self.eval(b, sg) } }

    pub fn stage_ok(&self, s: &St, e: &Expr) -> bool { self.eval(e, self.signals(s, s.tilt, self.light(s))) }
    fn signals(&self, s: &St, tilt: u16, lit: u32) -> u64 { let mut sg = 0u64; for (i, g) in self.lv.sigs.iter().enumerate() { let v = match g { Sig::Plate(p) => self.wsum(s, &self.lv.plates[*p].cells) >= self.lv.plates[*p].need, Sig::Recv(n) => lit >> n & 1 == 1, Sig::Scale(k, w) => (tilt >> (2 * k) & 3) as u8 == *w, Sig::Items(ch, n) => (0..self.wi).filter(|&k| self.placed(s, k) && self.lv.cells[s.il[k] as usize].ch == *ch).count() as i32 >= *n }; if v { sg |= 1 << i; } } sg }
    /// 结算到稳定。返回 false 表示出现振荡
    pub fn settle(&self, s: &mut St) -> bool {
        let mut ok = true;
        for _ in 0..12 {
            if !self.frozen(s) {
                let mut stable = false; let mut pd = s.dev;
                for _ in 0..32 {
                    let lit = if self.has_light { self.light(s) } else { 0 };
                    let mut tilt = 0u16;
                    for (k, sc) in self.lv.scales.iter().enumerate() { let l = self.wsum(s, &sc.cells[0]); let r = self.wsum(s, &sc.cells[1]); tilt |= (if l > r { 1 } else if r > l { 2 } else { 0 }) << (2 * k); }
                    let sg = self.signals(s, tilt, lit);
                    let mut dev = 0u32;
                    for (d, dv) in self.lv.devs.iter().enumerate() {
                        let mut v = self.eval(&dv.expr, sg);
                        for i in 0..self.wi { if self.lv.items[i].0 == Item::Jammer && self.placed(s, i) && s.ja[i] as usize == d && self.dev_los(s, s.il[i] as usize, self.item_z(s, i), d) {
                            v = dv.kind == DevKind::Gate; } }
                        if v { dev |= 1 << d; }
                    }
                    if dev == s.dev && tilt == s.tilt { stable = true; break; }
                    pd = s.dev; s.dev = dev; s.tilt = tilt;
                }
                // 自相矛盾的机关（开了就关、关了就开）一律断电
                if !stable { ok = false; s.dev &= pd; }
            }
            // 圣火坛给火种上色
            let mut ch = false;
            for i in 0..self.wi { if self.lv.items[i].0 == Item::Ember && self.placed(s, i) { if let Some(d) = self.lv.cells[s.il[i] as usize].fire { if self.on(s, d) && s.co[i] != self.lv.devs[d].color { s.co[i] = self.lv.devs[d].color; ch = true; } } } }
            // 风井发射
            for (d, dv) in self.lv.devs.iter().enumerate() { if dv.kind != DevKind::Vent || !self.on(s, d) { continue; }
                for &c in &dv.cells {
                    for b in 0..self.nb { if s.bc[b] as usize == c { s.bc[b] = dv.to as u8; ch = true; } }
                    // 先箱子后小件
                    for pass in 0..2 { for i in 0..self.wi { let bx = self.lv.items[i].0 == Item::Box; if s.il[i] as usize == c && (pass == 0) == bx {
                        if if bx { self.boxes(s, dv.to) < 2 && self.small_at(s, dv.to).is_none() } else { self.small_at(s, dv.to).is_none() } { s.il[i] = dv.to as u8; ch = true; } } } }
                } }
            if !ch { return ok; }
        }
        ok
    }

    /// 凝视覆盖的格子
    pub fn danger(&self, s: &St) -> Vec<bool> {
        let mut d = vec![false; self.n]; if !self.has_eye { return d; }
        for (k, dv) in self.lv.devs.iter().enumerate() { if dv.kind != DevKind::Eye || !self.on(s, k) { continue; }
            let w = self.lv.w; let (mut x, mut y) = (dv.cells[0] as i32 % w, dv.cells[0] as i32 / w);
            loop { x += dv.dir.0; y += dv.dir.1; if x < 0 || y < 0 || x >= w || y >= self.lv.hgt { break; } let c = (y * w + x) as usize;
                if self.opaque(s, c) || (self.lv.cells[c].kind != Kind::Water && self.lv.cells[c].kind != Kind::Grille && self.surf(s, c) > dv.h) { break; }
                d[c] = true; } }
        d
    }
    pub fn walkable(&self, s: &St, dg: &[bool], c: usize, holding: bool) -> bool { let ce = &self.lv.cells[c]; ce.kind == Kind::Floor && self.gate_ok(s, c) && !(ce.veil && holding) && !dg[c] }
    pub fn step_ok(&self, s: &St, dg: &[bool], a: usize, b: usize, holding: bool) -> bool { self.walkable(s, dg, b, holding) && self.surf(s, b) <= self.surf(s, a) + 1 }
    /// 能否把 kind 放到 t 格（不含高度/邻接判断）
    pub fn place_ok(&self, s: &St, i: usize, t: usize) -> bool {
        let ce = &self.lv.cells[t]; if !(ce.kind == Kind::Floor || ce.kind == Kind::Altar) || ce.veil || ce.nodrop || ce.gate.is_some() { return false; }
        let k = self.lv.items[i].0; if ce.fire.is_some() && k != Item::Ember { return false; }
        if self.small_at(s, t).is_some() { return false; }
        if k == Item::Box { self.boxes(s, t) < 2 && !(0..self.nb).any(|b| s.bc[b] as usize == t) } else { true }
    }
    /// t 格最上面、可以拿起的物品
    pub fn top_item(&self, s: &St, t: usize) -> Option<usize> { self.small_at(s, t).or_else(|| (0..self.wi).find(|&i| s.il[i] as usize == t)) }
    pub fn do_pick(&self, s: &mut St, b: usize, i: usize) { s.il[i] = HELD + b as u8; s.bh[b] = i as u8; s.lf[i] = 0; s.li[i] = 0; s.ja[i] = NO; for j in 0..self.wi { s.li[j] &= !(1 << i); } }
    pub fn do_place(&self, s: &mut St, b: usize, t: usize) -> usize { let i = s.bh[b] as usize; s.il[i] = t as u8; s.bh[b] = NO; i }
    /// 放好之后，连接器 i 当前能看见的目标
    pub fn visible(&self, s: &St, i: usize) -> (u16, u16) {
        let a = s.il[i] as usize; let z = self.item_z(s, i); let (mut f, mut m) = (0, 0);
        for (k, n) in self.lv.nodes.iter().enumerate() { if self.los(s, a, z, n.cell, n.z as i64) { f |= 1 << k; } }
        for j in 0..self.wi { if j != i && self.placed(s, j) && matches!(self.lv.items[j].0, Item::Connector | Item::Ember) && self.los(s, a, z, s.il[j] as usize, self.item_z(s, j)) { m |= 1 << j; } }
        (f, m)
    }
    pub fn jammable(&self, s: &St, i: usize) -> u32 { let a = s.il[i] as usize; let z = self.item_z(s, i); let mut m = 0; for (d, dv) in self.lv.devs.iter().enumerate() { if matches!(dv.kind, DevKind::Gate | DevKind::Vent | DevKind::Eye | DevKind::Emitter) && self.dev_los(s, a, z, d) { m |= 1 << d; } } m }
    /// 人数少于终点数时（只用于质量检查）：在场的人全部站上终点即算过关
    pub fn win(&self, s: &St) -> bool { self.lv.goals.iter().filter(|&&g| (0..self.nb).any(|b| s.bc[b] as usize == g)).count() >= self.lv.goals.len().min(self.nb) }
    pub fn height(&self, s: &St, b: usize, root_cell: usize) -> i32 { if s.br[b] != NO { self.height(s, s.br[b] as usize, root_cell) + 2 } else { self.surf(s, root_cell) } }
    pub fn root(&self, s: &St, b: usize) -> usize { let mut b = b; while s.br[b] != NO { b = s.br[b] as usize; } b }
}

//! 广度优先求解。身体位置按“可自由走动的连通区”归并，因此结论对连续空间中的真实走位同样成立。
use crate::core::*;
use crate::level::*;
use std::collections::HashSet;

pub const M: usize = 240;
#[derive(Clone, Debug, PartialEq)]
pub enum Op { Goto(usize, usize), Pick(usize, usize), Place(usize, usize, u16, u16, u8), Mount(usize, usize), Dismount(usize, usize), Swap(usize) }

pub struct World { pub surf: [i8; M], pub dg: Vec<bool>, pub walk: [[bool; M]; 2], pub comp: [[u8; M]; 2], pub rep: [Vec<u8>; 2], done: [bool; 2] }
pub struct Opts { pub links: usize, pub reps: usize, pub full: bool, pub dark: bool, pub jobs: usize }
pub struct Search<'a> { pub c: &'a Core, pub o: Opts, pub allow_mount: bool, pub allow_swap: bool }
pub struct Out { pub st: St, pub ops: Vec<Op>, pub conc: [u8; 3] }

fn bfs_scc(n: usize, adj: &[Vec<usize>], ok: &dyn Fn(usize) -> bool, surf: &[i8; M], comp: &mut [u8; M]) -> usize {
    // 迭代版 Tarjan
    *comp = [NO; M]; let mut idx = [0u16; M]; let mut low = [0u16; M]; let mut onst = [false; M];
    let mut st: Vec<usize> = vec![]; let mut cnt = 1u16; let mut nc = 0usize; let mut call: Vec<(usize, usize)> = vec![];
    for s in 0..n { if !ok(s) || idx[s] != 0 { continue; }
        call.push((s, 0)); idx[s] = cnt; low[s] = cnt; cnt += 1; st.push(s); onst[s] = true;
        while let Some(&(v, i)) = call.last() {
            if i < adj[v].len() { call.last_mut().unwrap().1 += 1; let t = adj[v][i];
                if !ok(t) || surf[t] > surf[v] + 1 { continue; }
                if idx[t] == 0 { idx[t] = cnt; low[t] = cnt; cnt += 1; st.push(t); onst[t] = true; call.push((t, 0)); } else if onst[t] { low[v] = low[v].min(idx[t]); }
            } else { call.pop(); if let Some(&(p, _)) = call.last() { low[p] = low[p].min(low[v]); }
                if low[v] == idx[v] { loop { let u = st.pop().unwrap(); onst[u] = false; comp[u] = nc as u8; if u == v { break; } } nc += 1; } }
        } }
    nc
}

impl<'a> Search<'a> {
    pub fn world(&self, s: &St) -> World {
        let c = self.c; let mut w = World { surf: [0; M], dg: c.danger(s), walk: [[false; M]; 2], comp: [[NO; M]; 2], rep: [vec![], vec![]], done: [false; 2] };
        for i in 0..c.n { w.surf[i] = c.ground(s, i) as i8; }
        for i in 0..c.wi { if c.lv.items[i].0 == Item::Box && c.placed(s, i) { w.surf[s.il[i] as usize] += 1; } }
        for i in 0..c.n { w.walk[0][i] = c.walkable(s, &w.dg, i, false); w.walk[1][i] = w.walk[0][i] && !c.lv.cells[i].veil; }
        w
    }
    fn need(&self, w: &mut World, m: usize) {
        if w.done[m] { return; } w.done[m] = true; let c = self.c; let mut comp = [NO; M];
        let wk = w.walk[m]; let nc = bfs_scc(c.n, &c.adj, &|i| wk[i] && !c.special[i], &w.surf, &mut comp);
        let mut rep = vec![NO; nc];
        for i in 0..c.n { if comp[i] != NO && !c.locsp[i] && c.lv.cells[i].gate.is_none() && rep[comp[i] as usize] == NO { rep[comp[i] as usize] = i as u8; } }
        w.comp[m] = comp; w.rep[m] = rep;
    }
    fn mode(&self, s: &St, b: usize) -> usize { (s.bh[b] != NO) as usize }
    fn pinned(&self, c: usize) -> bool { self.c.special[c] || self.c.locsp[c] }

    fn flood(&self, w: &World, m: usize, st: usize) -> Vec<usize> {
        let c = self.c; let mut seen = [false; M]; let mut q = vec![st]; seen[st] = true; let mut i = 0;
        while i < q.len() { let v = q[i]; i += 1; for &t in &c.adj[v] { if !seen[t] && w.walk[m][t] && !c.special[t] && w.surf[t] <= w.surf[v] + 1 { seen[t] = true; q.push(t); } } }
        q
    }

    /// 把新世界 s2 中每个身体的可能落点展开成状态
    fn finalize(&self, s: &St, w: &World, s2: &St, prec: &[(usize, Vec<usize>)], avoid: &[usize], ops: &dyn Fn(&[(usize, usize)]) -> Vec<Op>, conc: Option<&[u8; 3]>, out: &mut Vec<Out>) {
        let c = self.c;
        let same = s.dev == s2.dev && s.tilt == s2.tilt && (0..c.wi).all(|i| c.lv.items[i].0 != Item::Box || s.il[i] == s2.il[i] || (!c.placed(s, i) && !c.placed(s2, i)));
        let mut w2 = if same { World { surf: w.surf, dg: w.dg.clone(), walk: w.walk, comp: w.comp, rep: w.rep.clone(), done: [true; 2] } } else { self.world(s2) };
        // 每个身体的选项: (记录位置, 具体格, 行动前应站的格)
        let mut opt: Vec<Vec<(u8, usize)>> = vec![vec![]; c.nb]; let mut flown = [false; 3]; // 被风带走的人不需要自己走过去
        for b in 0..c.nb {
            if s2.br[b] != NO { opt[b].push((NO, M)); continue; }
            let m2 = self.mode(s2, b);
            let p = prec.iter().find(|p| p.0 == b); let old = s.bc[b] as usize; let now = s2.bc[b] as usize;
            let moved_to: Option<Vec<usize>> = if p.is_some() && s2.bc[b] == s.bc[b] || p.is_some() && p.unwrap().1.contains(&now) { Some(p.unwrap().1.clone()) } else if s2.bc[b] != s.bc[b] { flown[b] = p.is_none(); Some(vec![now]) } else { None };
            if let Some(rs) = moved_to {
                for r in rs { if !w2.walk[m2][r] && !(c.special[r] && !w2.dg[r] && c.gate_ok(s2, r)) { continue; }
                    if c.special[r] { opt[b].push((r as u8, r)); continue; }
                    self.need(&mut w2, m2); let k = w2.comp[m2][r]; if k == NO { continue; }
                    let rp = w2.rep[m2][k as usize]; if rp == NO && !c.locsp[r] { for x in 0..c.n { if w2.comp[m2][x] == k && c.locsp[x] && !opt[b].iter().any(|o| o.0 == x as u8) { opt[b].push((x as u8, x)); } } continue; }
                    let pos = if rp != NO { rp } else { r as u8 };
                    if !opt[b].iter().any(|o| o.0 == pos) { opt[b].push((pos, r)); } }
            } else if self.pinned(old) { if w2.dg[old] || !w2.walk[m2][old] { return; } opt[b].push((old as u8, old));
            } else {
                let m1 = self.mode(s, b); let oc = w.comp[m1][old]; self.need(&mut w2, m2);
                let cur = conc.map(|c| c[b] as usize);
                let order: Vec<usize> = cur.into_iter().chain(0..c.n).collect();
                for x in order { if w.comp[m1][x] != oc || avoid.contains(&x) || c.lv.cells[x].gate.is_some() { continue; } let k = w2.comp[m2][x]; if k == NO { continue; }
                    let rp = w2.rep[m2][k as usize]; let rp = if rp == NO { if !c.locsp[x] { continue; } x as u8 } else { rp }; if !opt[b].iter().any(|o| o.0 == rp) { opt[b].push((rp, x)); } }
            }
            if opt[b].is_empty() { return; }
        }
        let mut ix = vec![0usize; c.nb];
        loop {
            let mut st = s2.clone(); let mut cc = [NO; 3]; let mut pre = vec![];
            for b in 0..c.nb { let o = opt[b][ix[b]]; st.bc[b] = o.0; if o.1 != M { cc[b] = o.1 as u8; } if conc.is_some() && o.1 != M && !flown[b] { pre.push((b, o.1)); } }
            let op = if conc.is_some() { ops(&pre) } else { vec![] };
            out.push(Out { st, ops: op, conc: cc });
            let mut k = 0; while k < c.nb { ix[k] += 1; if ix[k] < opt[k].len() { break; } ix[k] = 0; k += 1; } if k == c.nb { break; }
        }
    }

    pub fn succ(&self, s: &St, conc: Option<&[u8; 3]>, out: &mut Vec<Out>) {
        let c = self.c; let mut w = self.world(s); self.need(&mut w, 0); self.need(&mut w, 1); let w = &w;
        for b in 0..c.nb {
            let ridden = (0..c.nb).any(|r| s.br[r] as usize == b); let m = self.mode(s, b);
            let rider = s.br[b] != NO; let rc = c.root(s, b);
            // 站位集合 V（骑乘者用载具根部的可能位置）
            let base = s.bc[rc] as usize; let bm = self.mode(s, rc);
            let v: Vec<usize> = if c.special[base] { vec![base] } else if rider { if self.pinned(base) { vec![base] } else { let k = w.comp[bm][base]; (0..c.n).filter(|&i| w.comp[bm][i] == k).collect() } } else { self.flood(w, bm, base) };
            let hgt = |r: usize| -> i32 { if rider { c.height(s, b, r) } else { w.surf[r] as i32 } };
            // 前置：除 b 外的人就位，然后 b（或载具）就位
            let mk = |act: Vec<Op>| -> Box<dyn Fn(&[(usize, usize)]) -> Vec<Op>> { Box::new(move |pre: &[(usize, usize)]| -> Vec<Op> { let mut v: Vec<Op> = pre.iter().filter(|p| p.0 != rc).map(|p| Op::Goto(p.0, p.1)).collect(); for p in pre { if p.0 == rc { v.push(Op::Goto(p.0, p.1)); } } v.extend(act.clone()); v }) };
            // —— 移动 ——
            if !rider {
                let from_sp = c.special[base];
                if from_sp {
                    let mut gen = vec![];
                    for &t in &c.adj[base] { if w.walk[m][t] && w.surf[t] <= w.surf[base] + 1 { if c.special[t] { self.mv(s, w, b, t, vec![t], conc, out); } else { gen.push(t); } } }
                    if !gen.is_empty() { self.mv(s, w, b, gen[0], gen, conc, out); }
                } else {
                    let mut seen = [false; M]; let mut comps: Vec<u8> = vec![]; if !self.pinned(base) { comps.push(w.comp[m][base]); }
                    for &r in &v {
                        if c.locsp[r] && r != base { let mut st = s.clone(); st.bc[b] = r as u8; self.push_simple(st, b, r, conc, out); }
                        let k = w.comp[m][r]; if !comps.contains(&k) { comps.push(k); let rp = w.rep[m][k as usize]; if rp != NO { let mut st = s.clone(); st.bc[b] = rp; self.push_simple(st, b, rp as usize, conc, out); } }
                        for &t in &c.adj[r] { if c.special[t] && !seen[t] && w.walk[m][t] && w.surf[t] <= w.surf[r] + 1 { seen[t] = true; self.mv(s, w, b, t, vec![t], conc, out); } }
                    }
                }
            }
            // —— 拾取 ——
            if s.bh[b] == NO {
                let mut done = [false; M];
                for i in 0..c.wi { if !c.placed(s, i) { continue; } let t = s.il[i] as usize; if done[t] { continue; } done[t] = true;
                    let i = c.top_item(s, t).unwrap(); let bx = c.lv.items[i].0 == Item::Box;
                    if bx && (0..c.nb).any(|o| s.bc[o] as usize == t && self.pinned(t)) { continue; }
                    let z = c.surf(s, t) - bx as i32;
                    let rs: Vec<usize> = v.iter().cloned().filter(|&r| (c.adj[r].contains(&t) || (r == t && !bx && !rider)) && (z - hgt(r)).abs() <= 1 && !(c.lv.cells[r].veil && !rider)).collect();
                    if rs.is_empty() { continue; }
                    let mut s2 = s.clone(); c.do_pick(&mut s2, b, i); c.settle(&mut s2);
                    self.finalize(s, w, &s2, &[(rc, rs)], &[if bx { t } else { M }], &mk(vec![Op::Pick(b, t)]), conc, out);
                }
            } else if !ridden {
                self.places(s, w, b, rc, rider, &v, &hgt, conc, out, &mk);
            }
            // —— 双子座 ——
            if !rider && self.allow_swap { for &p in &v { if let Some(d) = c.lv.cells[p].pad { if !c.on(s, d) { continue; }
                let q = c.lv.devs[d].cells.iter().cloned().find(|&x| x != p).unwrap();
                let full = (0..c.wi).any(|i| s.il[i] as usize == q) || (0..c.nb).any(|o| o != b && s.bc[o] as usize == q); if !full { continue; }
                let mut s2 = s.clone(); s2.bc[b] = p as u8;
                self.swap_cells(&mut s2, p, q); c.settle(&mut s2); let to = s2.bc[b] as usize;
                self.finalize(s, w, &s2, &[(b, vec![to])], &[p, q], &|pre: &[(usize, usize)]| { let mut v: Vec<Op> = pre.iter().filter(|x| x.0 != b && s.bc[x.0] as usize != p && s.bc[x.0] as usize != q).map(|x| Op::Goto(x.0, x.1)).collect(); v.push(Op::Goto(b, p)); v.push(Op::Swap(b)); v }, conc, out);
            } } }
            // —— 登上同伴举起的箱子 ——
            if !rider && !ridden && self.allow_mount { for k in 0..c.nb {
                if k == b || s.bh[k] == NO || c.lv.items[s.bh[k] as usize].0 != Item::Box || (0..c.nb).any(|r| s.br[r] as usize == k) { continue; }
                let rk = c.root(s, k); if rk == b { continue; }
                let kb = s.bc[rk] as usize; let km = self.mode(s, rk);
                let ks: Vec<usize> = if self.pinned(kb) { vec![kb] } else { let q = w.comp[km][kb]; (0..c.n).filter(|&i| w.comp[km][i] == q).collect() };
                let mut pair = None; let mut crs = vec![];
                for &cr in &ks { let top = c.height(s, k, cr) + 2; for &r in &v { if c.adj[r].contains(&cr) && top <= w.surf[r] as i32 + 1 { if pair.is_none() { pair = Some((r, cr)); } if !crs.contains(&cr) { crs.push(cr); } } } }
                if let Some((r, _)) = pair { let mut s2 = s.clone(); s2.br[b] = k as u8; s2.bc[b] = NO; c.settle(&mut s2);
                    let r0 = r; let surf = w.surf; let v2 = v.clone(); let adj = &c.adj; let dh = c.height(s, k, 0) - c.surf(s, 0);
                    self.finalize(s, w, &s2, &[(rk, crs)], &[], &move |pre: &[(usize, usize)]| { let cr = pre.iter().find(|x| x.0 == rk).unwrap().1;
                        let r = v2.iter().cloned().find(|&r| adj[r].contains(&cr) && surf[cr] as i32 + dh + 2 <= surf[r] as i32 + 1).unwrap_or(r0);
                        let mut v: Vec<Op> = pre.iter().map(|x| Op::Goto(x.0, x.1)).collect(); v.push(Op::Goto(b, r)); v.push(Op::Mount(b, k)); v }, conc, out); }
            } }
            // —— 下来 ——
            if rider { let mut gen: Vec<(usize, Vec<usize>)> = vec![];
                for t in 0..c.n { if !w.walk[m][t] { continue; } let crs: Vec<usize> = v.iter().cloned().filter(|&r| c.adj[r].contains(&t) && w.surf[t] as i32 <= hgt(r) + 1).collect(); if crs.is_empty() { continue; }
                    let mut s2 = s.clone(); s2.br[b] = NO; s2.bc[b] = t as u8;
                    if self.pinned(t) { c.settle(&mut s2); let act = Op::Dismount(b, t); self.finalize_pin(s, w, &s2, b, t, rc, crs, act, conc, out); } else { let k = w.comp[m][t]; if !gen.iter().any(|g| w.comp[m][g.0] == k) { gen.push((t, crs)); } } }
                for (t, crs) in gen { let mut s2 = s.clone(); s2.br[b] = NO; s2.bc[b] = t as u8; c.settle(&mut s2);
                    self.finalize(s, w, &s2, &[(b, vec![t]), (rc, crs)], &[], &move |pre: &[(usize, usize)]| { let mut v: Vec<Op> = pre.iter().filter(|x| x.0 != b).map(|x| Op::Goto(x.0, x.1)).collect(); v.push(Op::Dismount(b, t)); v }, conc, out); }
            }
        }
    }
    fn finalize_pin(&self, s: &St, w: &World, s2: &St, b: usize, t: usize, rc: usize, crs: Vec<usize>, act: Op, conc: Option<&[u8; 3]>, out: &mut Vec<Out>) {
        let n0 = out.len();
        self.finalize(s, w, s2, &[(b, vec![t]), (rc, crs)], &[], &|pre: &[(usize, usize)]| { let mut v: Vec<Op> = pre.iter().filter(|x| x.0 != b).map(|x| Op::Goto(x.0, x.1)).collect(); v.push(act.clone()); v }, conc, out);
        if self.c.locsp[t] && !self.c.special[t] { for o in &mut out[n0..] { if s2.bc[b] as usize == t { o.st.bc[b] = t as u8; } } }
    }
    fn push_simple(&self, st: St, b: usize, r: usize, conc: Option<&[u8; 3]>, out: &mut Vec<Out>) {
        let mut cc = [NO; 3]; let mut ops = vec![]; if let Some(k) = conc { cc = *k; cc[b] = r as u8; ops.push(Op::Goto(b, r)); }
        out.push(Out { st, ops, conc: cc });
    }
    /// 走到 t（或离开特殊格，落在 rs 之一）
    fn mv(&self, s: &St, w: &World, b: usize, t: usize, rs: Vec<usize>, conc: Option<&[u8; 3]>, out: &mut Vec<Out>) {
        let mut s2 = s.clone(); s2.bc[b] = t as u8; self.c.settle(&mut s2);
        let landed = s2.bc[b] as usize; let rs = if landed != t { vec![landed] } else { rs };
        self.finalize(s, w, &s2, &[(b, rs)], &[], &|pre: &[(usize, usize)]| { let mut v: Vec<Op> = pre.iter().filter(|x| x.0 != b).map(|x| Op::Goto(x.0, x.1)).collect(); let r = pre.iter().find(|x| x.0 == b).unwrap().1; v.push(Op::Goto(b, if landed != t { t } else { r })); v }, conc, out);
    }
    pub fn swap_cells(&self, s: &mut St, p: usize, q: usize) {
        for i in 0..self.c.wi { if s.il[i] as usize == p { s.il[i] = q as u8 } else if s.il[i] as usize == q { s.il[i] = p as u8 } }
        for o in 0..self.c.nb { if s.bc[o] as usize == p { s.bc[o] = q as u8 } else if s.bc[o] as usize == q { s.bc[o] = p as u8 } }
    }
    fn structural(&self, s: &St, w: &World, t: usize) -> bool {
        let c = self.c; let ce = &c.lv.cells[t]; if self.pinned(t) || ce.kind == Kind::Altar || ce.fire.is_some() { return true; }
        let _ = s; c.adj[t].iter().any(|&n| { let k = &c.lv.cells[n]; (k.kind == Kind::Floor || k.kind == Kind::Altar) && w.surf[n] != w.surf[t] || k.scale.is_some() })
    }
    fn places(&self, s: &St, w: &World, b: usize, rc: usize, rider: bool, v: &[usize], hgt: &dyn Fn(usize) -> i32, conc: Option<&[u8; 3]>, out: &mut Vec<Out>, mk: &dyn Fn(Vec<Op>) -> Box<dyn Fn(&[(usize, usize)]) -> Vec<Op>>) where {
        let c = self.c; let i = s.bh[b] as usize; let kind = c.lv.items[i].0; let bx = kind == Item::Box;
        let mut inv = [false; M]; for &r in v { inv[r] = true; }
        let mut classes: Vec<((u16, u16, u32, u8, i8), usize)> = vec![]; let mut stored: Vec<u8> = vec![];
        for t in 0..c.n {
            if !c.place_ok(s, i, t) { continue; }
            let mut rs: Vec<usize> = c.adj[t].iter().cloned().filter(|&r| inv[r] && w.surf[t] as i32 <= hgt(r) + 1).collect();
            if !bx && !rider && inv[t] { rs.push(t); }
            if rs.is_empty() { continue; }
            let mut s1 = s.clone(); c.do_place(&mut s1, b, t);
            let st = self.structural(s, w, t); let k = w.comp[0][t];
            let store = st || !stored.contains(&k); if store && !st { stored.push(k); }
            let emit = |s1: &St, f: u16, m: u16, j: u8, out: &mut Vec<Out>| { let mut s2 = s1.clone(); s2.lf[i] = f; s2.li[i] = m; for x in 0..c.wi { if m >> x & 1 == 1 { s2.li[x] |= 1 << i; } } s2.ja[i] = j; c.settle(&mut s2);
                self.finalize(s, w, &s2, &[(rc, rs.clone())], &[if bx { t } else { M }], &*mk(vec![Op::Place(b, t, f, m, j)]), conc, out); };
            match kind {
                Item::Box | Item::Ember => {
                    let mut ok = store || self.o.full;
                    if !ok { let ray = c.has_eye && c.lv.devs.iter().any(|d| d.kind == DevKind::Eye && { let e = d.cells[0]; let wd = c.lv.w as usize; e % wd == t % wd || e / wd == t / wd }); if ray { ok = true; } }
                    if !ok && c.has_light { // 高度会影响光路：按可见集归类
                        let z = 2 * w.surf[t] as i64 + if bx { 5 } else { 3 }; let mut f = 0u16; for (q, n) in c.lv.nodes.iter().enumerate() { if c.los(s, t, z, n.cell, n.z as i64) { f |= 1 << q; } }
                        let key = (f, 0, 0, k, w.surf[t]); let n = classes.iter().filter(|x| x.0 == key).count(); if n < self.o.reps { classes.push((key, t)); ok = true; } }
                    if ok { emit(&s1, 0, 0, NO, out); }
                }
                Item::Jammer => {
                    let mask = c.jammable(&s1, i); let key = (0, 0, mask, k, 0); let n = classes.iter().filter(|x| x.0 == key).count(); let fresh = n < self.o.reps; if fresh { classes.push((key, t)); }
                    if store || self.o.full { emit(&s1, 0, 0, NO, out); }
                    if fresh || st || self.o.full { for d in 0..c.lv.devs.len() { if mask >> d & 1 == 1 { emit(&s1, 0, 0, d as u8, out); } } }
                }
                Item::Connector => {
                    let (f, m) = c.visible(&s1, i); let key = (f, m, 0, k, w.surf[t]); let n = classes.iter().filter(|x| x.0 == key).count(); let fresh = n < self.o.reps; if fresh { classes.push((key, t)); }
                    if store || self.o.full { emit(&s1, 0, 0, NO, out); }
                    if fresh || st || self.o.full {
                        let tg: Vec<(u16, u16)> = (0..16).filter(|q| f >> q & 1 == 1).map(|q| (1 << q, 0)).chain((0..16).filter(|q| m >> q & 1 == 1).map(|q| (0, 1 << q))).collect();
                        if !self.o.dark { let mut s2 = s1.clone(); s2.lf[i] = f; s2.li[i] = m; for x in 0..c.wi { if m >> x & 1 == 1 { s2.li[x] |= 1 << i; } } if c.light_any(&s2, i) == 0 { continue; } }
                        for sub in 1u32..1 << tg.len() { if sub.count_ones() as usize > self.o.links { continue; } let (mut a, mut b2) = (0, 0); for (q, x) in tg.iter().enumerate() { if sub >> q & 1 == 1 { a |= x.0; b2 |= x.1; } } if !self.o.dark { let mut s2 = s1.clone(); s2.lf[i] = a; s2.li[i] = b2; for x in 0..c.wi { if b2 >> x & 1 == 1 { s2.li[x] |= 1 << i; } } let k = c.light_col(&s2).1[i]; if k == 0 || (k == 3 && !c.has_violet) { continue; }
                            if c.lv.nodes.iter().enumerate().any(|(q, n)| a >> q & 1 == 1 && n.emitter.is_none() && n.color != k && n.color != 3) { continue; } } emit(&s1, a, b2, NO, out); }
                    }
                }
            }
        }
    }

    pub fn canon(&self, s: &St) -> St {
        let c = self.c; let mut t = s.clone(); let nb = c.nb;
        let hk = |b: usize| -> (u8, u8) { if s.bh[b] == NO { (0, 0) } else { let i = s.bh[b] as usize; (1 + c.lv.items[i].0 as u8, s.co[i]) } };
        let depth = |b: usize| -> (u8, u8, u8) { let mut d = 0; let mut x = b; while s.br[x] != NO { x = s.br[x] as usize; d += 1; } (d, s.bc[x], hk(x).0) };
        let mut ord: Vec<usize> = (0..nb).collect(); ord.sort_by_key(|&b| (depth(b), hk(b)));
        let mut inv = [NO; 3]; for (n, &o) in ord.iter().enumerate() { inv[o] = n as u8; }
        for (n, &o) in ord.iter().enumerate() { t.bc[n] = s.bc[o]; t.bh[n] = s.bh[o]; t.br[n] = if s.br[o] == NO { NO } else { inv[s.br[o] as usize] }; }
        let mut il = s.il; for i in 0..c.wi { if il[i] >= HELD && il[i] != NO { il[i] = HELD + inv[(il[i] - HELD) as usize]; } }
        let mut io: Vec<usize> = (0..c.wi).collect(); io.sort_by_key(|&i| (c.lv.items[i].0 as u8, il[i], s.lf[i], s.ja[i], s.co[i]));
        // 物品种类在编号上可能交错：把同类的槽位按顺序填回
        let mut slots: Vec<usize> = (0..c.wi).collect(); slots.sort_by_key(|&i| (c.lv.items[i].0 as u8, i));
        let mut map = [0usize; 10]; for k in 0..c.wi { map[io[k]] = slots[k]; }
        for i in 0..c.wi { let n = map[i]; t.il[n] = il[i]; t.lf[n] = s.lf[i]; t.ja[n] = s.ja[i]; t.co[n] = s.co[i]; let mut m = 0; for j in 0..c.wi { if s.li[i] >> j & 1 == 1 { m |= 1 << map[j]; } } t.li[n] = m; }
        for b in 0..nb { if t.bh[b] != NO { t.bh[b] = map[t.bh[b] as usize] as u8; } }
        t
    }
}

pub fn hash(s: &St) -> u128 {
    let mut a = 0xcbf29ce484222325u64; let mut b = 0x9e3779b97f4a7c15u64;
    let mut f = |v: u64| { a = (a ^ v).wrapping_mul(0x100000001b3 | 1 << 45); a ^= a >> 29; b = (b.rotate_left(23) ^ v).wrapping_mul(0xff51afd7ed558ccd); b ^= b >> 31; };
    for i in 0..3 { f(s.bc[i] as u64 | (s.bh[i] as u64) << 8 | (s.br[i] as u64) << 16); }
    for i in 0..10 { f(s.il[i] as u64 | (s.ja[i] as u64) << 8 | (s.co[i] as u64) << 16 | (s.lf[i] as u64) << 24 | (s.li[i] as u64) << 40); }
    f(s.dev as u64 | (s.tilt as u64) << 32);
    (a as u128) << 64 | b as u128
}

pub struct Res { pub path: Option<Vec<St>>, pub states: usize, pub complete: bool }
pub fn solve(se: &Search, cap: usize) -> Res {
    // 分段求解：大关卡先求到中间目标，再接着求（只保证找到解，不保证最短）
    let mut path = vec![se.canon(&se_init(se))]; let mut total = 0;
    for k in 0..=se.c.lv.stages.len() { let goal = se.c.lv.stages.get(k); let r = bfs(se, path.last().unwrap().clone(), goal, cap); total += r.states;
        match r.path { Some(p) => path.extend(p.into_iter().skip(1)), None => return Res { path: None, states: total, complete: r.complete && k == 0 && goal.is_none() } } }
    Res { path: Some(path), states: total, complete: false }
}
fn bfs(se: &Search, init: St, goal: Option<&Expr>, cap: usize) -> Res {
    let done = |s: &St| match goal { Some(e) => se.c.stage_ok(s, e), None => se.c.win(s) }; let mut seen: HashSet<u128> = HashSet::new(); seen.insert(hash(&init));
    let mut sts = vec![init.clone()]; let mut par: Vec<u32> = vec![u32::MAX]; let mut i = 0;
    if done(&init) { return Res { path: Some(vec![init]), states: 1, complete: true }; }
    while i < sts.len() {
        if sts.len() > cap { return Res { path: None, states: sts.len(), complete: false }; }
        let hi = sts.len().min(i + 4096); let jobs = if hi - i < 64 { 1 } else { se.o.jobs };
        let work = |a: usize, b: usize, sts: &Vec<St>, seen: &HashSet<u128>| -> Vec<(u32, u128, St)> { let mut r = vec![]; let mut out = vec![]; let mut loc: HashSet<u128> = HashSet::new();
            for q in a..b { out.clear(); se.succ(&sts[q], None, &mut out); for o in &out { let k = se.canon(&o.st); let h = hash(&k); if !seen.contains(&h) && loc.insert(h) { r.push((q as u32, h, k)); } } } r };
        let parts: Vec<Vec<(u32, u128, St)>> = if jobs <= 1 { vec![work(i, hi, &sts, &seen)] } else { let step = (hi - i + jobs * 4 - 1) / (jobs * 4); let next = std::sync::atomic::AtomicUsize::new(0); let res = std::sync::Mutex::new(vec![]);
            std::thread::scope(|sc| { for _ in 0..jobs { sc.spawn(|| loop { let k = next.fetch_add(1, std::sync::atomic::Ordering::SeqCst); let a = i + k * step; if a >= hi { break; } let r = work(a, (a + step).min(hi), &sts, &seen); res.lock().unwrap().push((k, r)); }); } });
            let mut v = res.into_inner().unwrap(); v.sort_by_key(|x| x.0); v.into_iter().map(|x| x.1).collect() };
        for (q, h, k) in parts.into_iter().flatten() { if seen.insert(h) { let w = done(&k); sts.push(k); par.push(q);
            if w { let mut p = vec![]; let mut j = sts.len() - 1; loop { p.push(sts[j].clone()); if par[j] == u32::MAX { break; } j = par[j] as usize; } p.reverse(); return Res { path: Some(p), states: sts.len(), complete: false }; } } }
        i = hi;
    }
    Res { path: None, states: sts.len(), complete: true }
}
/// 初始状态：出生点归并到所在连通区
pub fn se_init(se: &Search) -> St {
    let mut s = se.c.init(); let mut w = se.world(&s); se.need(&mut w, 0);
    for b in 0..se.c.nb { let p = s.bc[b] as usize; if !se.pinned(p) { let k = w.comp[0][p]; let r = w.rep[0][k as usize]; if r != NO { s.bc[b] = r; } } }
    s
}
/// 把规范化路径还原成带具体人物编号和坐标的操作脚本
pub fn script(se: &Search, path: &[St]) -> Vec<(Vec<Op>, St)> {
    let mut cur = se_init(se); let mut conc = [NO; 3]; for b in 0..se.c.nb { conc[b] = se.c.lv.spawns[b] as u8; }
    let mut res = vec![];
    for k in 1..path.len() { let mut out = vec![]; se.succ(&cur, Some(&conc), &mut out);
        let want = hash(&path[k]); let o = out.into_iter().find(|o| hash(&se.canon(&o.st)) == want).expect("replay mismatch");
        let mut ops = vec![]; let mut at = conc; for op in o.ops { if let Op::Goto(b, c) = op { if at[b] as usize == c { continue; } at[b] = c as u8; } ops.push(op); }
        cur = o.st.clone(); conc = o.conc; res.push((ops, o.st)); }
    res
}

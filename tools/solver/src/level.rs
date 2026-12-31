//! 关卡文件解析。格式说明见 docs/关卡格式.md
use std::collections::HashMap;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Kind { Wall, Floor, Altar, Grille, Water, Block }

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum DevKind { Gate, Door, Emitter, Fire, Pad, Vent, Eye }

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Item { Box, Jammer, Connector, Ember }

pub const RED: u8 = 1;
pub const BLUE: u8 = 2;

#[derive(Clone, Debug)]
pub enum Expr { True, Sig(usize), Not(Box<Expr>), And(Box<Expr>, Box<Expr>), Or(Box<Expr>, Box<Expr>) }

#[derive(Clone, Copy, Debug)]
pub enum Sig { Plate(usize), Recv(usize), Scale(usize, u8), Items(char, i32) }

#[derive(Clone, Debug)]
pub struct Cell {
    pub kind: Kind, pub h: i32, pub veil: bool,
    pub gate: Option<usize>, pub plate: Option<usize>, pub pad: Option<usize>,
    pub vent: Option<usize>, pub scale: Option<(usize, u8)>, pub fire: Option<usize>,
    pub goal: bool, pub nodrop: bool, pub node: Option<usize>, pub ch: char,
}
#[derive(Clone, Debug)]
pub struct Dev { pub name: String, pub kind: DevKind, pub expr: Expr, pub cells: Vec<usize>, pub color: u8, pub dir: (i32, i32), pub h: i32, pub to: usize }
#[derive(Clone, Debug)]
pub struct Plate { pub name: String, pub need: i32, pub cells: Vec<usize>, pub chronos: bool }
#[derive(Clone, Debug)]
pub struct Node { pub name: String, pub cell: usize, pub z: i32, pub color: u8, pub emitter: Option<usize> }
#[derive(Clone, Debug)]
pub struct Scale { pub name: String, pub lo: i32, pub hi: i32, pub cells: [Vec<usize>; 2] }

#[derive(Clone, Debug, Default)]
pub struct Level {
    pub id: String, pub name: String, pub w: i32, pub hgt: i32,
    pub cells: Vec<Cell>, pub devs: Vec<Dev>, pub plates: Vec<Plate>, pub nodes: Vec<Node>, pub scales: Vec<Scale>,
    pub items: Vec<(Item, usize, u8)>, pub links: Vec<(usize, Vec<char>)>, pub spawns: Vec<usize>, pub goals: Vec<usize>, pub sigs: Vec<Sig>,
    pub opts: HashMap<String, String>, pub stages: Vec<Expr>,
}

fn color(s: &str) -> u8 { match s { "red" => 1, "blue" => 2, "violet" => 3, "none" => 0, _ => panic!("bad color {s}") } }

struct ExprParser<'a> { s: Vec<char>, i: usize, names: &'a HashMap<String, usize> }
impl<'a> ExprParser<'a> {
    fn or(&mut self) -> Expr { let mut a = self.and(); while self.i < self.s.len() && self.s[self.i] == '|' { self.i += 1; let b = self.and(); a = Expr::Or(Box::new(a), Box::new(b)); } a }
    fn and(&mut self) -> Expr { let mut a = self.un(); while self.i < self.s.len() && self.s[self.i] == '&' { self.i += 1; let b = self.un(); a = Expr::And(Box::new(a), Box::new(b)); } a }
    fn un(&mut self) -> Expr {
        match self.s[self.i] {
            '!' => { self.i += 1; Expr::Not(Box::new(self.un())) }
            '(' => { self.i += 1; let e = self.or(); assert_eq!(self.s[self.i], ')'); self.i += 1; e }
            _ => { let st = self.i; while self.i < self.s.len() && (self.s[self.i].is_alphanumeric() || self.s[self.i] == '.' || self.s[self.i] == '_') { self.i += 1; }
                let n: String = self.s[st..self.i].iter().collect(); if n == "off" { return Expr::Not(Box::new(Expr::True)); }
                Expr::Sig(*self.names.get(&n).unwrap_or_else(|| panic!("unknown signal {n}"))) }
        }
    }
}

pub fn parse(txt: &str) -> Level {
    let mut lv = Level::default();
    let mut rows: Vec<Vec<char>> = vec![];
    let mut legend: HashMap<char, String> = HashMap::new();
    let mut inmap = false;
    for line in txt.lines() {
        if inmap { if line.trim() == "end" { inmap = false; } else { rows.push(line.trim_end().chars().collect()); } continue; }
        let l = line.trim();
        if l.is_empty() || l.starts_with("//") { continue; }
        if l == "map" { inmap = true; continue; }
        let cs: Vec<char> = l.chars().collect();
        if cs.len() > 3 && cs[1] == ' ' && cs[2] == '=' && cs[3] == ' ' { legend.insert(cs[0], cs[4..].iter().collect()); continue; }
        let (k, v) = l.split_once(' ').unwrap_or((l, ""));
        match k { "id" => lv.id = v.trim().into(), "name" => lv.name = v.trim().into(), _ => { lv.opts.insert(k.into(), v.trim().into()); } }
    }
    let w = rows.iter().map(|r| r.len()).max().unwrap();
    let h = rows.len();
    assert!(w * h <= 240, "{}: map too large {}x{}", lv.id, w, h);
    lv.w = w as i32; lv.hgt = h as i32;
    let at = |x: usize, y: usize| -> char { *rows[y].get(x).unwrap_or(&' ') };
    let mut firstof: HashMap<char, usize> = HashMap::new();
    for y in 0..h { for x in 0..w { firstof.entry(at(x, y)).or_insert(y * w + x); } }
    let mut dev_expr: Vec<Option<String>> = vec![];
    let mut dev_to: Vec<Option<char>> = vec![];
    for y in 0..h { for x in 0..w {
        let ch = at(x, y); let ci = y * w + x;
        let mut c = Cell { kind: Kind::Floor, h: 0, veil: false, gate: None, plate: None, pad: None, vent: None, scale: None, fire: None, goal: false, nodrop: false, node: None, ch };
        let spec: String = if let Some(s) = legend.get(&ch) { s.clone() } else { match ch {
            '#' | ' ' => "wall".into(), '.' => "h 0".into(), '1'..='9' => format!("h {ch}"), '~' => "water".into(), '=' => "grille".into(),
            'S' => "spawn".into(), 'G' => "goal".into(), '+' => "altar".into(), 'v' => "veil".into(), _ => panic!("{}: unknown char '{ch}'", lv.id) } };
        // h 先处理
        for cl in spec.split(',') { let t: Vec<&str> = cl.split_whitespace().collect(); if t[0] == "h" { c.h = t[1].parse().unwrap(); } }
        for cl in spec.split(',') {
            let t: Vec<&str> = cl.split_whitespace().collect();
            let opt = |k: &str| -> Option<String> { t.iter().position(|a| *a == k).map(|i| t[i + 1].to_string()) };
            let mut dev = |lv: &mut Level, kind: DevKind, name: &str| -> usize {
                if let Some(i) = lv.devs.iter().position(|d| d.name == name) { assert!(lv.devs[i].kind == kind, "{}: 装置重名 {name}", lv.id); lv.devs[i].cells.push(ci); return i; }
                lv.devs.push(Dev { name: name.into(), kind, expr: Expr::True, cells: vec![ci], color: 0, dir: (0, 0), h: 0, to: 0 });
                dev_expr.push(opt("on")); dev_to.push(None); lv.devs.len() - 1 };
            match t[0] {
                "h" => {}
                "wall" => c.kind = Kind::Wall,
                "grille" => c.kind = Kind::Grille,
                "water" => c.kind = Kind::Water,
                "block" => c.kind = Kind::Block,
                "altar" => c.kind = Kind::Altar,
                "veil" => c.veil = true,
                "nodrop" => c.nodrop = true,
                "goal" => { c.goal = true; lv.goals.push(ci); }
                "spawn" => lv.spawns.push(ci),
                "plate" | "chronos" => {
                    let i = if let Some(i) = lv.plates.iter().position(|p| p.name == t[1]) { lv.plates[i].cells.push(ci); i } else {
                        lv.plates.push(Plate { name: t[1].into(), need: opt("need").map(|s| s.parse().unwrap()).unwrap_or(1), cells: vec![ci], chronos: t[0] == "chronos" }); lv.plates.len() - 1 };
                    c.plate = Some(i);
                }
                "gate" => { c.gate = Some(dev(&mut lv, DevKind::Gate, t[1])); }
                "door" => { c.gate = Some(dev(&mut lv, DevKind::Door, t[1])); }
                "item" => { let k = match t[1] { "box" => Item::Box, "jammer" => Item::Jammer, "connector" => Item::Connector, "ember" => Item::Ember, _ => panic!("item {}", t[1]) };
                    let col = if t.len() > 2 && t[2] != "to" { color(t[2]) } else { 0 }; if let Some(s) = opt("to") { let n = lv.items.len(); lv.links.push((n, s.chars().collect())); } lv.items.push((k, ci, col)); }
                "emitter" => { c.kind = Kind::Wall; let d = dev(&mut lv, DevKind::Emitter, t[1]); lv.devs[d].color = color(t[2]);
                    let z: i32 = opt("z").map(|s| s.parse().unwrap()).unwrap_or(0); c.node = Some(lv.nodes.len());
                    lv.nodes.push(Node { name: t[1].into(), cell: ci, z: 2 * z + 3, color: color(t[2]), emitter: Some(d) }); }
                "receiver" => { c.kind = Kind::Wall; let z: i32 = opt("z").map(|s| s.parse().unwrap()).unwrap_or(0); c.node = Some(lv.nodes.len());
                    lv.nodes.push(Node { name: t[1].into(), cell: ci, z: 2 * z + 3, color: color(t[2]), emitter: None }); }
                "fire" => { c.kind = Kind::Altar; let d = dev(&mut lv, DevKind::Fire, t[1]); lv.devs[d].color = color(t[2]); c.fire = Some(d); }
                "pad" => { c.pad = Some(dev(&mut lv, DevKind::Pad, t[1])); }
                "vent" => { let d = dev(&mut lv, DevKind::Vent, t[1]); c.vent = Some(d); dev_to[d] = Some(opt("to").unwrap().chars().next().unwrap()); }
                "eye" => { c.kind = Kind::Wall; let d = dev(&mut lv, DevKind::Eye, t[1]); lv.devs[d].dir = match t[2] { "E" => (1, 0), "W" => (-1, 0), "N" => (0, -1), "S" => (0, 1), _ => panic!("dir") };
                    lv.devs[d].h = opt("z").map(|s| s.parse().unwrap()).unwrap_or(0); }
                "scale" => { let side = if t[2] == "L" { 0u8 } else { 1u8 };
                    let i = if let Some(i) = lv.scales.iter().position(|p| p.name == t[1]) { i } else {
                        lv.scales.push(Scale { name: t[1].into(), lo: t[3].parse().unwrap(), hi: t[4].parse().unwrap(), cells: [vec![], vec![]] }); lv.scales.len() - 1 };
                    assert!((lv.scales[i].hi - lv.scales[i].lo) % 2 == 0);
                    lv.scales[i].cells[side as usize].push(ci); c.scale = Some((i, side)); }
                o => panic!("{}: unknown clause {o}", lv.id),
            }
        }
        lv.cells.push(c);
    } }
    let mut names: HashMap<String, usize> = HashMap::new();
    for (i, p) in lv.plates.iter().enumerate() { names.insert(p.name.clone(), lv.sigs.len()); lv.sigs.push(Sig::Plate(i)); }
    for (i, n) in lv.nodes.iter().enumerate() { if n.emitter.is_none() { names.insert(n.name.clone(), lv.sigs.len()); lv.sigs.push(Sig::Recv(i)); } }
    for (i, s) in lv.scales.iter().enumerate() { for (k, suf) in ["E", "L", "R"].iter().enumerate() { names.insert(format!("{}.{}", s.name, suf), lv.sigs.len()); lv.sigs.push(Sig::Scale(i, k as u8)); } }
    for (i, e) in dev_expr.iter().enumerate() { if let Some(s) = e { let mut p = ExprParser { s: s.chars().collect(), i: 0, names: &names }; lv.devs[i].expr = p.or(); assert_eq!(p.i, p.s.len(), "bad expr {s}"); } }
    if let Some(st) = lv.opts.get("stages").cloned() { for w in st.split(|c: char| !(c.is_alphanumeric() || c == '_' || c == '.')) { if w.starts_with("i_") && !names.contains_key(w) { let v: Vec<char> = w.chars().collect(); names.insert(w.into(), lv.sigs.len()); lv.sigs.push(Sig::Items(v[2], v[3].to_digit(10).unwrap() as i32)); } }
        for q in st.split(';') { let mut p = ExprParser { s: q.trim().chars().collect(), i: 0, names: &names }; lv.stages.push(p.or()); } }
    for (i, t) in dev_to.iter().enumerate() { if let Some(ch) = t { lv.devs[i].to = *firstof.get(ch).unwrap_or_else(|| panic!("vent target {ch}")); } }
    assert!(lv.spawns.len() == 3, "{}: need 3 spawns, got {}", lv.id, lv.spawns.len());
    assert!(!lv.goals.is_empty(), "{}: no goal", lv.id);
    for d in &lv.devs { if d.kind == DevKind::Pad { assert_eq!(d.cells.len(), 2, "pad {} needs 2 cells", d.name); } }
    assert!(lv.items.len() <= 10 && lv.nodes.len() <= 16 && lv.devs.len() <= 32 && lv.scales.len() <= 8);
    lv
}

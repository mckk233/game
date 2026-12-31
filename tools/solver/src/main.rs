mod core; mod level; mod search;
use crate::core::*; use crate::level::*; use crate::search::*;
use std::fmt::Write as _;

fn xy(c: &Core, i: usize) -> String { format!("{},{}", i % c.wi_w(), i / c.wi_w()) }
impl Core { fn wi_w(&self) -> usize { self.lv.w as usize } }

fn opts(lv: &Level, full: bool) -> Opts { Opts { links: lv.opts.get("links").map_or(3, |s| s.parse().unwrap()), reps: lv.opts.get("reps").map_or(2, |s| s.parse().unwrap()), full, dark: lv.opts.contains_key("dark"), jobs: std::env::var("JOBS").ok().and_then(|s| s.parse().ok()).unwrap_or(4) } }
fn fmt_ops(c: &Core, ops: &[Op], st_before: &St) -> Vec<String> {
    ops.iter().map(|o| match o {
        Op::Goto(b, t) => format!("goto {b} {}", xy(c, *t)), Op::Pick(b, t) => format!("pick {b} {}", xy(c, *t)),
        Op::Place(b, t, f, m, j) => { let mut l: Vec<String> = vec![]; for (k, n) in c.lv.nodes.iter().enumerate() { if f >> k & 1 == 1 { l.push(xy(c, n.cell)); } } for k in 0..c.wi { if m >> k & 1 == 1 { l.push(xy(c, st_before.il[k] as usize)); } }
            format!("place {b} {} links={} jam={}", xy(c, *t), if l.is_empty() { "-".into() } else { l.join(";") }, if *j == NO { "-".into() } else { c.lv.devs[*j as usize].name.clone() }) }
        Op::Mount(b, k) => format!("mount {b} {k}"), Op::Dismount(b, t) => format!("dismount {b} {}", xy(c, *t)), Op::Swap(b) => format!("swap {b}") }).collect()
}
/// 与 GDScript 端比对用的状态指纹
fn dump(c: &Core, s: &St) -> String {
    let mut o = String::new(); let _ = write!(o, "dev={} tilt={} items=", s.dev, s.tilt);
    for i in 0..c.wi { if s.il[i] >= HELD { let _ = write!(o, "b{}|", s.il[i] - HELD); } else { let _ = write!(o, "{}:{}|", s.il[i], s.co[i]); } }
    let _ = write!(o, " lit={}", c.light(s)); o
}
fn run(se: &Search, cap: usize) -> Res { solve(se, cap) }

fn main() {
    let a: Vec<String> = std::env::args().collect();
    let cmd = a[1].as_str(); let file = &a[2]; let flag = |f: &str| a.iter().any(|x| x == f);
    let val = |f: &str, d: usize| a.iter().position(|x| x == f).map_or(d, |i| a[i + 1].parse().unwrap());
    let cap = val("--cap", 3_000_000); let nb = val("--players", 3);
    let txt = std::fs::read_to_string(file).unwrap(); let lv = parse(&txt);
    let mk = |lv: Level, nb: usize| Core::new(lv, nb);
    match cmd {
        "solve" => {
            let c = mk(lv.clone(), nb); let se = Search { c: &c, o: opts(&lv, flag("--full")), allow_mount: !flag("--nomount"), allow_swap: !flag("--noswap") };
            let t = std::time::Instant::now(); let r = run(&se, cap);
            println!("== {} {} players={} states={} {:.1}s", lv.id, lv.name, nb, r.states, t.elapsed().as_secs_f32());
            match r.path { None => println!("NO SOLUTION complete={}", r.complete), Some(p) => { println!("SOLVED steps={}", p.len() - 1);
                if !flag("-q") { let sc = script(&se, &p); let mut prev = se_init(&se); for (k, (ops, st)) in sc.iter().enumerate() { println!("{:>3}. {}   | {}", k + 1, fmt_ops(&c, ops, &prev).join(" ; "), dump(&c, st)); prev = st.clone(); } } } }
        }
        // 质量检查：可解、人数下界、每件道具是否必要
        "check" => {
            let c = mk(lv.clone(), 3); let se = Search { c: &c, o: opts(&lv, false), allow_mount: true, allow_swap: true };
            let t = std::time::Instant::now(); let r = run(&se, cap); let mut o = format!("{:<5}{} | ", lv.id, lv.name);
            let steps = r.path.as_ref().map_or(0, |p| p.len() - 1);
            let _ = write!(o, "{} steps={} states={}", if r.path.is_some() { "可解" } else if r.complete { "无解!" } else { "未找到" }, steps, r.states);
            if flag("-s") { println!("{o}"); return; }
            let cap2 = val("--cap2", 1_500_000);
            for (n, nm) in [(2, "两人"), (1, "一人")] { let c2 = mk(lv.clone(), n); let s2 = Search { c: &c2, o: opts(&lv, false), allow_mount: true, allow_swap: true }; let r = run(&s2, cap2);
              let no = r.path.is_none() && r.complete;
              let _ = write!(o, " | {nm}:{}", if let Some(p) = r.path { format!("{}({})", if lv.goals.len() > 1 { "够用" } else { "可解!" }, p.len() - 1) } else if r.complete { "不可解".to_string() } else { "未找到".into() });
              if no { break; } }
            let mut kinds: Vec<(Item, u8)> = vec![]; for it in &lv.items { if !kinds.contains(&(it.0, it.2)) { kinds.push((it.0, it.2)); } }
            for k in kinds { // 每类去掉一件
                for ix in (0..lv.items.len()).filter(|&i| (lv.items[i].0, lv.items[i].2) == k) { let mut l2 = lv.clone(); l2.items.remove(ix); l2.links = l2.links.iter().filter(|l| l.0 != ix).map(|l| (l.0 - (l.0 > ix) as usize, l.1.clone())).collect(); let c2 = mk(l2, 3); let s2 = Search { c: &c2, o: opts(&lv, false), allow_mount: true, allow_swap: true }; let r2 = run(&s2, cap2);
                    if r2.path.is_some() { let _ = write!(o, " | 去掉{:?}#{} 仍可解({})", k.0, ix, r2.path.unwrap().len() - 1); } else if !r2.complete { let _ = write!(o, " | 去{:?}未找到", k.0); } } }
            println!("{o} | {:.1}s", t.elapsed().as_secs_f32());
        }
        // 输出回放脚本
        "script" => {
            let c = mk(lv.clone(), 3); let se = Search { c: &c, o: opts(&lv, false), allow_mount: true, allow_swap: true }; let r = run(&se, cap);
            let p = r.path.unwrap_or_else(|| panic!("{} unsolved", lv.id)); let sc = script(&se, &p); let mut prev = se_init(&se);
            println!("level {}", lv.id); println!("steps {}", sc.len()); println!("states {}", r.states);
            for (ops, st) in &sc { for l in fmt_ops(&c, ops, &prev) { println!("{l}"); } println!("expect {}", dump(&c, st)); prev = st.clone(); }
        }
        // 随机漫步脚本，用于两端规则一致性校验
        "walk" => {
            let c = mk(lv.clone(), 3); let mut o = opts(&lv, false); o.reps = 99; let se = Search { c: &c, o, allow_mount: true, allow_swap: true };
            let n = val("--n", 60); let mut rng = val("--seed", 1) as u64 * 0x9e3779b97f4a7c15 | 1; let mut next = |m: usize| { rng ^= rng << 13; rng ^= rng >> 7; rng ^= rng << 17; (rng >> 11) as usize % m };
            let mut cur = se_init(&se); let mut conc = [NO; 3]; for b in 0..3 { conc[b] = lv.spawns[b] as u8; }
            println!("level {}", lv.id);
            for _ in 0..n { let mut out = vec![]; se.succ(&cur, Some(&conc), &mut out); if out.is_empty() { break; }
                // 偏向非移动操作
                let act: Vec<usize> = (0..out.len()).filter(|&i| !matches!(out[i].ops.last(), Some(Op::Goto(..)) | None)).collect();
                let i = if !act.is_empty() && next(3) > 0 { act[next(act.len())] } else { next(out.len()) };
                let o = out.swap_remove(i); let mut at = conc; let mut ops = vec![]; for op in o.ops { if let Op::Goto(b, c) = op { if at[b] as usize == c { continue; } at[b] = c as u8; } ops.push(op); }
                for l in fmt_ops(&c, &ops, &cur) { println!("{l}"); } println!("expect {}", dump(&c, &o.st)); cur = o.st; conc = o.conc; }
        }
        _ => panic!("cmd"),
    }
}

class_name Codex
## 法则图鉴：每种机关第一次出现时介绍一次

const ENTRIES := {
	"move": ["行走", "左侧拖动行走，右侧拖动转头。能踏上一级高的台阶或石匣，更高的地方需要彼此帮忙。\n终点的金色圆环要三个人同时站上去。"],
	"plate": ["压板 · 希腊字母", "每块压板有自己的字母。门上方写着它需要哪些字母：“α + β”要同时满足，“α 或 β”满足其一，“非 α”则相反。\n人和物品都有重量：一个人 1，手里拿着东西再加 1。"],
	"gate": ["光幕门", "蓝色光幕挡住人，却不挡光，也不挡视线。"],
	"door": ["石门", "石门关上时，人、光、视线都过不去。"],
	"box": ["石匣", "可以踩上去，可以压住压板，可以叠两层。它挡得住贴地的东西，却不够高，挡不住光。"],
	"veil": ["紫幕", "只让空着手的人通过。紫色地面上也不能放东西。"],
	"jammer": ["干扰器", "拿起后点选屏幕上的目标标记，再放下。放下的位置必须看得见目标：光幕门会被打开，风井、石化之眼、光源会被关掉。石门不受影响。"],
	"connector": ["连接器", "拿起后点选要连的光源、接收器或另一台连接器，再放下。能连几条就连几条，但放下的位置必须看得见对方。拿起来时连线全部断开。"],
	"cross": ["光的规矩", "不同颜色的光束在同一高度相交，会互相截断。接收器只认自己的颜色。"],
	"violet": ["紫光", "红与蓝汇进同一张网，网里的光就成了紫色。紫不是红，也不是蓝。"],
	"grille": ["铁栅", "人过不去，光和视线过得去。"],
	"altar": ["祭台", "人站不上去，但伸手可以把东西放上去，或从另一侧拿走。"],
	"lift": ["托举", "双手举起石匣时，同伴可以站到你头顶的石匣上，跟着你走。推动摇杆就能跳下来。"],
	"scale": ["天平", "两个托盘此消彼长：轻的一侧升起，重的一侧沉下，相等时停在中间。"],
	"pad": ["双子座台", "站上其中一座并发动，两座台上的一切互相交换。两边都不能是空的。"],
	"vent": ["风井", "站上去（或放上东西）就会被吹到虚线指向的落点。落点由机关决定，不由你决定。"],
	"eye": ["石化之眼", "被目光照到的人会被逐回。目光贴着地面走，被足够高的东西挡住；从高处走过，它看不见。"],
	"chronos": ["日晷", "日晷上有重量时，所有机关停在这一刻：开着的继续开着，关着的继续关着。人和物品照常行动。"],
	"ember": ["火种", "会自己发光、可以随身带走的光源。放进燃着的火坛，它会换成火坛的颜色。"],
}

static func for_level(lv: LevelData) -> Array:
	var k := {}
	if lv.id == "1-1":
		k["move"] = 1
	for p in lv.plates:
		k["chronos" if p.chronos else "plate"] = 1
	for d in lv.devs:
		match d.kind:
			LevelData.Dev.GATE: k["gate"] = 1
			LevelData.Dev.DOOR: k["door"] = 1
			LevelData.Dev.PAD: k["pad"] = 1
			LevelData.Dev.VENT: k["vent"] = 1
			LevelData.Dev.EYE: k["eye"] = 1
			LevelData.Dev.FIRE: k["ember"] = 1
	for c in lv.cells:
		if c.veil: k["veil"] = 1
		if c.kind == LevelData.Kind.GRILLE: k["grille"] = 1
		if c.kind == LevelData.Kind.ALTAR and c.fire < 0: k["altar"] = 1
	var cols := {}
	for n in lv.nodes:
		cols[n.color] = 1
		if n.color == 3:
			k["violet"] = 1
	if cols.size() > 1:
		k["cross"] = 1
	for i in lv.items:
		k[["box", "jammer", "connector", "ember"][i.kind]] = 1
	if lv.scales.size() > 0:
		k["scale"] = 1
	if lv.world >= 4 and k.has("box"):
		k["lift"] = 1
	var r := []
	for e in ENTRIES:
		if k.has(e):
			r.append(e)
	return r

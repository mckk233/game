extends RefCounted
# 《沉灯号》全部数值表。改平衡只改这里
enum { RAM, VEIL, NEEDLE, RAY, PUFF, SPIT, LURE, CRAWL, EEL, TURT, SHOAL, GUARD, BELL, WYRM, SHADE, MAW, ZAP, TICK, DART, INK, BURR, NEST, COLO, WHALE, GULP, SQUID, BONE, SAW, LEECH, ECHO, NOX }
# n 名称 hp 血 r 体型半径 dmg 攻击 xp 经验 gel 掉落生物胶 tip 图鉴提示
const MOB := [
	{"n": "锤壳", "hp": 60.0, "r": 2.6, "dmg": 13.0, "xp": 6, "gel": 1, "tip": "蓄势后直线撞船"},
	{"n": "丝帆", "hp": 35.0, "r": 2.4, "dmg": 5.0, "xp": 5, "gel": 1, "tip": "吸在船顶偷电"},
	{"n": "针群", "hp": 14.0, "r": 0.9, "dmg": 9.0, "xp": 2, "gel": 0, "tip": "成群追咬潜水员"},
	{"n": "噬光鳐", "hp": 620.0, "r": 7.0, "dmg": 24.0, "xp": 80, "gel": 10, "tip": "首领，俯冲撞击"},
	{"n": "浮雷囊", "hp": 18.0, "r": 1.5, "dmg": 20.0, "xp": 4, "gel": 1, "tip": "贴近就爆，远处打掉"},
	{"n": "喷蚀螺", "hp": 55.0, "r": 2.0, "dmg": 8.0, "xp": 8, "gel": 2, "tip": "保持距离喷酸液"},
	{"n": "伪灯鱼", "hp": 80.0, "r": 1.9, "dmg": 34.0, "xp": 10, "gel": 2, "tip": "装成灯光，靠近才扑"},
	{"n": "撬壳蟹", "hp": 45.0, "r": 0.9, "dmg": 10.0, "xp": 10, "gel": 2, "tip": "撬开船壳钻进舱里"},
	{"n": "缠舵鳗", "hp": 90.0, "r": 1.8, "dmg": 3.0, "xp": 10, "gel": 2, "tip": "缠住螺旋桨，船会变慢"},
	{"n": "灯背巨龟", "hp": 420.0, "r": 6.0, "dmg": 20.0, "xp": 30, "gel": 8, "tip": "温和，别先开火"},
	{"n": "银屑鱼", "hp": 6.0, "r": 1.0, "dmg": 0.0, "xp": 1, "gel": 1, "tip": "无害，见人就逃"},
	{"n": "守矿蟹", "hp": 95.0, "r": 1.7, "dmg": 16.0, "xp": 10, "gel": 2, "tip": "守着矿区地面，不会游远"},
	{"n": "渊钟", "hp": 1500.0, "r": 9.0, "dmg": 10.0, "xp": 200, "gel": 20, "tip": "裂谷首领，断电脉冲并召唤针群"},
	{"n": "穿岩虫", "hp": 1000.0, "r": 4.5, "dmg": 20.0, "xp": 140, "gel": 14, "tip": "山脉首领，从海底钻出"},
	{"n": "影鳍", "hp": 50.0, "r": 1.7, "dmg": 9.0, "xp": 8, "gel": 1, "tip": "成群狩猎，听声音不看灯，慢速能躲开"},
	{"n": "裂齿鲛", "hp": 170.0, "r": 2.4, "dmg": 18.0, "xp": 18, "gel": 3, "tip": "大型猎手，专追开着手电的潜水员"},
	{"n": "霆尾鳐", "hp": 75.0, "r": 2.2, "dmg": 14.0, "xp": 14, "gel": 2, "tip": "绕着目标放电，船会短暂断电"},
	{"n": "附壳虱", "hp": 16.0, "r": 0.8, "dmg": 4.0, "xp": 3, "gel": 0, "tip": "成群爬上船壳啃出小口子"},
	{"n": "骨标鱼", "hp": 40.0, "r": 1.3, "dmg": 9.0, "xp": 9, "gel": 1, "tip": "远处连射骨标，飞得很快"},
	{"n": "墨囊章", "hp": 110.0, "r": 2.0, "dmg": 12.0, "xp": 14, "gel": 3, "tip": "缠住潜水员，受伤会喷墨遮挡视线"},
	{"n": "底噬鳖", "hp": 130.0, "r": 2.4, "dmg": 15.0, "xp": 14, "gel": 2, "tip": "从船底往上顶，要用下灯炮打"},
	{"n": "孵巢", "hp": 260.0, "r": 2.6, "dmg": 0.0, "xp": 30, "gel": 5, "tip": "不会动，不断孵出小怪，尽快打掉"},
	{"n": "覆潮兽", "hp": 2200.0, "r": 7.5, "dmg": 27.0, "xp": 260, "gel": 24, "tip": "墓场首领，体型巨大，连续冲撞"},
	{"n": "载灯鲸", "hp": 900.0, "r": 8.0, "dmg": 18.0, "xp": 60, "gel": 16, "tip": "巨型，温和。被动声呐老远就能听到它，别先开火"},
	{"n": "吞舟鳗", "hp": 460.0, "r": 5.0, "dmg": 18.0, "xp": 70, "gel": 9, "tip": "巨型，看不见光，只听动静。减速、别开主动声呐就能躲过"},
	{"n": "拽渊乌贼", "hp": 520.0, "r": 5.0, "dmg": 8.0, "xp": 80, "gel": 10, "tip": "巨型，抱住船往深处拖。打疼它或用放电线圈才会松手"},
	{"n": "骸甲鲨", "hp": 420.0, "r": 5.0, "dmg": 19.0, "xp": 85, "gel": 8, "tip": "巨型，骨甲挡掉大半伤害，撞完船的几秒里才露出软肋"},
	{"n": "锯吻鲟", "hp": 85.0, "r": 2.2, "dmg": 8.0, "xp": 12, "gel": 2, "tip": "撞击不重，但一次划开好几道口子"},
	{"n": "钻舱蛭", "hp": 18.0, "r": 0.7, "dmg": 5.0, "xp": 4, "gel": 0, "tip": "成群找破口钻进舱里，及时堵漏就进不来"},
	{"n": "回声母", "hp": 45.0, "r": 1.8, "dmg": 0.0, "xp": 9, "gel": 2, "tip": "不伤人，但会在主动声呐上造出假回波"},
	{"n": "畏光魇", "hp": 95.0, "r": 2.3, "dmg": 15.0, "xp": 16, "gel": 2, "tip": "怕光。船灯或手电一灭，它就扑上来"}]
const BIG := [WHALE, GULP, SQUID, BONE] # 开阔海域里游荡的巨型怪物，单独计时刷新
const MID := [RAM, VEIL, SPIT, EEL, MAW, ZAP, INK, BURR, SAW, NOX] # 中型怪物，单独计时刷新
const LATCH := [VEIL, EEL, CRAWL, TICK, SQUID, LEECH] # 会附着在船上的
const HARMLESS := [SHOAL, NEST, ECHO]
const GROUND := [GUARD, LURE, NEST]
const ELITE := [RAM, SPIT, MAW, ZAP, DART, INK, BURR, SHADE, GUARD, SAW, NOX]
const BOSSES := [RAY, BELL, WYRM, COLO]
const PASSIVE := [TURT, SHOAL, WHALE]

# 生态区：中心、海底高度、起伏、危险等级、颜色、雾、植被、怪物权重、资源权重
const BIO := [
	{"n": "灯湾浅台", "c": Vector2(0, 1000), "y": -34.0, "a": 9.0, "d": 1, "f": Color("a08f80"), "w": Color("4f6f8c"), "fog": Color("0e3a52"), "fd": 0.9, "fl": [0, 1, 2],
		"mob": {SHOAL: 5, TURT: 1, RAM: 1, VEIL: 1, TICK: 1}, "mid": {RAM: 3, VEIL: 2, SAW: 1}, "big": {WHALE: 1}, "ore": {"scrap": 3, "copper": 4, "gel": 2}},
	{"n": "海笔原野", "c": Vector2(-850, 820), "y": -48.0, "a": 13.0, "d": 2, "f": Color("8f7f9c"), "w": Color("4a5a92"), "fog": Color("16305c"), "fd": 0.9, "fl": [0, 1, 2, 0],
		"mob": {SHOAL: 4, TURT: 2, VEIL: 3, PUFF: 3, RAM: 1, DART: 1, TICK: 2, ECHO: 2}, "mid": {RAM: 2, VEIL: 2, SAW: 2, INK: 1}, "big": {WHALE: 3, GULP: 1}, "ore": {"copper": 3, "gel": 5, "scrap": 1}},
	{"n": "雾藻高林", "c": Vector2(0, 230), "y": -62.0, "a": 14.0, "d": 2, "f": Color("6f8a5e"), "w": Color("2f6a5e"), "fog": Color("0f4038"), "fd": 1.35, "fl": [3, 3, 1],
		"mob": {SHOAL: 3, RAM: 2, LURE: 2, EEL: 2, VEIL: 1, INK: 2, MAW: 1, ECHO: 1}, "mid": {INK: 2, MAW: 1, EEL: 2, RAM: 2, SAW: 1}, "big": {WHALE: 2, GULP: 2}, "ore": {"gel": 5, "copper": 2, "lumen": 1}},
	{"n": "锈骨墓场", "c": Vector2(850, 730), "y": -70.0, "a": 11.0, "d": 3, "f": Color("96705c"), "w": Color("6a4a4e"), "fog": Color("2c2c3c"), "fd": 1.15, "fl": [4, 2],
		"mob": {CRAWL: 3, RAM: 2, SPIT: 2, SHOAL: 1, NEEDLE: 1, MAW: 2, TICK: 2, BURR: 1, SAW: 2, LEECH: 2}, "mid": {MAW: 3, SAW: 3, SPIT: 2, BURR: 2, RAM: 1}, "big": {WHALE: 1, GULP: 2, BONE: 2}, "ore": {"scrap": 6, "copper": 2, "titan": 2}},
	{"n": "空心山脉", "c": Vector2(-950, -120), "y": -84.0, "a": 20.0, "d": 3, "f": Color("7f8aa0"), "w": Color("4a5676"), "fog": Color("14284c"), "fd": 1.0, "fl": [1, 5],
		"mob": {LURE: 2, SHADE: 2, RAM: 2, SPIT: 1, SHOAL: 1, DART: 2, BURR: 1, SAW: 1, NOX: 2}, "mid": {NOX: 2, BURR: 2, SAW: 2, RAM: 2, MAW: 1, SPIT: 1}, "big": {WHALE: 1, GULP: 2, SQUID: 1}, "ore": {"titan": 4, "copper": 2, "lumen": 3}},
	{"n": "黑烟矿带", "c": Vector2(950, -260), "y": -104.0, "a": 16.0, "d": 4, "f": Color("5e4a48"), "w": Color("3c3038"), "fog": Color("30222a"), "fd": 1.25, "fl": [6, 6, 2],
		"mob": {SPIT: 3, GUARD: 1, PUFF: 2, RAM: 2, CRAWL: 2, EEL: 1, BURR: 2, ZAP: 1, LEECH: 2, NOX: 1}, "mid": {BURR: 3, SPIT: 2, ZAP: 2, RAM: 1, NOX: 1}, "big": {BONE: 3, GULP: 1}, "ore": {"titan": 4, "obsid": 2, "copper": 2}},
	{"n": "寒盐洼地", "c": Vector2(-700, -1000), "y": -118.0, "a": 10.0, "d": 4, "f": Color("c4d2dc"), "w": Color("7f9fbe"), "fog": Color("244a64"), "fd": 1.2, "fl": [5, 5, 1],
		"mob": {SHADE: 3, VEIL: 2, LURE: 2, EEL: 2, TURT: 1, ZAP: 3, DART: 1, ECHO: 2, SAW: 2, NOX: 1}, "mid": {ZAP: 3, EEL: 2, SAW: 2, NOX: 2, VEIL: 1}, "big": {WHALE: 2, SQUID: 2, BONE: 1}, "ore": {"lumen": 5, "titan": 2, "obsid": 1}},
	{"n": "静默裂谷", "c": Vector2(330, -1050), "y": -182.0, "a": 24.0, "d": 5, "f": Color("4c3f6a"), "w": Color("2c2850"), "fog": Color("0c0c26"), "fd": 1.35, "fl": [7, 7, 1],
		"mob": {SHADE: 3, SPIT: 2, CRAWL: 2, LURE: 2, PUFF: 2, EEL: 1, MAW: 2, INK: 2, ZAP: 2, NOX: 3, LEECH: 1, ECHO: 1}, "mid": {MAW: 3, NOX: 3, ZAP: 2, INK: 2, SPIT: 2, BURR: 1}, "big": {SQUID: 3, GULP: 2, BONE: 1}, "ore": {"obsid": 4, "lumen": 3, "titan": 2}}]

# 站点；g 为三种贸易货的价格系数；want 为高价收购的材料
const ST := [
	{"n": "归灯港", "p": Vector2(0, 980), "col": Color("ffb347"), "g": [0.65, 1.2, 1.3], "want": "copper", "tier": 1, "who": "港务长 老蒲"},
	{"n": "海笔观测站", "p": Vector2(-820, 820), "col": Color("b58cff"), "g": [1.35, 1.25, 0.65], "want": "gel", "tier": 1, "who": "研究员 小禾"},
	{"n": "拆船工会", "p": Vector2(820, 760), "col": Color("ff7a5c"), "g": [1.3, 0.62, 1.25], "want": "scrap", "tier": 2, "who": "会长 铁婶"},
	{"n": "藻林驿", "p": Vector2(-60, 200), "col": Color("7ee08a"), "g": [0.9, 1.0, 1.1], "want": "lumen", "tier": 2, "who": "驿长 阿苔"},
	{"n": "黑烟矿业站", "p": Vector2(900, -260), "col": Color("ffcf4a"), "g": [1.6, 0.8, 1.5], "want": "titan", "tier": 3, "who": "工头 石大"},
	{"n": "末班灯塔", "p": Vector2(-560, -820), "col": Color("8fe8ff"), "g": [1.7, 1.6, 1.4], "want": "obsid", "tier": 3, "who": "守塔人 无名"}]
const TRADER := 6
const TRADER_ST := {"n": "漂流商船", "col": Color("ff9ad0"), "g": [1.1, 1.1, 1.1], "want": "relic", "tier": 4, "who": "船商 双面贝"}
const POI := {
	"beacon": [Vector2(130, 750), Vector2(190, 360), Vector2(-600, 620), Vector2(-1010, -190), Vector2(680, -520), Vector2(400, -1130), Vector2(-840, -1130)],
	"wreck": [Vector2(690, 520), Vector2(1030, 620), Vector2(940, 960), Vector2(560, 880), Vector2(-340, 1060), Vector2(-310, -80), Vector2(150, -760), Vector2(-1040, -780)],
	"fac": [Vector2(-400, 640), Vector2(330, 60), Vector2(-1150, 330), Vector2(1150, 130), Vector2(520, -760), Vector2(-230, -1080)],
	"mine": [Vector2(200, 1130), Vector2(1130, -430), Vector2(720, -80), Vector2(1040, -720), Vector2(-690, -430), Vector2(-350, -600), Vector2(640, -1180)],
	"cave": [Vector2(-800, -40), Vector2(-1190, 50), Vector2(-980, -430), Vector2(-690, 180), Vector2(330, 580), Vector2(-200, 480), Vector2(440, -330), Vector2(-1130, -1010), Vector2(110, -1200)],
	"fall": [Vector2(-1090, 640), Vector2(500, 230), Vector2(-60, -400)]}
const POI_N := {
	"beacon": ["一号信标", "二号信标", "三号信标", "四号信标", "五号信标", "六号信标", "七号信标"],
	"wreck": ["货轮 白鹭", "拖网船 半月", "测量船 指北", "渡船 晚潮", "补给艇 小满", "采藻船 青萝", "勘探艇 深问", "破冰船 霜枝"],
	"fac": ["藻原中继站", "沉没温室", "山麓气象舱", "锅炉泵站", "裂谷前哨", "盐井实验舱"],
	"mine": ["港外铜坑", "黑烟主矿", "断桥矿场", "焦石矿坑", "山脚钛矿", "浅盐矿点", "裂谷黑曜坑"],
	"cave": ["回声洞", "双月洞", "虫巢甬道", "滴光洞", "浅湾石门", "藻根洞", "热泉隧道", "冰笋洞", "无底廊"],
	"fall": ["巨骨 甲", "巨骨 乙", "巨骨 丙"]}
const POI_KN := {"st": "站点", "beacon": "信标", "wreck": "沉船", "fac": "废弃设施", "mine": "矿区", "cave": "洞穴", "fall": "鲸落"}
const POI_COL := {"st": Color("ffc46b"), "beacon": Color("ffe9a0"), "wreck": Color("ff8a6b"), "fac": Color("6fe3cf"), "mine": Color("d6b0ff"), "cave": Color("8fb8ff"), "fall": Color("e8e2d0")}

const CRATE := 500.0 # 一个弹药箱装多少发
const REARM := 0.03 # 船坞补弹每发灯币
# 物品：c 类别 p 基准价 s 堆叠 ic 图标
const IT := {
	"scrap": {"n": "废料", "c": "mat", "p": 6, "s": 30, "ic": "gear", "d": "通用材料，打捞和搜刮得来"},
	"copper": {"n": "铜矿", "c": "mat", "p": 10, "s": 30, "ic": "ore", "d": "浅海常见，电路和弹药用"},
	"titan": {"n": "钛矿", "c": "mat", "p": 22, "s": 30, "ic": "ore", "d": "山脉和矿带，造护甲与船壳"},
	"lumen": {"n": "荧晶", "c": "mat", "p": 30, "s": 30, "ic": "ore", "d": "会发光的晶体，能源材料"},
	"gel": {"n": "生物胶", "c": "mat", "p": 14, "s": 30, "ic": "plant", "d": "海怪和海笔囊里提取，做药用"},
	"obsid": {"n": "黑曜石", "c": "mat", "p": 60, "s": 30, "ic": "ore", "d": "深区矿物，需要等离子钻"},
	"relic": {"n": "古灯残件", "c": "mat", "p": 150, "s": 30, "ic": "lamp", "d": "洞穴和首领身上找到，顶级升级材料"},
	"tea": {"n": "海盐茶", "c": "good", "p": 20, "s": 30, "ic": "cargo", "d": "贸易货：归灯港便宜，远站贵"},
	"parts": {"n": "精密零件", "c": "good", "p": 48, "s": 30, "ic": "cargo", "d": "贸易货：拆船工会便宜"},
	"glass": {"n": "观测镜片", "c": "good", "p": 90, "s": 30, "ic": "cargo", "d": "贸易货：海笔观测站便宜"},
	"ammo": {"n": "弹药箱", "c": "ship", "p": 30, "s": 20, "ic": "ammo", "d": "到灯炮舱“装弹”，炮弹 +500"},
	"fuel": {"n": "燃料棒", "c": "ship", "p": 40, "s": 5, "ic": "atom", "d": "到反应炉放入，燃料 +50"},
	"plate": {"n": "船体板", "c": "ship", "p": 45, "s": 5, "ic": "hull", "d": "直接使用，船体 +25"},
	"medkit": {"n": "急救包", "c": "use", "p": 25, "s": 5, "ic": "med", "d": "生命 +60"},
	"o2": {"n": "氧气罐", "c": "use", "p": 18, "s": 5, "ic": "air", "d": "氧气回满"},
	"antidote": {"n": "解毒剂", "c": "use", "p": 20, "s": 5, "ic": "med", "d": "解除中毒，生命 +15"},
	"stim": {"n": "提神剂", "c": "use", "p": 35, "s": 5, "ic": "bolt", "d": "30 秒移动更快、伤害更高"},
	"flare": {"n": "照明弹", "c": "use", "p": 12, "s": 10, "ic": "lamp", "d": "点亮四周 40 秒，附近怪物暂时退开"},
	"decoy": {"n": "诱饵哨", "c": "use", "p": 30, "s": 5, "ic": "sound", "d": "25 秒内把怪物引到放哨的位置"},
	"nail": {"n": "钉匣", "c": "ammo", "p": 2, "s": 99, "ic": "ammo", "d": "霰钉枪、连发鱼枪、毒弩弹药"},
	"cell": {"n": "电池", "c": "ammo", "p": 2, "s": 99, "ic": "bolt", "d": "震荡铳、声波炮弹药"},
	"charge": {"n": "爆破管", "c": "ammo", "p": 14, "s": 20, "ic": "ammo", "d": "爆矛和磁轨矛弹药"},
	"gas": {"n": "燃气罐", "c": "ammo", "p": 2, "s": 99, "ic": "ammo", "d": "热焰喷枪燃料"},
	"cool": {"n": "冷凝剂", "c": "ammo", "p": 2, "s": 99, "ic": "ammo", "d": "冷凝枪弹药"},
	"harpoon": {"n": "鱼枪", "c": "gun", "p": 40, "s": 1, "ic": "gun", "d": "不耗弹药的基本武器", "dmg": 10.0, "cd": 0.5, "rg": 40.0},
	"knife": {"n": "热刃", "c": "gun", "p": 90, "s": 1, "ic": "knife", "d": "近身武器，伤害高，不耗弹药", "dmg": 30.0, "cd": 0.55, "rg": 4.0},
	"shock": {"n": "震荡铳", "c": "gun", "p": 260, "s": 1, "ic": "bolt", "d": "连射，每发 1 电池", "dmg": 13.0, "cd": 0.18, "rg": 45.0, "am": "cell"},
	"nailer": {"n": "霰钉枪", "c": "gun", "p": 320, "s": 1, "ic": "gun", "d": "近距离散射，每发 1 钉匣", "dmg": 11.0, "cd": 0.85, "rg": 20.0, "am": "nail", "pel": 6},
	"lance": {"n": "爆矛", "c": "gun", "p": 640, "s": 1, "ic": "gun", "d": "范围爆炸，每发 1 爆破管", "dmg": 80.0, "cd": 1.6, "rg": 50.0, "am": "charge", "spl": 7.0},
	"prod": {"n": "电击叉", "c": "gun", "p": 210, "s": 1, "ic": "bolt", "d": "近身武器，命中后怪物定住 1.6 秒", "dmg": 18.0, "cd": 0.8, "rg": 4.5, "stun": 1.6},
	"venom": {"n": "毒弩", "c": "gun", "p": 300, "s": 1, "ic": "gun", "d": "命中后持续掉血 8 秒，每发 1 钉匣", "dmg": 14.0, "cd": 0.7, "rg": 45.0, "am": "nail", "dot": 8.0},
	"repeater": {"n": "连发鱼枪", "c": "gun", "p": 380, "s": 1, "ic": "gun", "d": "射速很快，每发 1 钉匣", "dmg": 9.0, "cd": 0.14, "rg": 40.0, "am": "nail"},
	"burner": {"n": "热焰喷枪", "c": "gun", "p": 450, "s": 1, "ic": "bolt", "d": "近距离喷射并灼烧，耗燃气罐", "dmg": 6.0, "cd": 0.1, "rg": 11.0, "am": "gas", "dot": 3.0, "prc": 3},
	"cryo": {"n": "冷凝枪", "c": "gun", "p": 480, "s": 1, "ic": "gun", "d": "命中后怪物明显变慢，耗冷凝剂", "dmg": 8.0, "cd": 0.16, "rg": 26.0, "am": "cool", "slow": 4.0},
	"sonic": {"n": "声波炮", "c": "gun", "p": 520, "s": 1, "ic": "sound", "d": "推开身前所有怪物，每发 1 电池", "dmg": 16.0, "cd": 1.0, "rg": 24.0, "am": "cell", "knock": 24.0, "prc": 6},
	"rail": {"n": "磁轨矛", "c": "gun", "p": 1250, "s": 1, "ic": "gun", "d": "远距离贯穿一条线，每发 1 爆破管", "dmg": 115.0, "cd": 1.9, "rg": 90.0, "am": "charge", "prc": 5},
	"cutter": {"n": "切割器", "c": "tool", "p": 60, "s": 1, "ic": "pick", "d": "带在身上就能采矿、开箱"},
	"cutter2": {"n": "等离子钻", "c": "tool", "p": 480, "s": 1, "ic": "pick", "d": "采集快一倍，能采黑曜石"},
	"welder": {"n": "焊枪", "c": "tool", "p": 120, "s": 1, "ic": "leak", "d": "带在身上，堵漏快一倍"},
	"wrench": {"n": "动力扳手", "c": "tool", "p": 120, "s": 1, "ic": "wrench", "d": "带在身上，修机器和设施快一倍"},
	"scanner": {"n": "手持声呐", "c": "tool", "p": 180, "s": 1, "ic": "sonar", "d": "选中后使用，标出 90 米内的资源 20 秒"},
	"helm1": {"n": "探照头盔", "c": "helm", "p": 160, "s": 1, "ic": "helm", "d": "头灯更远更亮", "lamp": 1.7, "arm": 0.05},
	"helm2": {"n": "声呐头盔", "c": "helm", "p": 420, "s": 1, "ic": "helm", "d": "头灯更亮，自动标出附近资源", "lamp": 2.2, "arm": 0.08, "scan": 1},
	"suit1": {"n": "加固潜服", "c": "suit", "p": 220, "s": 1, "ic": "suit", "d": "减伤 20%，耐压 360 米", "arm": 0.2, "dep": 360.0},
	"suit2": {"n": "钛骨潜服", "c": "suit", "p": 620, "s": 1, "ic": "suit", "d": "减伤 35%，耐压 410 米", "arm": 0.35, "dep": 410.0},
	"suit3": {"n": "黑曜潜服", "c": "suit", "p": 1400, "s": 1, "ic": "suit", "d": "减伤 50%，耐压无上限", "arm": 0.5, "dep": 999.0},
	"tank1": {"n": "双联气瓶", "c": "tank", "p": 180, "s": 1, "ic": "air", "d": "潜水时间 1.6 倍", "air": 1.6},
	"tank2": {"n": "循环呼吸器", "c": "tank", "p": 560, "s": 1, "ic": "air", "d": "潜水时间 2.6 倍", "air": 2.6},
	"fins1": {"n": "长脚蹼", "c": "fins", "p": 150, "s": 1, "ic": "fins", "d": "游泳快 25%", "spd": 1.25},
	"fins2": {"n": "水下推进器", "c": "fins", "p": 520, "s": 1, "ic": "fins", "d": "游泳快 60%", "spd": 1.6},
	"bandage": {"n": "绷带", "c": "use", "p": 10, "s": 10, "ic": "med", "d": "止住流血，生命 +10"},
	"ext": {"n": "灭火器", "c": "tool", "p": 90, "s": 1, "ic": "air", "d": "带在身上，灭火快两倍半"}}
const GOODS := ["tea", "parts", "glass"]
const EQ := ["helm", "suit", "tank", "fins"]
const EQ_N := {"helm": "头盔", "suit": "潜服", "tank": "气瓶", "fins": "推进"}
const BAG := 14
# 制作：产物、数量、材料、需要船队等级
const RC := [
	["ammo", 1, {"scrap": 3}, 1], ["fuel", 1, {"scrap": 4}, 1], ["medkit", 1, {"scrap": 1, "gel": 1}, 1], ["plate", 1, {"scrap": 5}, 1],
	["o2", 1, {"scrap": 2}, 1], ["flare", 2, {"scrap": 1, "copper": 1}, 1], ["antidote", 1, {"gel": 2}, 1], ["nail", 20, {"scrap": 2}, 1],
	["cell", 25, {"copper": 2}, 1], ["knife", 1, {"copper": 5, "scrap": 4}, 1], ["welder", 1, {"copper": 6, "scrap": 5}, 1], ["wrench", 1, {"copper": 4, "scrap": 8}, 1],
	["tank1", 1, {"copper": 8, "scrap": 6}, 2], ["fins1", 1, {"gel": 8, "scrap": 4}, 2], ["helm1", 1, {"copper": 8, "lumen": 1}, 2], ["suit1", 1, {"scrap": 12, "gel": 6, "copper": 6}, 2],
	["decoy", 1, {"copper": 2, "gel": 1}, 2], ["stim", 1, {"gel": 3, "lumen": 1}, 2], ["shock", 1, {"copper": 12, "lumen": 3}, 3], ["nailer", 1, {"titan": 6, "scrap": 14}, 3],
	["charge", 4, {"copper": 3, "titan": 1}, 3], ["cutter2", 1, {"titan": 8, "lumen": 5}, 3], ["suit2", 1, {"titan": 14, "gel": 8}, 4], ["tank2", 1, {"titan": 8, "lumen": 6}, 4],
	["fins2", 1, {"titan": 6, "lumen": 8}, 4], ["helm2", 1, {"titan": 5, "lumen": 8}, 4], ["lance", 1, {"titan": 10, "obsid": 4}, 5], ["suit3", 1, {"obsid": 12, "titan": 12, "relic": 1}, 6],
	["gas", 25, {"scrap": 2}, 1], ["cool", 25, {"gel": 1, "scrap": 1}, 1], ["prod", 1, {"copper": 9, "scrap": 6}, 2], ["venom", 1, {"copper": 8, "gel": 8}, 2],
	["repeater", 1, {"titan": 5, "copper": 12}, 3], ["burner", 1, {"titan": 6, "scrap": 16}, 3], ["cryo", 1, {"titan": 6, "lumen": 4}, 4], ["rail", 1, {"titan": 14, "obsid": 8, "relic": 1}, 6],
	["bandage", 2, {"gel": 1}, 1], ["ext", 1, {"scrap": 6, "copper": 3}, 1]]
# 潜艇升级：4 级
const UP := {
	"hull": {"n": "耐压船壳", "ic": "hull", "d": "船体上限 +30，耐压 +40 米", "c": 220, "m": ["scrap", "titan"]},
	"engine": {"n": "推进器", "ic": "wheel", "d": "航速 +15%", "c": 180, "m": ["copper", "titan"]},
	"plating": {"n": "装甲带", "ic": "suit", "d": "船体受伤 -10%", "c": 200, "m": ["scrap", "obsid"]},
	"reactor": {"n": "反应炉", "ic": "atom", "d": "供电 +18%，燃料消耗 -12%", "c": 200, "m": ["copper", "lumen"]},
	"gun": {"n": "灯炮", "ic": "gun", "d": "炮伤 +25%，弹仓 +250", "c": 220, "m": ["copper", "obsid"]},
	"pump": {"n": "水泵", "ic": "pump", "d": "排水 +35%", "c": 140, "m": ["scrap", "copper"]},
	"sonar": {"n": "声呐", "ic": "sonar", "d": "探测半径 +20 米，更远就能发现地点", "c": 160, "m": ["copper", "lumen"]},
	"arm": {"n": "机械臂与货舱", "ic": "cargo", "d": "打捞更远更多，货舱 +40", "c": 160, "m": ["scrap", "titan"]}}
const SK := ["机修", "射击", "潜水", "采集"]
const SK_D := ["修理和堵漏更快", "手持武器和灯炮伤害更高", "氧气消耗更少", "采集更快"]
# 主线
const MAIN := [
	{"ti": "第 1 章 · 备料", "de": "采 4 份铜矿。港外铜坑就在归灯港附近，出舱靠近矿石长按采集", "k": "mine", "it": "copper", "n": 4, "c": 120, "x": 60, "poi": "港外铜坑"},
	{"ti": "第 2 章 · 第一盏灯", "de": "点亮一号信标", "k": "lit", "b": 0, "c": 150, "x": 80},
	{"ti": "第 3 章 · 远亲", "de": "开到海笔观测站并停靠", "k": "dock", "st": 1, "c": 160, "x": 80},
	{"ti": "第 4 章 · 修好中继站", "de": "恢复任意一座废弃设施：出舱进去，长按发电机", "k": "fac", "n": 1, "c": 220, "x": 100, "poi": "藻原中继站"},
	{"ti": "第 5 章 · 原野与高林", "de": "点亮三号信标", "k": "lit", "b": 2, "c": 200, "x": 100},
	{"ti": "第 6 章 · 雾里的光", "de": "点亮二号信标", "k": "lit", "b": 1, "c": 220, "x": 110},
	{"ti": "第 7 章 · 耐压", "de": "在站点船坞把耐压船壳升到 1 级", "k": "up", "up": "hull", "n": 1, "c": 150, "x": 100},
	{"ti": "第 8 章 · 拆船人", "de": "停靠拆船工会，听听墓场的传闻", "k": "dock", "st": 2, "c": 200, "x": 100},
	{"ti": "第 9 章 · 旧航线", "de": "进沉船打开 3 只货箱", "k": "crate", "n": 3, "c": 300, "x": 140, "poi": "货轮 白鹭"},
	{"ti": "第 10 章 · 山脉之灯", "de": "点亮四号信标", "k": "lit", "b": 3, "c": 320, "x": 160},
	{"ti": "第 11 章 · 穿岩虫", "de": "在虫巢甬道附近击败穿岩虫", "k": "boss", "m": WYRM, "c": 600, "x": 250},
	{"ti": "第 12 章 · 矿带", "de": "停靠黑烟矿业站", "k": "dock", "st": 4, "c": 300, "x": 150},
	{"ti": "第 13 章 · 烟中灯火", "de": "点亮五号信标", "k": "lit", "b": 4, "c": 400, "x": 200},
	{"ti": "第 14 章 · 盐与霜", "de": "点亮七号信标", "k": "lit", "b": 6, "c": 450, "x": 220},
	{"ti": "第 15 章 · 深潜准备", "de": "把耐压船壳升到 2 级", "k": "up", "up": "hull", "n": 2, "c": 300, "x": 200},
	{"ti": "第 16 章 · 渊钟", "de": "在静默裂谷击败渊钟", "k": "boss", "m": BELL, "c": 900, "x": 400},
	{"ti": "第 17 章 · 最后一盏灯", "de": "点亮六号信标，小心噬光鳐", "k": "lit", "b": 5, "c": 900, "x": 400},
	{"ti": "终章 · 归港", "de": "回到归灯港", "k": "dock", "st": 0, "c": 1500, "x": 600}]
# 长期目标：统计项、名称、三档要求、每档奖励灯币
const MILE := [
	["kill", "清道夫", "击杀怪物", [30, 120, 400], 200], ["boss", "猎首者", "击败首领", [1, 4, 10], 500], ["mine", "矿工", "采集矿物", [40, 200, 600], 200],
	["crate", "拾荒者", "打开货箱", [8, 30, 80], 200], ["quest", "可靠船队", "完成委托", [5, 20, 60], 300], ["poi", "绘图师", "发现地点", [12, 28, 46], 300],
	["earn", "生意人", "累计赚取灯币", [1500, 8000, 30000], 250], ["dist", "远航者", "航行公里", [8, 40, 120], 250], ["lit", "点灯人", "点亮信标", [2, 4, 7], 400], ["fac", "工程队", "恢复设施", [2, 4, 6], 400]]
const BOSS_AT := {WYRM: Vector2(-900, -330), BELL: Vector2(260, -960), RAY: Vector2(400, -1090), COLO: Vector2(1130, 830)}
static func level(xp: float) -> int: return int(floor(sqrt(xp / 90.0))) + 1
static func sk_lv(x: float) -> int: return mini(10, int(floor(sqrt(x / 25.0))))
static func up_cost(k: String, l: int) -> Array:
	var u: Dictionary = UP[k]
	var m := {}
	m[u.m[0]] = 6 + 6 * l
	if l >= 1: m[u.m[1]] = 3 * l + 1
	if l >= 3: m["relic"] = 2
	return [int(u.c * (1.0 + l * 1.1)), m]
static func st(i: int) -> Dictionary: return TRADER_ST if i == TRADER else ST[i]
static func buy_price(i: int, id: String) -> int:
	var b: float = IT[id].p
	var g := GOODS.find(id)
	if g >= 0: return maxi(1, roundi(b * st(i).g[g]))
	return maxi(1, roundi(b * (0.9 if i == TRADER else 1.0)))
static func sell_price(i: int, id: String) -> int:
	var b: float = IT[id].p
	var g := GOODS.find(id)
	if g >= 0: return maxi(1, int(b * st(i).g[g] * 0.92))
	if st(i).want == id: return maxi(1, roundi(b * 1.4))
	return maxi(1, int(b * (0.8 if IT[id].c == "mat" else 0.5)))
static func stock(i: int) -> Array:
	var t: int = st(i).tier
	var a := ["tea", "parts", "glass", "ammo", "fuel", "plate", "medkit", "o2", "antidote", "flare", "nail", "cell", "harpoon", "cutter", "knife", "welder", "wrench", "prod", "venom", "shock", "gas", "cool"]
	a.append_array(["tank1", "fins1", "helm1", "suit1", "decoy", "scanner", "bandage", "ext"])
	if t >= 2: a.append_array(["stim", "nailer", "charge", "repeater", "burner"])
	if t >= 3: a.append_array(["cutter2", "suit2", "tank2", "fins2", "helm2", "cryo", "sonic"])
	if t >= 4: a.append_array(["lance", "suit3", "rail"])
	return a

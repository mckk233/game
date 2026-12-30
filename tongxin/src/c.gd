extends RefCounted
# 公共常量与换算。玩法坐标一律用“米、y 向上”，物理引擎用像素、y 向下
const VER := "1.0.0"
const PROTO := 1
const PORT := 24555
const S := 64.0
const GRAV := 32.0
const L_SOLID := 1
const L_RIGID := 2
const L_HERO := 4
const L_HAT := 8
const L_FOE := 16
const L_THIN := 32
const L_SHIELD := 64
const PMASS := 5.0
const HERO := ["画师", "飞燕", "铁卫"]
const NICK := ["阿墨", "小燕", "大石"]
const HCOL := [Color("6fd6ff"), Color("ff6f7d"), Color("ffc55a")]
const INK := Color(0.05, 0.05, 0.12, 0.72)
const PAPER := Color("fff1d6")
const RED := Color("e2503a")
const GOLD := Color("ffcf70")
static func px(v: Vector2) -> Vector2: return Vector2(v.x * S, -v.y * S)
static func mt(v: Vector2) -> Vector2: return Vector2(v.x / S, -v.y / S)
static func v3(v: Vector2, z := 0.0) -> Vector3: return Vector3(v.x, v.y, z)
static func damp(k: float, dt: float) -> float: return 1.0 - exp(-k * dt)
static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
# 技能：id -> [英雄, 名字, 说明, 花费, 前置]
const SKILL := {
	"ink1": [0, "多添一笔", "能同时存在的画作 +1", 1, ""],
	"ink2": [0, "笔走龙蛇", "能同时存在的画作再 +2", 2, "ink1"],
	"long": [0, "长卷", "木板最长从 7 米变成 9 米", 1, ""],
	"lamp": [0, "天灯", "多一种画作：会带着人慢慢升空的天灯", 2, ""],
	"heavy": [0, "重墨", "画出的箱子更大更沉，砸人伤害翻倍", 2, "ink1"],
	"boom": [0, "爆墨", "画作消失时炸开，震伤附近的影子", 3, "heavy"],
	"twin": [1, "双羽", "蓄满弓时射出两支箭", 2, ""],
	"fire": [1, "火羽", "箭自带火焰，能点火盆、烧藤蔓", 2, ""],
	"ice": [1, "霜羽", "射中的影子会被冻慢", 2, "twin"],
	"quick": [1, "快弓", "拉弓速度加快一倍", 1, ""],
	"air": [1, "燕子三抄水", "可以在空中再跳一次", 3, "quick"],
	"rope": [1, "长索", "钩索射程 +3 米，收放更快", 1, ""],
	"blade": [2, "重剑", "剑的伤害 +50%", 1, ""],
	"quake": [2, "震地", "从高处落地时砸出冲击波", 2, "blade"],
	"back": [2, "以牙还牙", "盾牌弹回去的箭伤害变成三倍", 1, ""],
	"rush": [2, "破阵", "冲撞更远，冷却减半", 2, "back"],
	"vamp": [2, "战意", "击倒影子时恢复 8 点生命", 2, "blade"],
	"vit": [3, "灯芯坚韧", "三位英雄生命上限 +25", 1, ""],
	"vit2": [3, "灯火长明", "三位英雄生命上限再 +35", 2, "vit"],
	"soul": [3, "续灯", "倒下后只需一半时间就能复燃", 1, ""],
}

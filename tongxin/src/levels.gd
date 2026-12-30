extends RefCounted
const Lv := preload("res://src/lv.gd")
const CH := [
	["灯市", "元宵夜，长明灯忽然灭了。"], ["竹海", "影子躲进了没有月光的竹林。"], ["地宫", "石头里封着更老的灯。"],
	["镜湖", "水面照得出人，照不出影。"], ["雪岭", "风里有什么在学人说话。"], ["赤窑", "烧灯的窑，自己醒了。"], ["长明塔", "一级一级，走到熄灭的地方去。"]]
const BOSS := ["nian", "kite", "general", "jiao", "ape", "forge", "umbra"]
const BNAME := {"nian": "年兽", "kite": "纸鸢王", "general": "石俑将军", "jiao": "墨蛟", "ape": "雪魈", "forge": "炉灵", "umbra": "无灯客"}
# [关名, 开场旁白, 房间...]
const L := [
# ---- 一 灯市 ----
["灯灭之夜", "三个互不相识的人，在同一刻摸到了同一盏旧铜灯。从此他们的命拴在了一根灯芯上。",
	["hint", "左手摇杆移动，右下大按钮跳跃，按住跳得更高"], ["say", 0, "完了完了，我只是想把灯描亮一点，怎么整条街都黑了？"], ["run", 3], ["chk"],
	["hint", "右上角三个头像可以换人。画师：在空处画一个圈就是箱子，也可以直接按“箱”"], ["say", 2, "墙太高？让画师画个箱子垫脚。"], ["wall", 3], ["chk"],
	["hint", "画师：画一条线就是木板，搭在坑上当桥"], ["gap", 6], ["sec", 0], ["chk"],
	["hint", "飞燕：按“钩”会自动勾住发亮的灯环，摇杆左右荡，上下收放绳子，跳跃松手"], ["say", 1, "看好了，这才叫走路。"], ["hooks", 1], ["chk"],
	["hint", "铁卫：点“剑”攻击，按住“盾”格挡，拖动可以改变方向"], ["foes", ["grunt", "grunt"]], ["say", 2, "是影子！灯灭了，它们就都站起来了。"], ["plate"]],
["瓦上行", "灯市的屋顶连着屋顶，影子还不会爬高。",
	["run", 3], ["stones", [[3, 1, 3], [3, 1, 3], [3, 0, 3]]], ["chk"], ["say", 1, "我本来是来偷灯的，现在倒要去还灯。"],
	["hint", "飞燕：按住“弓”拖动瞄准，松手放箭。高处的拉杆、铜铃都能射"], ["lever_up"], ["foes", ["grunt", "archer"]], ["chk"], ["wall", 4], ["sec", 1], ["chk"], ["swings", 2], ["plate_up"], ["chk"], ["crumble", 3], ["foes", ["archer", "grunt", "grunt"]]],
["戏台后面", "锣鼓还在响，敲锣的人已经不见了。",
	["say", 0, "谁在后台敲鼓？……没有人。"], ["hint", "天鼓会把人弹得很高"], ["drum", 6], ["run", 2], ["chk"], ["rope"], ["say", 2, "那根绳子看着就很想断。"], ["sec", 0], ["bell_bridge"], ["chk"],
	["movers", 2], ["foes", ["grunt", "shield"]], ["hint", "盾兵正面打不动：绕后、冲撞，或者用箱子砸头"], ["chk"], ["hint", "铁卫：“冲”能撞碎裂开的墙"], ["crack"], ["seesaw"], ["chk"], ["arena", [["grunt", "grunt"], ["archer", "grunt", "archer"]]]],
["走马灯", "巨大的走马灯还在转，灯上画的是三个没有脸的人。",
	["wheel"], ["say", 1, "这灯上画的……怎么有点像咱们？"], ["chk"], ["timed"], ["blades", 2], ["chk"], ["plates2"], ["sec", 2], ["hookwall", 6], ["chk"], ["foes", ["moth", "moth", "grunt"]], ["scale", 5], ["chk"], ["run", 3], ["bells", 3], ["chk"], ["movers", 2], ["arena", [["grunt", "moth", "moth"], ["shield", "archer"], ["grunt", "grunt", "grunt"]]]],
["年兽", "鞭炮声停下来的时候，它就来了。",
	["say", 2, "老人说年兽怕红、怕火、怕响。咱们有哪样？"], ["say", 0, "我有红颜料！……不多。"], ["run", 2], ["plate"], ["chk"], ["ropebridge"], ["sec", 0], ["hint", "引它冲过来，在最后一刻跳开。它撞墙后会晕"], ["chk"], ["boss", "nian"], ["say", 1, "它嘴里叼着一片灯芯。看来碎了的不止一片。"]],
# ---- 二 竹海 ----
["入林", "竹子长得太密，月光落不到地上。",
	["run", 3, 2], ["say", 0, "我画了一百张竹子，没有一张会自己动。"], ["chk"], ["hint", "站进上升的风里，它会把你托上去"], ["vent", 8], ["chk"], ["vine"], ["hint", "火把点着的箭能烧掉藤蔓。剑多砍几下也行"], ["sec", 1], ["hooks", 2], ["chk"], ["foes", ["grunt", "archer", "moth"]], ["climb", 4], ["chk"], ["bell_bridge"], ["crumble", 4]],
["萤火渡", "萤火虫排成一条线，像是在带路。",
	["logs", 3], ["hint", "黑水是墨，掉下去会伤到灯芯。浮木会晃，别站太久"], ["chk"], ["fire", 1], ["say", 1, "箭从火里过，火就跟着箭走。"], ["updraft_gap"], ["chk"], ["foes", ["shield", "archer"]], ["sec", 0], ["lift", 7], ["chk"], ["turret"], ["hint", "铁卫举着盾往前走，箭会弹回去"], ["seesaw"], ["chk"], ["key"], ["arena", [["moth", "moth", "moth"], ["grunt", "shield", "archer"]]]],
["伐竹人", "有人在砍竹子，砍了三百年，竹子一根没少。",
	["blades", 3], ["chk"], ["rope"], ["wall", 4], ["sec", 2], ["chk"], ["boulder", 15], ["say", 2, "我以为是打雷！"], ["chk"], ["plates2"], ["foes", ["bomber", "bomber"]], ["hint", "爆灯鬼会自爆，离远一点，或者举盾"], ["chk"], ["swings", 3], ["hookwall", 6], ["chk"], ["bells", 3], ["vent", 7], ["foes", ["grunt", "bomber", "archer"]]],
["雾里听风", "雾里有三个人的脚步声。停下来数，是四个。",
	["updraft_gap"], ["say", 0, "……你们刚才谁拍我肩膀了？"], ["chk"], ["movers", 3], ["sec", 1], ["fire", 2], ["chk"], ["climb", 5], ["crushers", 2], ["chk"], ["scale", 6], ["foes", ["shield", "shield", "archer"]], ["chk"], ["hooks", 2], ["timed", 6.5], ["chk"], ["vine"], ["arena", [["bomber", "bomber"], ["moth", "moth", "archer", "archer"], ["shield", "shield", "bomber"]]]],
["纸鸢王", "断了线的风筝都飞来这里，拼成了一个。",
	["vent", 8], ["say", 1, "它在天上？那是我的事。"], ["hooks", 1], ["sec", 0], ["chk"], ["bell_bridge"], ["hint", "它俯冲下来贴地时，谁都能打到。飞着时用箭，或者用箱子砸"], ["chk"], ["boss", "kite"], ["say", 2, "第二片灯芯。它拿这个当尾巴。"]],
# ---- 三 地宫 ----
["石门", "门上刻着：灯在人在。后面半句被人凿掉了。",
	["plate"], ["say", 2, "我爷爷守灯，我爹守灯，没人说过下面还有一层。"], ["chk"], ["crushers", 3], ["sec", 2], ["hint", "铜镜可以转动，把光引到该去的地方"], ["mirror", 1], ["chk"], ["turret"], ["wall", 4], ["chk"], ["rope"], ["foes", ["grunt", "brute"]], ["hint", "大块头抡锤很慢，等它砸下来再还手"], ["chk"], ["run", 3, 3, "spike"], ["lift", 6]],
["俑阵", "一千尊石俑，有三尊是空的。",
	["foes", ["shield", "archer", "shield"]], ["chk"], ["hint", "铁卫：举盾站进光里，拖动盾牌就能让光转弯"], ["beam"], ["say", 0, "你别动！就这个姿势，我画下来。"], ["blades", 3, "spike"], ["chk"], ["scale", 6], ["sec", 0], ["jets", 3], ["chk"], ["plate_up", 5], ["crack"], ["chk"], ["seesaw", "spike"], ["arena", [["shield", "shield"], ["brute", "archer", "archer"]]]],
["水银渠", "渠里流的不是水。",
	["logs", 4], ["chk"], ["bells", 4], ["say", 1, "四个铃，按亮点数敲。偷东西的人最会记这个。"], ["movers", 3, "ink"], ["chk"], ["sec", 1], ["timed", 6.5], ["hooks", 2, "ink"], ["chk"], ["foes", ["mage", "grunt", "grunt"]], ["hint", "纸符师会飞，优先打掉它"], ["mirror", 2], ["chk"], ["ropebridge", "ink"], ["crumble", 4, "ink"], ["chk"], ["turret"], ["foes", ["brute", "mage"]]],
["倒塌的墓道", "它塌了很久，只是一直没有落地。",
	["boulder", 18], ["chk"], ["crushers", 3], ["say", 0, "刚才那块石头，离我的鼻子只有一笔。"], ["plates2", 4], ["chk"], ["sec", 2], ["stones", [[3, 1, 2], [3, 2, 2], [3, 1, 2], [3, 0, 2]], "spike"], ["beam"], ["chk"], ["jets", 4], ["hookwall", 7], ["chk"], ["chase", 7], ["chk"], ["arena", [["bomber", "bomber", "bomber"], ["brute", "shield"], ["mage", "mage", "grunt", "grunt"]]]],
["石俑将军", "他还在等一道不会来的军令。",
	["foes", ["shield", "archer", "archer"]], ["chk"], ["mirror", 1], ["sec", 0], ["fire", 1], ["hint", "将军的盾挡得住正面。等他跳起砸地，锤子会卡住一会儿"], ["chk"], ["boss", "general"], ["say", 2, "……将军，换岗了。"]],
# ---- 四 镜湖 ----
["落水", "湖底有一座和岸上一模一样的城。",
	["hint", "清水里可以游：摇杆控制方向，跳跃往上蹿"], ["pool", 10], ["say", 2, "我、我不会水！……咦，灯里有气泡。"], ["chk"], ["dive", 5], ["sec", 0], ["seesaw", "water"], ["chk"], ["foes", ["moth", "moth", "archer"]], ["logs", 3], ["chk"], ["updraft_gap", "water"], ["key"], ["chk"], ["movers", 2, "water"], ["dive", 7], ["foes", ["grunt", "mage"]]],
["荷灯", "每盏荷灯下面都系着一个名字。",
	["stones", [[3, 0, 3], [3, 1, 3], [3, 2, 3], [3, 1, 3]], "water"], ["chk"], ["drum", 6], ["mirror", 1], ["say", 1, "这盏写的是我的名字。谁放的？"], ["chk"], ["sec", 1], ["pool", 12], ["lever_up", 5], ["chk"], ["swings", 3, "ink"], ["foes", ["shield", "mage", "shield"]], ["chk"], ["bell_bridge", "ink"], ["vent", 9], ["chk"], ["fire", 2], ["arena", [["moth", "moth", "moth", "moth"], ["brute", "mage"], ["shield", "archer", "bomber"]]]],
["沉钟", "钟在水底响，岸上的人才听得见。",
	["dive", 6], ["bells", 4], ["chk"], ["scale", 6], ["sec", 2], ["hooks", 3, "ink"], ["chk"], ["say", 0, "钟声是反的。先听到回声，再听到响。"], ["beam"], ["logs", 4], ["chk"], ["turret"], ["crushers", 3], ["chk"], ["plates2", 4], ["foes", ["brute", "archer", "archer"]], ["chk"], ["wheel", "water"], ["dive", 8]],
["镜中人", "水面上站着三个影子，先一步抬起了头。",
	["foes", ["shield", "archer", "grunt"]], ["say", 2, "它们学我们学得真像。就是不会笑。"], ["chk"], ["mirror", 2], ["movers", 3, "ink"], ["chk"], ["sec", 0], ["timed", 6.0], ["climb", 5], ["chk"], ["updraft_gap", "ink"], ["jets", 3], ["chk"], ["ropebridge", "ink"], ["key"], ["chk"], ["crumble", 5, "ink"], ["arena", [["archer", "archer", "archer"], ["bomber", "bomber", "shield"], ["brute", "brute"]]]],
["墨蛟", "有人把一整条江画成了龙，却忘了点睛。",
	["pool", 9], ["sec", 1], ["logs", 3], ["say", 0, "没有眼睛的龙……这幅画，好像是我师父的。"], ["hint", "它从哪边探头，哪边的水面会先冒泡"], ["chk"], ["boss", "jiao"], ["say", 0, "点上了。去吧。"]],
# ---- 五 雪岭 ----
["初雪", "雪落在影子上，不会化。",
	["hint", "冰面很滑，早一点松手"], ["ice", 3], ["say", 1, "别踩我脚印！"], ["chk"], ["gust", 2], ["hint", "顶风跳不远，等风停的那一下"], ["sec", 0], ["wall", 4], ["chk"], ["foes", ["grunt", "grunt", "archer"]], ["boulder", 18], ["chk"], ["lift", 8], ["hooks", 2], ["chk"], ["plate"], ["crumble", 4]],
["冻住的瀑布", "水停在半空，里面有条鱼还在眨眼。",
	["climb", 6], ["chk"], ["ice", 3], ["beam"], ["chk"], ["say", 2, "冷。想吃饺子。"], ["sec", 2], ["vent", 10], ["blades", 3], ["chk"], ["foes", ["mage", "shield", "shield"]], ["fire", 2], ["chk"], ["gust", 3], ["hookwall", 7], ["chk"], ["turret"], ["arena", [["shield", "archer", "archer"], ["brute", "moth", "moth"], ["mage", "mage", "bomber"]]]],
["断崖索道", "索道那头的灯，三百年没人去点。",
	["hooks", 3], ["chk"], ["movers", 3], ["say", 1, "三个人，三条绳子，断一条都不行。"], ["sec", 1], ["chk"], ["swings", 4], ["scale", 7], ["chk"], ["gust", 3], ["bells", 4], ["chk"], ["updraft_gap"], ["foes", ["moth", "moth", "moth", "mage"]], ["chk"], ["ropebridge"], ["wheel"], ["chk"], ["timed", 6.0], ["crack"]],
["雪崩", "先是没有声音，然后全是声音。",
	["run", 3, 5], ["chk"], ["say", 0, "你们有没有觉得，山在往下走？"], ["chase", 10], ["chk"], ["keg"], ["hint", "爆竹桶：用剑砍或火箭射会点燃引线，能炸开厚墙"], ["sec", 0], ["chk"], ["plates2", 4], ["ice", 4], ["chk"], ["mirror", 2], ["foes", ["brute", "bomber", "bomber"]], ["chk"], ["crushers", 4], ["lever_up", 5], ["chk"], ["chase", 8], ["arena", [["grunt", "grunt", "grunt", "grunt"], ["shield", "mage", "shield"], ["brute", "brute"]]]],
["雪魈", "它学会了三个人的声音，正在练习第四个。",
	["gust", 2], ["ice", 2], ["sec", 2], ["chk"], ["say", 2, "刚才是谁喊我名字？你们都没有？好的，我不怕。"], ["hint", "它捶地会震落冰锥，看好地上的影子"], ["chk"], ["boss", "ape"], ["say", 1, "它只是太久没人跟它说话了。"]],
# ---- 六 赤窑 ----
["窑火", "每一盏灯都在这里出生。",
	["jets", 3], ["say", 0, "好热！我的颜料在冒泡！"], ["chk"], ["stones", [[3, 1, 2], [3, 1, 2], [3, 0, 2]], "lava"], ["keg"], ["chk"], ["sec", 1], ["crushers", 3], ["foes", ["bomber", "bomber", "brute"]], ["chk"], ["movers", 3, "lava"], ["fire", 1], ["chk"], ["scale", 6], ["hooks", 2, "lava"], ["chk"], ["turret"], ["plate_up", 5]],
["泥胎", "还没烧成的人形排着队，等着进去。",
	["foes", ["grunt", "grunt", "grunt", "mage"]], ["chk"], ["wheel", "lava"], ["beam"], ["say", 2, "这些泥人……怎么有一个留着我的胡子？"], ["chk"], ["sec", 0], ["timed", 6.0], ["crumble", 5, "lava"], ["chk"], ["keg"], ["climb", 5], ["chk"], ["blades", 4, "lava"], ["key"], ["chk"], ["seesaw", "lava"], ["arena", [["brute", "archer", "archer"], ["bomber", "bomber", "bomber"], ["shield", "shield", "mage"]]]],
["风箱", "整座山在呼吸。",
	["vent", 9], ["updraft_gap", "lava"], ["chk"], ["gust", 3, "lava"], ["say", 1, "它吸气的时候跑，呼气的时候蹲。简单。"], ["bells", 4], ["chk"], ["sec", 2], ["jets", 4], ["hookwall", 7], ["chk"], ["swings", 3, "lava"], ["mirror", 2], ["chk"], ["foes", ["mage", "brute", "mage"]], ["drum", 6], ["chk"], ["lift", 8], ["movers", 2, "lava"], ["chk"], ["ropebridge", "lava"], ["foes", ["shield", "bomber", "shield"]]],
["开窑", "火要出来了。",
	["chase", 8], ["chk"], ["crushers", 4], ["plates2", 4], ["chk"], ["say", 0, "如果出不去，我想说你们俩……其实画得挺好看的。"], ["say", 1, "闭嘴，跑！"], ["sec", 0], ["hooks", 3, "lava"], ["chk"], ["fire", 2], ["scale", 7], ["chk"], ["stones", [[3, 1, 2], [3, 2, 2], [3, 0, 2], [3, 1, 2], [3, 2, 2]], "lava"], ["turret", 2], ["chk"], ["chase", 10], ["chk"], ["arena", [["bomber", "bomber", "bomber", "bomber"], ["brute", "brute", "archer"], ["mage", "mage", "shield", "shield"]]]],
["炉灵", "它烧了一千年的灯，没有一盏是给自己的。",
	["jets", 3], ["keg"], ["sec", 1], ["chk"], ["say", 2, "把火借我们一点，就一点。"], ["hint", "地上发红的地方要喷火了。它撞上墙会熄一会儿"], ["chk"], ["boss", "forge"], ["say", 0, "第六片。还差最后一片，在塔顶。"]],
# ---- 七 长明塔 ----
["第一层：旧梦", "塔里很亮。亮得没有影子。",
	["climb", 6], ["say", 1, "太安静了。"], ["chk"], ["mirror", 2], ["movers", 3], ["chk"], ["sec", 0], ["foes", ["shield", "mage", "archer", "shield"]], ["wheel"], ["chk"], ["beam"], ["vent", 10], ["chk"], ["timed", 5.5], ["scale", 7], ["chk"], ["blades", 4], ["bells", 4]],
["第二层：回廊", "你们走过的每一条路，都在这里重新走一遍。",
	["wall", 4], ["gap", 6], ["hooks", 2], ["chk"], ["say", 0, "这不是灯市的那面墙吗？"], ["swings", 4], ["fire", 2], ["chk"], ["logs", 4], ["sec", 1], ["crushers", 4], ["chk"], ["updraft_gap"], ["keg"], ["chk"], ["gust", 3], ["plates2", 4], ["chk"], ["jets", 4], ["arena", [["grunt", "archer", "shield"], ["bomber", "mage", "moth", "moth"], ["brute", "brute", "mage"]]]],
["第三层：众愿", "满墙都是字。最旧的一条写着：愿有人来。",
	["lift", 9], ["key"], ["chk"], ["turret", 2], ["say", 2, "这条是我爹写的。他说，愿大石别守灯。"], ["crumble", 6], ["chk"], ["sec", 2], ["ropebridge"], ["bells", 4], ["chk"], ["hookwall", 7], ["mirror", 1], ["chk"], ["foes", ["brute", "mage", "brute"]], ["movers", 3], ["chk"], ["climb", 6], ["seesaw"], ["chk"], ["beam"], ["foes", ["bomber", "bomber", "shield", "archer"]]],
["第四层：影潮", "它不再追你们了。它在等。",
	["chase", 12], ["chk"], ["scale", 7], ["plate_up", 5], ["chk"], ["sec", 0], ["hooks", 3], ["foes", ["mage", "mage", "mage"]], ["chk"], ["blades", 4], ["timed", 5.5], ["chk"], ["say", 1, "到了上面，不管发生什么，别松手。"], ["say", 0, "嗯。"], ["say", 2, "嗯。"], ["wheel"], ["updraft_gap"], ["chk"], ["chase", 12], ["chk"], ["arena", [["shield", "shield", "archer", "archer"], ["bomber", "bomber", "bomber", "mage"], ["brute", "brute", "brute"]]]],
["长明", "塔顶坐着一个人。他面前的灯，是他自己吹灭的。",
	["climb", 5], ["say", 2, "老人家，你守了多久？"], ["sec", 1], ["chk"], ["hint", "无灯客会换三种身份：画师扔箱、飞贼放箭、铁卫冲撞。见招拆招"], ["chk"], ["boss", "umbra"], ["say", 0, "一个人守灯，灯会冷的。"], ["say", 1, "所以要三个人。"], ["say", 2, "或者两个，加一个会画画的。"]],
]
const OUT := ["灯市的灯一盏盏亮回来了，可街上的人都没有影子。影子去了哪里？往竹海走。", "", "", "", "", "", "七片灯芯合在一起，不大，刚好够照亮三个人的脸。山下的灯，一盏接一盏地亮了起来。"]
static func count() -> int: return L.size()
static func title(i: int) -> String:
	if i >= 1000: return "无尽试炼 %d" % (i - 999)
	return L[i][0]
static func theme(i: int) -> int: return (i / 5) if i < 1000 else (i * 5 + 3) % 7
# 建关：所有手机用同样的编号得到完全一样的关卡
static var custom := []     # 测试用：只搭这几个房间
static func build(i: int, sd := 0) -> Lv:
	var l := Lv.new()
	l.theme = theme(i)
	l.start()
	if not custom.is_empty(): for r in custom: l.callv(r[0], r.slice(1))
	elif i < 1000:
		l.diff = clampi(i / 10, 0, 3)
		for r in L[i].slice(2): l.callv(r[0], r.slice(1))
	else:
		l.diff = clampi((i - 1000) / 4, 0, 3)
		var n := i - 1000
		var rg := RandomNumberGenerator.new()
		rg.seed = sd * 1009 + n * 77 + 5
		var pool := _pool(l.theme, n)
		var last := ""
		for k in 7 + mini(n / 2, 5):
			var r: Array = pool[rg.randi() % pool.size()]
			while r[0] == last: r = pool[rg.randi() % pool.size()]
			last = r[0]
			l.callv(r[0], r.slice(1))
			if k % 2 == 1: l.chk()
			if k % 3 == 2: l.foes(_mob(rg, 2 + mini(n / 3, 2), n))
		if n % 5 == 4: l.boss(BOSS[rg.randi() % 7])
		else: l.arena([_mob(rg, 3, n), _mob(rg, 3 + mini(n / 4, 2), n)])
	l.fin()
	return l
static func _mob(rg: RandomNumberGenerator, c: int, n: int) -> Array:
	var ks := ["grunt", "archer", "shield", "moth", "bomber"]
	if n > 2: ks.append_array(["brute", "mage"])
	var o := []
	for i in c: o.append(ks[rg.randi() % ks.size()])
	return o
static func _pool(th: int, n: int) -> Array:
	var k: String = ["", "", "spike", "water", "spike", "lava", ""][th]
	var bad: String = ["", "ink", "ink", "ink", "", "lava", ""][th]
	return [["run", 3, n + 1], ["wall", 4], ["gap", 6, bad], ["stones", [[3, 1, 2], [3, 2, 2], [3, 0, 2]], k], ["crumble", 4, bad], ["swings", 3, bad], ["movers", 2, bad], ["wheel", bad], ["climb", 5], ["drum", 6], ["vent", 8],
		["hooks", 2, bad], ["hookwall", 6], ["ice", 3], ["timed", 6.5], ["lift", 7], ["plate"], ["plate_up"], ["plates2"], ["lever_up"], ["bell_bridge", bad], ["bells", 3 + n % 2], ["fire", 1 + n % 2], ["vine"], ["rope"], ["ropebridge", bad],
		["seesaw", bad], ["scale", 6], ["crack"], ["keg"], ["crushers", 3], ["jets", 3], ["blades", 3, bad], ["turret"], ["boulder", 15], ["logs", 3], ["dive", 6], ["mirror", 1 + n % 2], ["beam"], ["key"], ["gust", 2, bad], ["updraft_gap", bad]]

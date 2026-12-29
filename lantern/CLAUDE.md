# 沉灯号（当前 2.3.0，versionCode 5）
原创 3D 潜艇合作生存游戏，安卓，3 人联机。玩法方向是自由探索加生存经营，名字、怪物、美术、剧情全部原创，不使用其他游戏的素材。
用户用中文交流，在真手机上用贝锐蒲公英组网实测。

## 技术
- Godot 4.4.1，GDScript，gl_compatibility 渲染，模型和音效全由代码生成。包名 com.chendenghao.game，仅 arm64。
- 联机：ENet UDP 24545，房主权威。快照 20Hz（sim.pack / pack_mobs），持久状态 P 按键可靠同步（s_state），事件走 s_events。
- 改动协议或状态格式时，main.gd 的 PROTO 加 1。发布时 project.godot 和 export_presets.cfg 的版本号、versionCode 一起升。
- 存档 user://save_N.sav，只在房主手机上；要兼容旧存档（见 sim.setup 里的 w21）。

## 文件（src/）
data 数值表｜world 地形地点碰撞｜sim 房主规则｜eco 怪物 AI｜quest 任务事件｜main 主程序和联机｜hud 触屏｜win 窗口｜sonar 声呐｜ship 船和大厅｜seaworld 海域画面｜kit 建模工具｜icons 图标｜sfx 音效

## 测试
- godot --headless --path . -s tests/check.gd      编译检查
- godot --headless --path . -s tests/features.gd   功能检查（应全过，失败数为 0）
- godot --headless --path . -s tests/campaign.gd   自动通关两张图；加 -- --seed=11 或 -- --seed=2024 可分开并行跑
- 三端联机：开 3 个实例，参数 -- --host / -- --join=2 / -- --join=3，各用不同 XDG_DATA_HOME；截图写到 /tmp/shots（先建目录）
- 画面检查：不加 --headless，参数 -- --dark=1 / 2 / 3（全黑海水与火灾 / 声呐与附着怪 / 新怪物与手电），可并行
- 导出包不含 tests/

## 打包
KEYPASS=签名密码 tools/build.sh。必须用 signing/ 里的签名（不入库，从用户的压缩包里取，放回 lantern/signing/），否则用户无法覆盖安装。

## 用户已定的要求
- 保留已验证的联机和操作手感；悬浮提示只有文字，不能点。
- 先把玩法调好，再统一升级画面和建模。
- 海水全黑，没有灯就看不见。海里不许有环境光和平行光（compat 渲染器的平行光不分图层，会漏进海里）；舱内补光用 main.fill 点光源，图层 1。
- 主动声呐回波不分敌我、不分种类；被动声呐显示会动的东西和圈外响动。
- 待真机反馈：全黑后操作是否吃力、进水是否太快、巨型怪物和火灾的频率。

## 2.3 要点
- 炮台灯 sim.tlit 独立于船灯和供电，有人时才亮；炮台里“切到下/上炮台”走 main._sit。
- 外壳在图层 16，海里的灯经 kit 自动带上 16，只有炮台灯不带（免得照白自己的船头）。
- 弹仓 1000（每级 +250），一箱 data.CRATE 发，船坞补弹单价 data.REARM；旧存档用 w23 补满一次。
- 中型怪物（data.MID）由 eco.mids 单独计时和计数，各海域权重在 BIO 的 mid。

## 2.2 要点
- 怪物的“正在移动”标记 mv 在 eco.step 末尾由房主更新，被动声呐依赖它。
- 怪物不能插进船壳：eco.hull_d / _off_hull；附着位置用 eco.cling，避开上下炮台镜头。附着类怪物列在 data.LATCH，画面上按船坐标摆放。
- 巨型怪物（data.BIG）由 eco.giants 单独计时刷新，各海域权重在 BIO 的 big。
- 新系统都在 sim：放电线圈 discharge、火灾 burn/ignite、舱室氧气 oxy、备用电池 batt、流血 bleed。

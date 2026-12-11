# SoloFarm 开心农场 (Godot 4.7.2 + GDScript)

参考经典 **QQ农场** 玩法与 **Q版国潮江南田园** 手绘美术风格，使用 **Godot 4.7.2 + GDScript** 打造的休闲农场模拟经营单机游戏。

## 核心玩法与特色

- **Q版国潮江南庭院画风**：以手绘江南小院（[jiangnan_farm.webp](assets/sprites/world/jiangnan_farm.webp)）为舞台，搭配九宫格红木祥云卷轴弹窗、鎏金牌匾顶栏、圆形铜金工具槽与手绘农具/土地/作物插画。
- **经典 18 块斜角农田**：初始解锁 6 块熟地，其余 12 块荒地随等级与金币提升逐步开垦。
- **四阶土地升级**：支持将普通黄土依次升级为 **红土地**、**黑土地**、**金土地**，提升作物产量、生长速度与经验奖励。
- **14 种经典作物 & 多季收获**：涵盖白萝卜、胡萝卜、大白菜、甜玉米（2季）、黄金土豆、红草莓（2季）、西红柿（2季）、紫茄子（2季）、向日葵（2季）、大西瓜（2季）、蓝莓果（3季）、红玫瑰（2季）、金菠萝（2季）、黄金果（3季），完整呈现种子、发芽、幼苗、开花、成熟、枯萎 6 个生长阶段。
- **全序列帧动画与特效（`AnimatedSprite2D` + `SpriteFrames`）**：
  - 交互特效：播种、浇水、除草、杀虫喷雾、施肥、铲除、收获/偷菜、升级开垦共 8 套序列帧特效；
  - 场景与状态动画：看门狗待机/警戒吠叫、毛毛虫蠕动、杂草摇曳、成熟作物星光、田间飞舞蝴蝶共 6 套循环序列帧动画；
  - **诸葛亮右侧随机出场**：[zhuge_skill_sheet.png](assets/sprites/anim/zhuge_skill_sheet.png)（10 帧八卦雷风技能动画）会定时在农田右侧小桥草坡随机现身施法，点击可触发「诸葛亮借东风」（全体生长中作物加速 `+5秒`，若无作物则赐福 `+10 金币`）。
- **经典农活与滑动连操作**：支持 `收获/偷取`、`播种`、`浇水`、`除草`、`杀虫`、`施肥`、`铲除`，**按住左键滑动**即可连续对多块土地批量操作，并提供 **一键全收** 按钮。
- **好友串门（偷菜 / 帮忙 / 恶作剧）**：内置 6 位邻里好友，各家农田独立实时成长。可偷取成熟果实、帮忙浇水除草杀虫赚取金币与经验，也可恶作剧放草放虫。
- **看门狗守护系统**：可领养并升级 `大黄`、`闪电`、`旺财`，喂食狗粮后守护自家农田，抓捕来偷菜的 NPC 好友并索赔金币。
- **商店 / 仓库 / 图鉴 / 每日任务 / 离线收益**：支持果实锁定、一键卖出全部、每日任务领奖、作物图鉴统计、时间流速切换（`1x` / `2x` / `5x`）、自动保存至 `user://solofarm_save.json` 并按真实离线时间推进生长进度，内置 14 个合成 WAV 音效与循环田园背景音乐。
- **高帧率与高分屏清晰适配**：默认开启 HiDPI 缩放与无垂直同步高帧率渲染（实测可稳定突破 120 FPS），顶栏实时显示 FPS，并在「设置」中支持切换 `1280×720`、`1600×900`、`1920×1080`、全屏模式与垂直同步开关。

## 操作说明

- **左键点击 / 按住拖动**：对农田执行当前工具操作（收获、播种、浇水、除草、杀虫、施肥、铲除、开垦）。
- **右键自家已开垦土地**：打开土地信息与升级弹窗（升级为红/黑/金土地）。
- **点击场景交互物**：点击 **邮箱** 查看农场动态日志；点击 **狗窝/看门狗** 领养、升级或喂食；点击右侧随机出现的 **诸葛亮** 触发借东风赐福。
- **快捷键 `1`–`7`**：切换工具栏工具；**`Esc`**：关闭当前弹窗或托盘。

## 目录结构

- `scenes/main.tscn`：主入口场景
- `scenes/farm/`：农场世界场景（[farm_world.tscn](scenes/farm/farm_world.tscn)）与单块农田节点（[farm_plot.tscn](scenes/farm/farm_plot.tscn)）
- `scenes/ui/`：HUD、商店、仓库、好友、任务/图鉴/日志/设置弹窗
- `scripts/autoload/`：`GameData`（配置数据）、`AudioManager`（音效与循环 BGM）、`FarmManager`（核心模拟、诸葛亮赐福与 JSON 存档）
- `scripts/utils/sprite_sheet_helper.gd`：水平 PNG 序列帧切片缓存与一次性特效播放器
- `assets/`：
  - `assets/sprites/anim/`：角色、虫草、蝴蝶、闪光与诸葛亮 10 帧序列帧精灵表
  - `assets/sprites/vfx/`：8 套农活与升级序列帧特效精灵表
  - `assets/sprites/ui/guochao/`：九宫格卷轴/牌匾/按钮与手绘国潮工具图标
  - `assets/sprites/world/`、`soil/`、`crops/`：江南庭院背景、建筑、土地与作物美术资源
  - `assets/audio/`：WAV 音效与背景音乐
- `tools/`：程序化美术与音效生成脚本（含 `.gdignore`）
- `tests/test_farm_logic.gd`：场景实例化、核心逻辑、弹窗与序列帧切片自动化测试
- `start_game.bat`：Windows 一键启动 / 编辑器 / 测试脚本
- `build_installer.bat` / `tools/build_installer.ps1`：Windows 一键打包安装程序脚本

## 运行与测试

1. **一键启动游戏（推荐）**：直接双击根目录下的 [start_game.bat](start_game.bat)，脚本会自动定位 Godot 4.7.2（优先检索当前目录、上级目录如 `C:\Test`、环境变量 `GODOT_EXE` 及常见安装路径），首次运行自动执行资源导入后进入游戏。
   - 打开 Godot 编辑器：`start_game.bat --editor`
   - 运行自动化测试：`start_game.bat --test`
   - 若 Godot 位于自定义路径，可先设置环境变量 `GODOT_EXE` 指向 `Godot_v4.7.2-stable_win64.exe`。
2. **编辑器直接运行**：使用 **Godot 4.7.2** 打开 `project.godot`，按 `F5` 运行主场景 `scenes/main.tscn`。
3. **一键生成 Windows 安装包**：双击根目录下的 [build_installer.bat](build_installer.bat)，脚本会自动检测 Godot 4.7.2 与导出模板、生成应用图标、导出独立运行程序，并利用系统自带的 .NET 编译器打包生成标准图形化安装向导 `builds/SoloFarm_Setup_win64.exe`（支持桌面/开始菜单快捷方式、“应用和功能”卸载入口，以及 `/S [/D=路径]` 静默安装）。
   - 同时生成免安装便携压缩包：`build_installer.bat --zip`（额外输出 `builds/SoloFarm_win64_portable.zip`）
4. **命令行无头测试**：
   ```bash
   Godot_v4.7.2-stable_win64_console.exe --headless --path c:\Test\SoloFarm -s res://tests/test_farm_logic.gd
   ```

<div align="center">

# ☁️ SKY DRIFT · 云端漫游

**手绘动画风高空滑翔、自由坠落与四重梦境探索游戏**

[![Engine](https://img.shields.io/badge/Godot-4.8--stable-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Style](https://img.shields.io/badge/Art-Hand--Painted%202D%20Animation-e8a958)]()
[![Perf](https://img.shields.io/badge/RTX%205060-151%20FPS%20%7C%2067MB%20VRAM-2ea043)]()
[![Safety](https://img.shields.io/badge/Content-Non--Violent%20%7C%20Safe%20Sanctuary-38bdf8)]()

*纵身跃出云崖、穿梭霓虹雨夜、踏云弹跳、潜入极光星湖 —— 零暴力、零压迫，只为纯粹的轻盈与画卷之美。*

<br/>

![Atelier 4-World Living Main Menu](docs/images/v5/atelier_main_menu.jpg)

</div>

---

## ✨ V5.0 四重手绘梦境 · 4 Hand-Painted Worlds

主界面背后即为实时运转的动态画卷，点击底部画廊卡片或在飞行中按 **`1`–`4`** 即可零延迟切换四个风格迥异的世界：

| 01 · 琉璃海湾 `Glass Cove` | 02 · 霓虹雨城 `Neon Rain City` |
| :---: | :---: |
| ![Glass Cove](docs/images/v5/glass_cove_walk.jpg) | ![Neon Rain City](docs/images/v5/neon_city_rooftop.jpg) |
| 地中海石拱古堡、碧海帆船、晴昼 / 金暮 / 星海与海底珊瑚水母秘境 | 新海诚式雨夜神社天台、实时斜落光雨、高架电车与液态霓虹镜湖 |

| 03 · 浮空云巅 `Sakura Cloud Citadel` | 04 · 星海极光 `Aurora Star Fjord` |
| :---: | :---: |
| ![Cloud Citadel](docs/images/v5/cloud_citadel_sakura.jpg) | ![Aurora Fjord](docs/images/v5/aurora_fjord_cliff.jpg) |
| 绯霞浮空群岛、天际飞瀑、漫天樱吹雪与失重柔弹云海 | 实时三幕丝绸极光舞幕、北境雪花与荧光水母冰湖潜游 |

---

## 🎨 真正动起来的手绘旅人 · 26-Frame Character Animation

| 霓虹镜湖 · 丝翼滑翔 (`6-Frame Paraglider`) | 浮空云巅 · 云海柔弹 (`6-Frame Freefall`) | 荧光星湖 · 蛙泳潜游 (`6-Frame Breaststroke`) |
| :---: | :---: | :---: |
| ![Paraglider over Neon Canal](docs/images/v5/neon_city_flight_canal.jpg) | ![Cloud Sea Bounce](docs/images/v5/cloud_citadel_bounce.jpg) | ![Underwater Breaststroke](docs/images/v5/aurora_underwater_swim.jpg) |

- **26 帧逐帧手绘动画序列**：8 帧奔跑/漫步（含脚步烟尘与围巾飘动）、6 帧高空俯冲/自由坠落、6 帧丝绸滑翔伞鼓风摆腿、6 帧水下完整蛙泳划水与蹬腿。
- **画册级 Atelier 交互界面**：香槟金几何细线画框、右侧矢量绘制垂直高度罗盘与动态姿态徽章、顶部舒展标题细线与底部半透明画廊胶片栏。
- **安全梦境机制**：无血腥、无暴力、无悬浮光圈，所有水面与云海均内置柔性缓冲或柔弹踏云机制。

---

## 🎮 极简操作 · Controls

| 按键 | 功能 |
| :--- | :--- |
| **`1` / `2` / `3` / `4`** | 瞬间切换四大手绘世界 |
| **`A` / `D`** | 左右漫步、空中转向、水下潜游 |
| **`Space`** | 跃出高台 / 展开或收起滑翔伞 / 云海踏云 / 水下上浮 |
| **`Shift` / `鼠标滚轮`** | 俯冲加速 / 无级调节坠落倍率 (`0.5×` – `2.2×`) |
| **`N`** | 实时切换世界天色与时段 |
| **`C`** | 留影模式（自动隐藏 HUD 并保存至画册） |
| **`R` / `Esc`** | 一键返回高台 / 暂停与快速切境 |

---

## 🚀 快速运行 · Quick Start

双击根目录 [`Run_SkyDrift.bat`](Run_SkyDrift.bat) 即可启动（已内置 Godot `4.8-stable` 启动入口，零配置运行）：

```powershell
# 运行游戏
.\Run_SkyDrift.bat

# 运行 V5.0 自动化视觉与动画校验（RTX 5060: 151.5 FPS / 67 MB VRAM）
.\tools\godot\Godot_v4.8-stable_win64_console.exe --path . --resolution 1600x900 "res://tests/qa_runner.tscn" -- --mode=all
```

更多测试数据与实机验收记录请参阅 [`QA_REPORT.md`](QA_REPORT.md)。

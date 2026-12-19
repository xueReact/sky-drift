<div align="center">

# SKY DRIFT · 云端漫游

**高空自由速降 · 立体 3D 滑翔伞 · 7 座奇幻 3D 世界**

[![Engine](https://img.shields.io/badge/Godot-4.8_Forward+-478CBF?style=flat-square&logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Platform](https://img.shields.io/badge/Platform-Windows_PC-0078D6?style=flat-square&logo=windows&logoColor=white)](#快速开始)
[![Worlds](https://img.shields.io/badge/Worlds-7_3D_Realms-00B4D8?style=flat-square)](#七大立体世界)
[![Performance](https://img.shields.io/badge/RTX_5060-200+_FPS-76B900?style=flat-square)](#)
[![Assets](https://img.shields.io/badge/Open_Assets-CC0_%2F_CC--BY_%2F_MIT-F4A261?style=flat-square)](THIRD_PARTY_NOTICES.md)

<br/>

![SKY DRIFT World Atlas](docs/images/hero_menu.jpg)

*纵身跃入云端，在摩天霓虹、悬桥飞瀑、浮空云岛与极光冰渊间自由速降或展开滑翔伞，最终由奇幻水域、柔软云床或星光气环温柔承接。*

</div>

---

## 核心玩法与视觉亮点

- **自由速降 × 实时调速**：200–290m 高空纵身跃下，`Shift` 缩身高速俯冲、`Ctrl` 展臂空气刹车，**鼠标滚轮**随时切换 `0.5×` – `2.0×` 降落速度。
- **随时开合 3D 滑翔伞**：空中按 `Space` 展开 13 气室立体伞翼与翼尖气流拖尾，飞入发光热气流柱可持续爬升翱翔，随时收伞切回急坠。
- **沉浸风流动感**：260 根速度矢量 3D 空气流线、屏幕径向风压流动着色器、手部高频风振与三层动态风声混音。
- **双视角无缝切换**：第一人称 26 骨精细露指手套双手（支持扶栏、俯冲、紧握伞柄与浮游姿态）与第三人称完整探索者按 `V` 瞬切。
- **空中一键切昼夜**：飞行途中随时按 `N` 切换晴昼、落日、霓虹夜与极光气候；按 `C` 隐藏 UI 拍照收入风景图鉴。
- **原生高刷丝滑体验**：全渲染帧率平滑运动与视角阻尼，强制自动奇幻安全承接，全程非暴力无伤害。

| 霓虹云城 · 3D 滑翔伞夜景 | 天空虹桥 · 碧川翼展滑翔 | 第一人称精细绑定双手 |
| :---: | :---: | :---: |
| ![Paraglider Neon City](docs/images/feature_paraglider_city.jpg) | ![Paraglider Bridge](docs/images/feature_paraglider_bridge.jpg) | ![First Person Hands](docs/images/feature_fp_hands.jpg) |

---

## 七大立体世界

| 01 霓虹云城 · 霓虹夜 | 01 霓虹云城 · 晴昼 |
| :---: | :---: |
| ![Neon City Night](docs/images/world_city_night.jpg) | ![Neon City Day](docs/images/world_city_day.jpg) |
| **02 天空虹桥 · 悬桥跃水** | **03 浮空云岛 · 瀑落天境** |
| ![Sky Arch Bridge](docs/images/world_bridge.jpg) | ![Floating Sky Isles](docs/images/world_sky_isles.jpg) |
| **04 极光冰渊 · 镜海星穹** | **05 琉璃海湾 · 古堡帆影** |
| ![Aurora Fjord](docs/images/world_aurora.jpg) | ![Glass Cove](docs/images/world_cove.jpg) |

| 06 绿境深谷 · 悬浮花毯 | 07 月面静海 · 蔚蓝地出 |
| :---: | :---: |
| ![Verdant Valley](docs/images/world_valley.jpg) | ![Lunar Sea](docs/images/world_lunar.jpg) |

---

## 操作一览

| 按键 | 功能 | 按键 | 功能 |
| :---: | :--- | :---: | :--- |
| **`W A S D`** | 观景台行走（过边缘自动跃出）/ 空中转向 | **`Space`** | 空中展开 / 收起 **3D 滑翔伞** |
| **`鼠标移动`** | 360° 自由环顾 | **`Shift` / `Ctrl`** | 高速俯冲加速 / 展臂减速 |
| **`鼠标滚轮`** | 实时调节降落速度（`0.5× – 2.0×`） | **`N`** | 空中一键切换昼夜 / 气候 |
| **`V`** | 切换第一 / 第三人称 | **`C`** | 摄影模式（左键/空格拍照存图鉴） |
| **`F` / `R`** | 启程（终点进下一世界）/ 重返高台 | **`Esc`** | 暂停 / 画质与防眩晕舒适设置 |

---

## 快速开始

### 环境依赖
- **Godot 4.8-stable**（Vulkan Forward+）
- **Python 3.12+** & **Blender 5.x**（仅首次拉取与构建开放资产时需要）

### 运行步骤

```bash
# 1. 克隆仓库
git clone https://github.com/xueReact/sky-drift.git
cd sky-drift

# 2. 自动下载并校验开放 3D 资产、HDRI 与音效（CC0 / CC-BY / MIT）
python tools/fetch_assets.py
python tools/fetch_v2_assets.py

# 3. 使用 Blender 生成优化网格、地形与角色
blender --background --python tools/process_hands_and_character_blender.py
blender --background --python tools/build_terrains_blender.py
blender --background --python tools/build_paraglider_and_landmarks_blender.py
blender --background --python tools/optimize_photogrammetry_blender.py
python tools/clean_unused_bins.py

# 4. 使用 Godot 4.8 启动（或直接双击 Run_SkyDrift.bat）
godot --path .
```

---

## 开放资产与许可

所有第三方摄影测量模型、HDRI 天空、PBR 贴图、绑定手部、探索者模型及自然音效均来自经核验的开放许可项目（Poly Haven CC0、Godot XR Tools CC0、Godot TPS Demo CC-BY 3.0、Freesound CC0、Godot Engine MIT），完整溯源与 SHA-256 校验详见：

- [`ASSET_MANIFEST.csv`](ASSET_MANIFEST.csv)
- [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)
- [`licenses/`](licenses/)

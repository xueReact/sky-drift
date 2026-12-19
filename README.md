# SKY DRIFT 云端漫游 · V3.0 Flagship Edition

<p align="center">
  <img src="assets/shared/previews/glass_cove.png" alt="SKY DRIFT Glass Cove Flagship Showcase" width="100%"/>
</p>

> 一款基于 **Godot 4.8 (Vulkan Forward+)** 打造的写实 3D 高空悬崖跃下、自由速降、滑翔伞翱翔与水下潜游探索游戏。  
> **全程非血腥、非暴力，内置自动奇幻水流安全承接机制，无任何悬浮光圈或违和几何体。**

---

## 旗舰示范地图：琉璃海湾 (Glass Cove)

V3.0 阶段暂停堆叠低精度关卡，集中全部美术与工程资源，基于 **Poly Haven CC0 *Smuggler's Cove*** 摄影测量 3D 场景与 2K PBR 材质，完成单张旗舰示范地图的系统级重构，并通过 **RTX 5060 实机 153.5 FPS** 与多轮多角度截图/实机录像验收。

| 崖顶古堡木台（实景石墙与牛仔织物袖口双手） | 悬崖高速自由速降（真实三维视差与古帆船） |
|---|---|
| ![Cliff Overlook](tests/qa_output/v3_01_cliff_overlook_fp.png) | ![Freefall Dive](tests/qa_output/v3_03_freefall_dive_fp.png) |

| 第一/第三人称 13 气室滑翔伞翱翔 | 受保护自然入水与水下丁达尔光束潜游 |
|---|---|
| ![Paraglider Soar](tests/qa_output/v3_05_paraglider_tp.png) | ![Underwater Reef Swim](tests/qa_output/v3_08_underwater_reef_swim_fp.png) |

| 金暮日落海湾光影 | 极简全屏沉浸主界面 |
|---|---|
| ![Sunset Cove](tests/qa_output/v3_06_cove_sunset_hero.png) | ![Main Menu](tests/qa_output/v3_10_main_menu.png) |

---

## V3.0 五大独立生产级子系统

1. **角色与骨骼动画系统 (`src/systems/animation/character_animation_system.gd`)**
   - **第一人称 26 骨骼双手 + 织物前臂**：基于 Godot XR Tools CC0 骨骼手部，Blender 精细重制 Poly Haven 2K 牛仔布料袖口、皮革腕带与左手高度表表盘；支持崖顶漫步、临崖蓄势、纵身跃出、自由速降张臂、高速俯冲收臂、滑翔伞左右刹车拉柄联动、轻盈入水合掌与水下蛙泳划水 8 套连续姿态与逐指微动。
   - **第三人称骨骼状态机**：采用 Godot `AnimationTree` (`AnimationNodeStateMachine`) 平滑混合真实骨骼动画片段（`Idle / Walk / Leap / Midair / Fall`），叠加真实空气动力学倾角、滑翔伞坐姿与水下潜游姿态。
2. **海洋与水下生态系统 (`src/systems/water/water_system.gd`)**
   - **双层高精度 Gerstner 海洋着色器 (`flagship_ocean.gdshader`)**：380m×380m `160×160` 高密内湾网格无缝衔接 4600m 远洋地平线，支持真实屏幕空间折射、Beer-Lambert 浅绿到深蓝吸收、波峰次表面翡翠散射、岸线浪花与水下仰视 **斯涅耳之窗 (Snell's Window)**。
   - **水下生态探索**：10 束动态水下丁达尔光束（仅在水下显现）、115 簇随浪摇曳海藻、72 条集群环游热带鱼（`MultiMeshInstance3D`）、入水浪花喷溅、细腻上升微气泡与有机水下视觉过渡。
3. **运动与物理系统 (`src/systems/motion/motion_system.gd`)**
   - 原生刷新率 `_process` 指数阻尼积分（彻底告别 60Hz 顿挫感）。
   - 完整闭环状态机：`崖顶古堡漫步 → 木台跃出 → 自由速降（滚轮 0.5×–2.0× 调速 / Shift 高速俯冲 / Ctrl 减速）↔ Space 展开/收起 13 气室滑翔伞 → 自动自然无感水流缓冲入水 → 全 3D 水下潜游（Space 上浮 / Ctrl 下潜）↔ 海面浮游`。
4. **电影级摄像机系统 (`src/systems/camera/camera_system.gd`)**
   - 崖顶步行自然微晃、丝滑指数鼠标视角阻尼、速度驱动动态 FOV 与风压微震（支持舒适模式一键关闭）、水下光学视角缩放及第三人称自适应 `SpringArm3D` 构图。
5. **环境光照与真 3D 空间音频 (`src/systems/environment/`, `src/systems/audio/`)**
   - Poly Haven 2K `puresky` HDRI（`晴昼 / 金暮 / 星海`）、4 级软阴影、SSIL / SSAO / SSR 与 ACES Filmic 色调映射。
   - 6 组场景锚定 `AudioStreamPlayer3D` 真空间声源（东西北三岸海浪拍礁、崖顶海鸥、帆船船身浪声、头顶伞翼布料抖动）+ 3 频段速度风声 + 水下低通滤波与水下环境音。

---

## 快速启动（Windows）

双击项目根目录的 **[Run_SkyDrift.bat](Run_SkyDrift.bat)** 即可直接启动。

### 核心按键

| 按键 | 功能 |
|---|---|
| `W A S D` + 鼠标 | 崖顶行走 / 空中姿态控制 / 水下 3D 自由潜游 |
| `F` 或走下崖顶木台 | 跃出 104 米海崖 |
| `Space` | 空中展开/收起滑翔伞 · 水下上浮 |
| `Shift` / `Ctrl` | 空中高速俯冲 / 减速 · 水下 `Ctrl` 下潜 |
| 鼠标滚轮 | 实时调节自由速降倍率（`0.5× – 2.0×`） |
| `V` / `H` | 切换第一/第三人称 · 显隐双手 |
| `N` / `C` / `R` / `Esc` | 切换晴昼/金暮/星海 · 摄影模式 · 返回崖顶 · 暂停菜单 |

---

## 开源资产与性能基准

- **106 项开源合规资产**（CC0 / CC-BY 3.0 / MIT），全部溯源登记于 [ASSET_MANIFEST.csv](ASSET_MANIFEST.csv) 与 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
- **RTX 5060 1080p 满画质实测**：**153.5 FPS**（`6.51 ms/帧`），显存占用 `1249 MB`，详见 [QA_REPORT.md](QA_REPORT.md)。

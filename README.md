# SKY DRIFT 云端漫游 · V4.0 Hand-Painted 2D Edition

<p align="center">
  <img src="docs/images/v4/live_title_day.jpg" alt="SKY DRIFT Hand-Painted 2D Edition" width="100%"/>
</p>

> 一款基于 **Godot 4.8** 打造的**手绘吉卜力 × GRIS × Alto's Odyssey 美术绘本风 2D** 高空跃崖、自由速降、丝绸滑翔伞与水下古迹潜游探索游戏。  
> **全程非血腥、非暴力，内置自动轻盈水流缓冲承接机制，彻底摒弃悬浮光圈，开屏即实时动态水彩画卷。**

---

## 绘本级实机画卷预览（琉璃海湾 · Glass Cove）

| 实时动态绘本主界面（晴昼 · 崖顶石拱与随风飘动红围巾） | 实时日落画卷（金暮光影与摇曳黄铜提灯） |
|---|---|
| ![Live Title Day](docs/images/v4/live_title_day.jpg) | ![Live Title Sunset](docs/images/v4/live_title_sunset.jpg) |

| 悬崖自由速降（手绘碧海视差与飘动红丝巾） | 丝绸滑翔伞翱翔（手绘海鸥与碧蓝礁湾） |
|---|---|
| ![Freefall Dive](docs/images/v4/freefall_dive.jpg) | ![Paraglider Soar](docs/images/v4/paraglider_soar.jpg) |

| 受保护自然入水与水下古拱潜游 | 星海夜潜（生物发光水母与丁达尔光束） |
|---|---|
| ![Underwater Sanctuary](docs/images/v4/underwater_day.jpg) | ![Underwater Night Jellyfish](docs/images/v4/underwater_night.jpg) |

---

## V4.0 手绘 2D 核心设计与技术亮点

- **手绘水彩 / 水粉多层视差世界（[world_2d_cove.gd](src/world/world_2d_cove.gd)）**：
  - 9 层深度视差编排：巨型夏云天穹 → 地中海石灰岩峭壁与古堡灯塔全景 → 漂浮水彩流云 → 崖顶常春藤古石拱与悬挑风化木栈台（黄铜提灯暖光闪烁） → 盘旋海鸥与随浪起伏的三桅木帆船 → 液体笔触海面波浪 → 沉没苔藓石拱与珊瑚礁水下圣殿。
  - **开屏即活画**：主界面直接悬浮在实时运行的 2D 动态画卷之上，点击 `晴昼 / 金暮 / 星海` 即刻实时渐变整幅画作的天色、阳光光束、繁星极光与海面反光，点击 `▶ 启程 · FLY` 零黑屏无缝切入游玩。
- **手绘角色动画与物理飘动红围巾（[character_2d_rig.gd](src/systems_2d/character_2d_rig.gd)）**：
  - 4 套手绘水粉姿态（崖顶伫立、自由速降张臂、珊瑚橙与深海蓝丝绸滑翔伞、流线水下潜游）配合弹性形变过渡、风速联动衣袂布料着色器、**16 节点 Verlet 物理实时飘动珊瑚红围巾**与翼尖气流丝带。
- **定制 2D 水彩光影着色器（`assets/art_2d/shaders/`）**：
  - `sky_atmosphere_2d.gdshader`（昼夜色彩分级、斜向云隙丁达尔光柱、夜空繁星与极光丝带）
  - `water_2d_surface.gdshader`（有机水彩浪峰、白色泡沫浪边、入水同心涟漪与平滑透明过渡）
  - `underwater_2d_caustics.gdshader`（水下波光折射、斜向水下光束与海底沙地焦散光斑）
  - `cloth_flutter_2d.gdshader`（人物衣袂、伞翼丝绸与水母触须的自然律动）
- **原生刷新率丝滑操控与多层次 CC0 声场（[motion_2d.gd](src/systems_2d/motion_2d.gd)、[camera_2d_director.gd](src/systems_2d/camera_2d_director.gd)）**：
  - 完整状态机：`崖顶漫步 → 木台跃出 → 可调速自由速降 (0.5×–2.0×) ↔ 滑翔伞翱翔 → 自动安全水流缓冲入水 → 360° 碧海潜游 ↔ 海面浮游`。
  - 保留全套 Freesound CC0 真实海浪、崖顶海鸥、三频段速度风声、伞翼布料抖动、入水闷响与水下低通滤波声场。

---

## 快速启动（Windows）

双击项目根目录的 **[Run_SkyDrift.bat](Run_SkyDrift.bat)** 即可直接游玩（加载仅 **119 ms**，显存仅 **45 MB**，实测 **154+ FPS** 丝滑满帧）。

### 核心操作

| 按键 | 功能 |
|---|---|
| `A / D`（或方向键） | 崖顶漫步 / 空中滑翔转向 / 水下潜游 |
| `D` 走出木台 或 `F / Space` | 纵身跃出悬崖木栈台 |
| `Space` | 空中展开/收起丝绸滑翔伞 · 水下上浮 |
| `Shift` / `Ctrl` | 空中极速俯冲 / 减速 · 水下 `Shift` 轻快冲游 / `Ctrl` 下潜 |
| 鼠标滚轮 | 实时调节自由速降速度倍率（`0.5× – 2.0×`） |
| `N` / `C` / `R` / `Esc` | 切换 `晴昼 / 金暮 / 星海` · 留影模式 · 返回崖顶 · 暂停菜单 |

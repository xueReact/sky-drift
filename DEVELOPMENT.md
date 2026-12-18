# SKY DRIFT 开发与重建指南 (DEVELOPMENT.md)

## 环境要求

- **引擎**：Godot 4.8-stable (Forward+ 渲染器，内置于 `tools/godot/`，可从 [Godot GitHub Releases](https://github.com/godotengine/godot/releases/tag/4.8-stable) 重新获取)。
- **三维管线**：Blender 5.3+（用于开放扫描资产减面优化、手部前臂袖口绑定、第三人称角色清理与 PBR 地形网格生成）。
- **脚本工具**：Python 3.12+（仅使用标准库，零第三方依赖）。
- **视频封装（可选）**：FFmpeg（用于将 QA 录屏帧序列编码为 H.264 MP4）。

## 从干净环境重建资产

1. **拉取并核验全部开放资产，生成许可清单**：
   ```powershell
   python tools/fetch_assets.py
   ```
   输出：`assets/imported/`、`ASSET_MANIFEST.csv`、`THIRD_PARTY_NOTICES.md`、`licenses/`。

2. **在 Blender 中处理第一人称双手袖口与第三人称探索者角色**：
   ```powershell
   blender --background --python tools/process_hands_and_character_blender.py
   ```
   输出：`assets/imported/hands/explorer_hand_l.glb`、`explorer_hand_r.glb`、`assets/imported/character/explorer_character.glb`。

3. **在 Blender 中构建三张世界的 PBR 立体地形**：
   ```powershell
   blender --background --python tools/build_terrains_blender.py
   ```
   输出：`cove_terrain.glb`、`valley_terrain.glb`、`lunar_terrain.glb`。

4. **优化大型摄影测量扫描网格以保证 1080p 60+ FPS**：
   ```powershell
   blender --background --python tools/optimize_photogrammetry_blender.py
   ```

## 模块架构

- `src/core/`：`GameManager`、`SettingsManager`、`WorldRegistry`（数据驱动 JSON 关卡注册与 `safety_required` 强校验）、`PhotoManager`、`main.gd`。
- `src/flight/`：`FlightController`（6 态固定步长虚拟飞行状态机）、`MotionProfile`（虚拟手感与三档尺度配置）、`SafetySystem`（不可禁用的边界护航与强制自动承接）。
- `src/player/`：`PlayerRig`（第一/第三人称无缝切换与防遮挡 SpringArm）、`HandAnimator`（26 根骨骼 6 态平滑四元数融合）、`hand_quality_lab.gd`（多光照手部对比实验室）。
- `src/world/`：`WorldBase`、`ObservationPod`、`EnvironmentController`（HDRI、体积雾、ACES 色调映射与水下渐变）、`WorldCove`、`WorldValley`、`WorldLunar`。
- `src/audio/` & `src/effects/`：`AudioDirector`（环境底噪、3 层风声动态混音、水下低通滤波）、`FXDirector`（空气掠过微粒与安全承接光尘）。
- `src/ui/`：`MainMenu`（世界图册与首次舒适提示）、`GameHUD`、`PauseMenu`、`SettingsPanel`、`PhotoAlbumPanel`、`UITheme`。
- `manifests/`：`cove.json`、`valley.json`、`lunar.json`。新增世界只需实现 `WorldBase` 子类并添加 JSON 配置即可自动注册。

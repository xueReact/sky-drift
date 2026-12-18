# SKY DRIFT 云端漫游 — 验收与实机测试报告 (QA_REPORT.md)

**测试日期：** 2026-12-18  
**测试硬件：** NVIDIA GeForce RTX 5060 (8 GB VRAM), Windows 11 x64  
**引擎与渲染器：** Godot 4.8-stable (`4.8.stable.official.6b1d9928d`) · Vulkan 1.4.341 Forward+  
**资源管线：** Blender 5.3.1 (摄影测量减面优化、手部袖口骨骼绑定、地形构建、角色去武器化)

---

## 一、自动化验收测试结果（13 / 13 全部通过）

| 测试项 | 状态 | 实测结果 |
|---|---|---|
| `world_registry_count` | **PASS** | 数据驱动注册并校验 3 张独立世界 JSON 配置 |
| `reject_unsafe_manifest` | **PASS** | `safety_required = false` 配置被强制拒绝加载 |
| `corridor_clamp` | **PASS** | 极端反向/越界输入被 `SafetySystem` 弹性气流平滑限制在安全通道内 |
| `oob_recovery` | **PASS** | 越界坐标触发自动保护并安全重置回观景舱 |
| `settings_save_load` | **PASS** | 舒适度、画质、灵敏度与分轨音量持久化读写验证通过 |
| `hand_quality_lab_captured` | **PASS** | 完成日光、逆光、暗光三组多光照手部对比拍摄 |
| `load_glass_cove` / `glass_cove_all_flight_states` | **PASS** | 琉璃海湾全状态闭环（出发→漫游→云幔揭幕→自动减速→水之传送池） |
| `load_verdant_valley` / `verdant_valley_all_flight_states` | **PASS** | 绿境深谷全状态闭环（出发→峡谷漫游→晨雾揭幕→自动减速→悬浮花毯） |
| `load_lunar_tranquility` / `lunar_tranquility_all_flight_states` | **PASS** | 月面静海全状态闭环（轨道站→环形山漂移→蔚蓝地出→星光保护环） |
| `switch_10x_stability` | **PASS** | 连续切换三张世界 10 次无崩溃无明显内存泄漏（静态内存差值 `+2.28 MB`） |

---

## 二、实机 GPU 性能基准测试（RTX 5060 · Forward+ 高画质）

高画质档位下开启 4096 级联软阴影、SSAO、SSR、体积雾、ACES Filmic 色调映射与 Glow：

| 世界 | 首次加载耗时 | 平均帧时间 | 实测平均帧率 | P95 帧时间 | 显存占用 (VRAM) | 目标达标 (≥60 FPS) |
|---|---:|---:|---:|---:|---:|:---:|
| **01 琉璃海湾 (Glass Cove)** | 1,631 ms | 4.80 ms | **208.3 FPS** | 5.31 ms | 769.3 MB | **远超目标** |
| **02 绿境深谷 (Verdant Valley)** | 1,030 ms | 4.83 ms | **206.9 FPS** | 5.32 ms | 693.7 MB | **远超目标** |
| **03 月面静海 (Lunar Tranquility)** | 418 ms | 4.76 ms | **210.1 FPS** | 5.54 ms | 531.5 MB | **远超目标** |

> 摄影测量原始扫描优化成效：通过 `tools/optimize_photogrammetry_blender.py` 将大型原始网格（如 `coastal_cliff_04` 153 万面、`coastal_cliff_02` 94 万面、`fir_sapling` 43 万面）减面 20–33 倍并清理未引用原始 `.bin`，节省 **409.4 MB** 体积，全项目运行态开放资产总计 **284.46 MB**。

---

## 三、Hand Quality Lab 手部专项对比结论

在 `scenes/player/hand_quality_lab.tscn` 中对比了两套开放授权绑定手部候选（日光、逆光、暗光三组实机渲染图见 `tests/qa_output/qa_hand_lab_*.png`）：

1. **候选 A（最终选用）：Godot XR Tools 高模手套手 (`Hand_Glove_L/R.gltf`, CC0 1.0)**
   - **优点**：左右手 26 根独立五指骨骼语义完整；支持露指战术手套 PBR Albedo / Normal / ORM 贴图，指尖皮肤与关节轮廓清晰；经 Blender 衔接探索服前臂与袖口并封闭肘端后，第一人称边缘过渡自然、无断臂、无穿模、无高光过曝。
2. **候选 B（对比参考）：W3C WebXR Generic Hand (`left.glb` / `right.glb`, W3C License)**
   - **评估**：25 关节解剖结构规范，但为纯白无纹理中性手模且手腕处齐平截断，未达到写实观感门槛，因此作为对照样本留档，最终选用候选 A。

---

## 四、实机截图与录屏交付物

- **35 秒带自然音景完整实机录屏**：`tests/qa_output/SKY_DRIFT_GlassCove_Showcase.mp4`（1600×900, H.264 + AAC 立体声海浪音景，展示琉璃海湾观景舱环顾 → 启程 → 云层漫游 → 第三人称探索者切换 → 保护环减速 → 水之传送池安全承接全闭环）。
- **视觉验收实机截图**（位于 `tests/qa_output/`）：
  - 主界面世界图册：`qa_main_menu.png`
  - 手部实验室多光照对比：`qa_hand_lab_daylight.png` / `qa_hand_lab_backlight.png` / `qa_hand_lab_dark.png`
  - 琉璃海湾：`qa_cove_deck_fp.png` / `qa_cove_flight_fp.png` / `qa_cove_flight_tp.png` / `qa_cove_capture.png`
  - 绿境深谷：`qa_valley_deck_fp.png` / `qa_valley_flight_fp.png` / `qa_valley_flight_tp.png` / `qa_valley_capture.png`
  - 月面静海：`qa_lunar_deck_fp.png` / `qa_lunar_flight_fp.png` / `qa_lunar_flight_tp.png` / `qa_lunar_capture.png`

---

## 五、开放资产许可合规审计

- `ASSET_MANIFEST.csv` 共登记 **80 项** 外部开放资产，全部包含作者、原始链接、许可类型与 SHA-256 哈希。
- 自动化合规脚本 `tools/audit_assets.py` 检查结果：**0 项禁止许可（无 NC/ND/GPL/未知来源）**，所有 `res://` 路径 100% 存在。
- 第三方署名与许可证全文已保存于 `THIRD_PARTY_NOTICES.md` 与 `licenses/` 目录。

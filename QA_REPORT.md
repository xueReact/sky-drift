# SKY DRIFT V5.0 — Live GPU Verification & QA Report

- **Date**: 2026-12-19
- **Engine**: Godot `4.8-stable` (Vulkan 1.4 Forward+)
- **GPU**: NVIDIA GeForce RTX 5060
- **Result**: **10 / 10 PASSED, 0 FAILED**

## Automated Assertions

| Check | Status | Details |
| :--- | :---: | :--- |
| `four_hand_painted_worlds_loaded` | PASS | `count=4` |
| `four_world_ids_ordered` | PASS | `["glass_cove", "neon_city", "cloud_citadel", "aurora_fjord"]` |
| `reject_unsafe_manifest` | PASS | Manifest with `safety_required = false` rejected |
| `enter_glass_cove` | PASS | `142 ms` load time |
| `true_26frame_character_animations` | PASS | `walk=8, freefall=6, paraglider=6, swim=6` |
| `walk_animation_playing` | PASS | Active mid-stride frame advance (`frame=4`) |
| `paraglider_animation_playing` | PASS | Active canopy billow & leg sway (`frame=2`) |
| `cloud_citadel_elastic_bounce` | PASS | Weightless Cloud-Sea rebound (`state=CLOUD_SURF`) |
| `aurora_underwater_breaststroke_swim` | PASS | Safe water entry + active 6-frame breaststroke (`anim=swim`) |
| `perf_v5_silky_above_120fps` | PASS | **151.5 FPS** (`6.60 ms` avg frame, **67 MB VRAM**) |

## Visual & Motion Deliverables Verified

1. `tests/qa_output/v5_01_glass_cove_walk.png` — Mid-stride walk frame + Atelier Flight HUD & gold AltitudeCompass
2. `tests/qa_output/v5_02_neon_city_rooftop.png` — Rain-soaked shrine torii rooftop + live diagonal anime rain shader
3. `tests/qa_output/v5_03_neon_city_flight_canal.png` — Animated silk paraglider soaring above organic liquid neon mirror canal
4. `tests/qa_output/v5_04_cloud_citadel_sakura.png` — Floating Laputa sky-islands, misty waterfalls, sakura petals & paraglider
5. `tests/qa_output/v5_05_cloud_citadel_bounce.png` — Volumetric rose-gold/lavender Cloud-Sea elastic rebound
6. `tests/qa_output/v5_06_aurora_fjord_cliff.png` — Live 3-curtain sweeping Aurora Borealis silk shader + starfield
7. `tests/qa_output/v5_07_aurora_underwater_swim.png` — Active breaststroke swim among bioluminescent jellyfish & sunken arches
8. `tests/qa_output/v5_08_atelier_main_menu_4worlds.png` — Atelier art-book main menu framing the live animated world + 4 fresh gallery thumbnails
9. `tests/qa_output/SKY_DRIFT_V5_2D_4Worlds.mp4` — 28-second 24fps 4-world showcase recording

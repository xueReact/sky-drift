# SKY DRIFT 云端漫游 — V4.0 Hand-Painted 2D Edition QA Report

**Engine**: Godot `4.8-stable` (Vulkan 1.4.341 Forward+) on Windows 11 · **GPU**: NVIDIA GeForce RTX 5060  
**Art Direction**: Hand-Painted Studio Ghibli × GRIS × Alto's Odyssey Watercolor & Gouache 2D  
**Status**: **5 / 5 Automated Checks PASSED · 0 Failed · 0 Script/Shader Errors**

---

## 1. Performance & Quality Benchmarks

| Metric | Measured Result |
|---|---|
| World Load Time (Live Title Diorama) | **119 ms** |
| Gameplay Frame Rate (1920×1080) | **154.2 FPS** (`6.49 ms/frame`) |
| VRAM Usage | **45 MB** |
| Floating Torus Rings | **0** |
| Water Entry Safety | **PASS** (smooth aerodynamic cushion + splash crown + underwater swim to `y = 263.5`) |
| Alpha Cutout Proof (`v4_cutout_proof.png`) | **PASS** (2D connected-component extraction + white-halo color decontamination; zero edge halos) |

---

## 2. Verified Visual Evidence (`tests/qa_output/`)

1. `v4_cutout_proof.png` — Dark-navy verification sheet proving zero white halos across all 9 extracted sprites
2. `v4_01_live_title_day.png` — Live Animated Sunlit Day Title Diorama
3. `v4_02_live_title_sunset.png` — Live Golden-Hour Sunset Title Diorama
4. `v4_03_live_title_night.png` — Live Starlit Aurora Night Title Diorama
5. `v4_04_cliff_plank_walk.png` — Walking out onto the cantilevered weathered wooden cliff plank
6. `v4_05_freefall_clouds.png` — Freefall dive with Verlet-physics flowing coral-red scarf & soaring seagulls
7. `v4_06_paraglider_cove.png` — Soaring under the hand-painted coral & ocean-blue silk Paraglider over Glass Cove
8. `v4_07_underwater_sanctuary.png` — Sunlit underwater swim through sunken mossy stone arches, pulsing jellyfish & reef fish
9. `v4_08_underwater_night_jellyfish.png` — Night underwater exploration with shimmering sunbeams, jellyfish & bobbing tall ships above
10. `SKY_DRIFT_V4_2D_GlassCove.mp4` — 24-second Continuous Hand-Painted 2D Gameplay Showcase Video

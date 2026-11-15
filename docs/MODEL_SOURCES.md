# THE UNCLE — Sourced CC0 3D Model Records (PACKAGE D2)

This document tracks all external CC0 / Public Domain 3D models sourced for **THE UNCLE** (Pakistani PS1-style psychological horror game for Android). All assets are saved under `TheUncle_Assets/Sourced_CC0/` outside the game project directory.

## Verified Sourced Models (CC0 / Public Domain)

| Name | Folder | Source URL | Author | Licence | Triangle Count | Notes |
|---|---|---|---|---|---|---|
| Ceiling Fan | `Sourced_CC0/ceiling_fan/` | [Poly Pizza: Ceiling Fan](https://poly.pizza/m/6UCDIZTNn3) | Kenney | CC0 1.0 Universal | 428 | 3-blade curved ceiling fan from Kenney Furniture Kit. Low-poly, vertex-palette PSX style. |
| Plastic Monobloc Chair | `Sourced_CC0/plastic_chair/` | [Poly Haven: Plastic Monobloc Chair 01](https://polyhaven.com/a/plastic_monobloc_chair_01) | Kuutti Siitonen | CC0 1.0 Universal | 3,356 | Iconic ubiquitous Pakistani white plastic chair. Textures resized to 256x256 px. Exported as self-contained `.glb` + source `.gltf`. |
| Prayer Mat Base (Quaternius) | `Sourced_CC0/prayer_mat/` | [Poly Pizza: Rug](https://poly.pizza/m/7H5qKjuxVY) | Quaternius | CC0 1.0 Universal | 108 | Low-poly rectangular rug mesh; ideal base for applying 256px Janamaz (prayer mat) mihrab/arch texture. |
| Prayer Mat Base (Kenney) | `Sourced_CC0/prayer_mat/` | [Poly Pizza: Rug Rectangle](https://poly.pizza/m/FiyXx0J6VB) | Kenney | CC0 1.0 Universal | 56 | Ultra-low-poly flat rug base. |
| Tabletop Gas Hob | `Sourced_CC0/gas_hob/` | [Poly Pizza: Stovetop](https://poly.pizza/m/44a0a483-7e90-4045-b331-340be8eb0345) | MilkAndBanana | CC0 1.0 Universal | 392 | Two-burner tabletop gas stove with control knobs, typical of Pakistani middle-class kitchens. |
| Fluorescent Tube Light Fitting | `Sourced_CC0/tube_light/` | [Poly Pizza: Light Ceiling Single](https://poly.pizza/m/2cc064fb-2b1b-4269-9007-473dfe78bffc) | Quaternius | CC0 1.0 Universal | 232 | Ceiling/wall batten fluorescent tube fixture, ubiquitous in Pakistani houses. |

---

## Status of Priority Items Requested

| Requested Item | Status | Sourcing Findings & Reason |
|---|---|---|
| **Ceiling Fan** | **FOUND & SOURCED** | Kenney 3-blade low-poly ceiling fan (`ceiling_fan.glb`, 428 tris, CC0 1.0). |
| **Monobloc Plastic Chair** | **FOUND & SOURCED** | Poly Haven white plastic chair (`plastic_monobloc_chair_01.glb`, 3,356 tris, CC0 1.0, 256px textures). |
| **Prayer Mat (Janamaz)** | **BASE MESH SOURCED** | Geometric rectangular floor mesh sourced from Quaternius (108 tris) and Kenney (56 tris), CC0 1.0. A dedicated 3D model with cultural Islamic prayer arch/fringe motifs under strict CC0 does not exist on public repositories; applying a 256px texture to this mesh is recommended. |
| **Water Cooler** (tabletop push-tap) | **NOT FOUND (CC0)** | Traditional Pakistani cylindrical plastic cooler with red push-button tap (Rahbar/Master type) does not exist under CC0. Models on Sketchfab and Google Poly are CC-BY (require attribution) or paid. Per package rules, no fake primitive was created. |
| **Gas Room Heater** | **NOT FOUND (CC0)** | Pakistani sheet-metal gas room heater with ceramic honeycombs and red rubber hose is regionally unique. No CC0 public domain model exists. (Kenney space heater is a generic electric radiator, not a gas heater). |
| **Charpai** (woven rope cot) | **NOT FOUND (CC0)** | Traditional South Asian woven string cot (charpoy/khatia) is available only under CC-BY on Sketchfab (e.g. models by 00amza and nayan pachori), but 0 models exist under CC0/Public Domain. |
| **Rehal** (Quran folding stand) | **NOT FOUND (CC0)** | Traditional X-folding wooden scripture stand exists only as CC-BY, CC-BY-NC (Non-Commercial, invalid for paid games), or paid assets ($5–$20) on 3D marketplaces. |

---

## Summary of Directory Layout

```
TheUncle_Assets/Sourced_CC0/
├── ceiling_fan/
│   ├── ceiling_fan.glb          (428 tris, CC0)
│   └── licence.txt
├── plastic_chair/
│   ├── plastic_monobloc_chair_01.glb   (3,356 tris, CC0, embedded 256px textures)
│   ├── plastic_monobloc_chair_01.gltf
│   ├── plastic_monobloc_chair_01.bin
│   ├── textures/                       (diffuse, arm, normal downscaled to 256x256)
│   └── licence.txt
├── prayer_mat/
│   ├── prayer_mat_base_quaternius.glb  (108 tris, CC0)
│   ├── prayer_mat_base_kenney.glb      (56 tris, CC0)
│   └── licence.txt
├── gas_hob/
│   ├── tabletop_gas_hob.glb     (392 tris, CC0)
│   └── licence.txt
├── tube_light/
│   ├── fluorescent_tube_fitting.glb (232 tris, CC0)
│   └── licence.txt
├── charpai/
│   └── README.txt               (Explanation of CC0 absence & CC-BY alternatives)
├── gas_heater/
│   └── README.txt               (Explanation of CC0 absence & alternatives)
├── water_cooler/
│   └── README.txt               (Explanation of CC0 absence & CC-BY alternatives)
└── rehal/
    └── README.txt               (Explanation of CC0 absence & licensing limits)
```

# YouTD2 2D → 3D 转换：目的与进度

> 最后更新：2026-12-09  
> 工作仓库（fork）：https://github.com/maxwellDoge/youtd2  
> 上游源码（只读）：https://github.com/Praytic/youtd2  

---

## 1. 目的

把 YouTD2 从 **2D 等距（isometric）Godot 表现层** 改为 **真 3D 表现**，同时：

- **保留** 原有 WC3 逻辑坐标系与玩法逻辑（`Vector3` WC3 语义不变）
- **不改** 资源对外路径（`res://...` 尽量同名同路径）
- 用占位模型先跑通完整流程，后续可替换美术：
  - 地块 → 立方体（GridMap / Mesh）
  - 塔 → 球体（约 693 个塔场景）
  - 怪物 → 胶囊体
  - 投射物 / 特效 / 闪电 → 保持原路径的 3D 占位

**明确不做的事：**

- 不同步、不提交 `GoogleDrivefolder`（本地大资源目录）
- **不向** 上游 `Praytic/youtd2` 推送，避免污染原仓库

---

## 2. 远程与分支约定

| Remote   | URL                                      | 用途                         |
|----------|------------------------------------------|------------------------------|
| `origin` | `https://github.com/maxwellDoge/youtd2.git` | 自己的 fork（推送目标）     |
| `maxwell`| `https://github.com/maxwellDoge/youtd2.git` | 同上，显式别名               |
| `upstream` | `https://github.com/Praytic/youtd2.git`  | 上游；**push 已禁用**        |

`upstream` 的 push URL 设为 `DISABLE_PUSH_TO_UPSTREAM`，防止误推源码仓。

主要分支：

| 分支                     | 状态 |
|--------------------------|------|
| `feature/3d-conversion`  | 3D 转换功能分支，已推送到 fork |
| `main`（fork）           | 已合并 `feature/3d-conversion` |

关键提交：

- `318fceb62` — Convert YouTD2 presentation layer from 2D isometric to 3D.
- `2af1e00f7` — Merge branch `feature/3d-conversion` into `main`（含冲突解决）

合并冲突处理（`src/actions/action_build_tower.gd`）：

- 保留 `main` 的 UID / desync-debug 日志
- 采用 3D 侧的 `VectorUtils.snap_wc3_to_buildable_pos(mouse_pos)`（不再走 canvas 吸附）

---

## 3. 已完成工作

### 坐标与工具

- [x] `VectorUtils` / `Constants`：WC3 ↔ World3D 换算（`TILE_SIZE_WC3 = 128`）
- [x] 鼠标射线拾取（替代 canvas 鼠标坐标 API）
- [x] 清理/替换残留的 2D canvas API 调用点

### 场景与地图

- [x] `game_scene` 切到 3D 世界、Camera3D、灯光
- [x] 地图转换工具：GridMap 方块、BuildableArea、Path3D
- [x] `camera_controller` / camera origin 改为 Camera3D

### 单位与交互

- [x] Unit / Tower / Creep / Corpse / ItemDrop / DummyUnit / Projectile → Node3D
- [x] 选中环、描边（SelectionOutline3D）、Area3D 悬停
- [x] 3D 血条/蓝条、Label3D 飘字
- [x] Tint3D 等替代 modulate 链路中的必要部分

### 占位资源生成

- [x] 工具目录：`tools/3d_conversion/`
  - `build_map_scenes.py`
  - `generate_placeholders.py`
  - `extract_2d_data.gd` / `check_map.gd` 等
- [x] 约 693 塔球体、Creep 胶囊、投射物/特效/闪电占位（路径保持）

### 特效与输入

- [x] effects_container / effect / interpolated_sprite / range 指示等适配 3D
- [x] 选单位、建造预览、点选施法、物品拖拽、dev 命令改 3D 射线

### 仓库与忽略规则

- [x] `.gitignore` 已忽略 `/GoogleDrivefolder`
- [x] 功能分支与 `main` 已同步到 **自己的 fork**（非上游）

---

## 4. 当前进度快照

| 项 | 状态 |
|----|------|
| 表现层 2D→3D 主体改造 | **完成** |
| 占位模型批量生成 | **完成** |
| 本地合并进 `main` | **完成**（`2af1e00f7`） |
| 推送到 `maxwellDoge/youtd2` | **完成**（fork 的 `main` / `feature/3d-conversion`） |
| 推送到上游 Praytic | **禁止 / 未做** |
| 真实美术替换占位 | **未开始** |
| 完整玩法回归测试 | **部分**（曾用 Godot 4.3 headless/本地验证，需继续人工玩测） |

本地 Godot 可执行文件参考路径：

`D:\godot\GodotExe\Godot_v4.3-stable_win64*.exe`

---

## 5. 后续跟进清单

### 高优先

1. **实机玩测核心循环**：开局 → 造塔 → 出怪 → 攻击/投射物/特效 → 选中/UI
2. **扫残留 2D API**：`Node2D` / `z_index` / `modulate` / canvas 鼠标等是否还有漏网
3. **建造与占地**：`BuildableArea` / `BuildSpace` / 预览吸附在 3D 下是否稳定
4. **相机手感**：缩放、旋转、边界、UI 遮挡射线

### 中优先

5. 用正式模型替换塔/怪/地块占位（保持场景名与 `res://` 路径）
6. 特效与闪电的视觉质量（当前为功能占位）
7. 性能：大量 MeshInstance3D / 特效实例时的开销

### 仓库维护

8. 继续只向 `maxwell` / `origin`（fork）推送；拉取上游用 `git fetch upstream`
9. 勿提交 `GoogleDrivefolder`
10. 设备码/OAuth 登录后若 token 曾出现在日志，可到 GitHub → Settings → Applications 撤销并重登

---

## 6. 关键路径速查

```
tools/3d_conversion/          # 转换与占位生成脚本
src/singletons/vector_utils.gd
src/unit/unit.gd
src/unit/tint_3d.gd
src/unit/selection_outline_3d.gd
src/unit/bar_3d.gd
src/game_scene/
src/map/buildable_area.gd
.gitignore                    # 含 /GoogleDrivefolder
```

---

## 7. 备注

- 世界坐标约定：`world = Vector3(wc3.x, wc3.z, wc3.y) / TILE_SIZE_WC3`
- 占位阶段目标是「能跑、可测、路径稳定」，不是最终美术表现
- 本文档仅用于个人 fork 上的进度跟踪，不代表上游项目路线

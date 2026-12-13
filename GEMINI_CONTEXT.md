# MAD KITCHEN (Little Kitchen Theft) — Tài Liệu Ngữ Cảnh Toàn Dự Án (Dành Cho Gemini Web)

> **Mục đích file này:** Cung cấp toàn bộ kiến trúc, quy ước kỹ thuật, danh sách tính năng, thông số cân bằng (`@export`), Input Map, Physics Layers và cấu trúc thư mục hiện tại của dự án để bạn có thể upload thẳng lên **Gemini Web** làm ngữ cảnh (context) khi thảo luận thiết kế, cân bằng gameplay hoặc viết thêm tính năng mới.

- **Engine / Ngôn ngữ:** Godot `4.6.2` (GDScript, renderer `Forward Plus`)
- **Thể loại:** Stealth / Explore / Puzzle — Môi trường 3D tỷ lệ khổng lồ + Nhân vật 2D Paper-3D Billboard (`512px`)
- **Trạng thái codebase:** Dựa trên commit `67ba177` (bao gồm cập nhật `09bd505` về Blackout/crouch) cộng với bản mở rộng **Map 3 Tầng & Gameplay Stealth-Puzzle Toàn Diện** (đã kiểm thử Godot Headless `res://tests/run_all_tests.gd`: **65/65 PASS**).

---

## 1. Ràng Buộc Bảo Toàn & Quy Ước Kỹ Thuật Cốt Lõi

1. **Bảo toàn 100% Art & Camera:**
   - Giữ nguyên bộ sprite 2D `512px` của Đầu bếp (`ChefBillboard.gd`) và Chuột (`Billboard8Dir.gd`) trong `project/assets/sprites/`.
   - Giữ nguyên phong cách gỗ hổ phách (*Ratatouille × Bendy*), hạt bụi vàng (`GoldenDustMotes.gd`), đồ bếp procedural (`KitchenEnvironmentDressing.gd`), xoay camera *Roblox Drag*, làm mượt hàm mũ, rung **Trauma²** và **Hit-stop** (`CameraRig.gd`).
2. **Tách biệt Input Map (`project/project.godot`):**
   - `move_forward` / `move_back` / `move_left` / `move_right`: `W / S / A / D`
   - `jump`: `Space`
   - `crouch`: **`Shift` hoặc `C`** *(cúi người / đi chậm lén lút / chui gầm & hầm chuột)*
   - `sprint`: **`Ctrl`** *(chạy nhanh, tốn stamina và gây ồn)*
   - `interact`: **`[E]`** — **Dành riêng cho cơ chế claim/giải đố sẵn có**: nhặt đồ kệ cao (`HighShelfLoot`), gạt Cầu dao tổng, nhặt Chìa khóa đồng, mở khóa Lồng Phô Mai (`HelloNeighborPuzzleSystem`), gặm dây công tắc đèn (`ElectricalWire`).
   - `env_interact`: **`[Q]`** — **Dành riêng cho toàn bộ tương tác mở rộng**: kích hoạt Đồng hồ hẹn giờ (`KitchenTimer`), Kéo/Buông Phô Mai Hoàng Gia (`HeavyFoodItem`), Mở/Đóng Giấy Note (`NoteItem` / `NoteViewerUI`), **Giữ `[Q]`** gặm dây lưới Ống Thông Gió (`Chewable`), Thoát màn (`EscapeZone`).
   - `drag`: `F` hoặc `Chuột phải` (xoay camera *Roblox Drag* / buông nhanh đồ nặng đang kéo).
   - `pause`: `Esc`
   - **Phím Debug:** `F2` (Camera toàn cảnh từ trên cao), `F3` (Bảng Debug thông số), `F4` (Vẽ tầm nhìn/âm thanh/hầm/bẫy 3D), `M` (Minimap lưới A\* 2D).
3. **Physics Layers (`project/project.godot`):**
   - **Layer 1 (`World`)**: Sàn, tường, bàn bếp, tủ, vách chắn, vật cản tĩnh.
   - **Layer 2 (`Player`)**: `MousePlayer` (`MouseController`).
   - **Layer 3 (`Enemy`)**: `ChefAI` (`ChefController`).
   - **Layer 4 (`Interactable`)**: Đồ ăn, dây điện leo, đồng hồ, bẫy chuột, giấy note, ống thông gió, vùng tập kết, lối thoát.
   - **Layer 5 (`LowGap`)**: `HideZone` (gầm bàn/tủ và hầm chuột — giá trị bit `16`).
   - **Layer 6 (`CameraIgnore`)**: Vật thể nhỏ không làm `SpringArm3D` giật lùi (giá trị bit `32`).

---

## 2. Hệ Thống Autoload & Điều Phối Chính

1. **`GameManager.gd` (`res://scripts/autoload/GameManager.gd`):**
   - Enum `GameState`: `PLAYING`, `PAUSED`, `STRUGGLING`, `DEAD`, `ESCAPED`.
   - Quản lý: `food_count`, `carried_weight`, `good_ending_food_quota = 5`, `royal_cheese_secured`, `blackout_count`, `notes_read_count`, `read_note_ids`, `active_ending_id`, `first_death_hint_shown` (giữ trong phiên chơi), `death_count`, `grab_count_in_run`, `survival_time`.
   - Hàm quan trọng: `add_food()`, `secure_royal_cheese()` (cộng điểm an toàn không tăng trọng lượng mang theo), `mark_note_read()`, `start_struggle()`, `finish_struggle_escaped()`, `trigger_player_death()`, `trigger_escape(is_secret_exit, incident_count)`, `hit_stop()`, `reset_run(reload_scene)`.
2. **`SoundEventBus.gd` (`res://scripts/autoload/SoundEventBus.gd`):**
   - Signal trung tâm: `sound_emitted(origin: Vector3, radius: float, loudness: float, source_tag: String)`.
   - Các `source_tag` chính đang sử dụng: `mouse_walk`, `mouse_sprint`, `mouse_crouch`, `mouse_climb`, `mouse_high_fall`, `creaky_wood`, `heavy_drag`, `prop_crash`, `breaker_clack`, `kitchen_timer`, `mouse_trap_snap`, `mouse_trap_disarm`, `chew_vent`, `wire_chew`, `wire_spark`, `wire_distraction`, `chef_door`.
3. **`TimeManager.gd` (`res://scripts/autoload/TimeManager.gd`):**
   - Đồng hồ chu kỳ `cycle_duration_seconds = 180.0` phục vụ lịch trình tuần tra của Đầu bếp.
4. **`Main.gd` (`res://scripts/main/Main.gd`):**
   - Kết nối `MouseController`, `ChefController`, `ChefSuspicion`, `PrototypeHUD`, `StruggleOverlay`, `DeathMenu`, `NoteViewerUI`, `EndingScreen`, `AtmosphereDarknessController`, `HelloNeighborPuzzleSystem`, `GoldenDustMotes`, `DebugVisionDrawer` và các node sinh ra từ `LevelExpansionBuilder`.

---

## 3. Danh Sách Chi Tiết Tính Năng Hiện Có

### 3.1. Nhân Vật Chuột & Camera (`MouseController.gd`, `CameraRig.gd`, `StruggleOverlay.gd`)
- **Di chuyển & Stamina:** `walk_speed = 2.4`, `sprint_speed = 4.2`, `crouch_speed = 1.6`, `jump_velocity = 4.6`, `sprint_stamina = 20.0`.
- **Leo trèo & Cân nặng:** Leo dây điện dọc (`ClimbableWire`), đi trên cầu dây võng (`ElectricalWire`), đẩy đồ vật `RigidBody3D` (`push_prop_force = 2.8`).
- **Kéo đồ nặng (`DRAGGING`):** Khi kéo `HeavyFoodItem` bằng `[Q]`, tốc độ giảm còn `drag_speed_multiplier = 0.60` (-40%), khóa nhảy/chạy nhanh/cúi/leo dây, phát `heavy_drag` mỗi `0.50s` (`radius = 7.5`, `loudness = 2.2`), buông ngay bằng `[Q]` hoặc `Chuột phải`.
- **Rơi từ tầng cao:** Rơi với độ cao `>= high_fall_height_threshold` (`1.5m`) hoặc vận tốc chạm đất `>= 5.8` phát `mouse_high_fall` (`radius = 14.0`, `loudness = 3.0`) và rung camera (`0.35`).
- **Giãy giụa WASD (`StruggleOverlay.gd`):** Bấm luân phiên `W/A/S/D` để thoát khi bị Đầu bếp tóm; độ khó tăng theo số lần bị tóm (`max_escapable_grabs = 3`), trọng lượng mang theo và thể lực còn lại.
- **Camera (`CameraRig.gd`):** 4 chế độ (`MOUSE_ORBIT` / Roblox Drag, `SMOOTH_TURN`, `FIXED_45_DELAY`, `AUTO_FIX`), làm mờ vật cản giữa camera và chuột, rung **Trauma²** và **Hit-stop**.

### 3.2. Bản Đồ 3 Tầng, Lỗ Chuột & Bề Mặt (`Kitchen_Greybox.tscn`, `LevelExpansionBuilder.gd`)
- **4 Phòng:** Nhà bếp (`Room_Kitchen`), Nhà ăn (`Room_Dining`), Phòng khách (`Room_Living`), Nhà tắm (`Room_Bathroom`) nối qua `RoomDoor` tự động mở cho Đầu bếp và có khe dưới cho chuột chui.
- **Tầng 1 — Tầng Chuột (`y = 0.0m – 0.35m`):**
  - **4 tuyến `MouseHoleTunnel`:**
    1. `Tunnel_Kitchen_Living`: Bếp ĐN ↔ xuyên tường Phòng khách (hướng tới Chìa khóa đồng), có nhánh rẽ.
    2. `Tunnel_Breaker_Escape`: Góc Cầu dao ↔ khe sau Tủ lạnh ↔ Quầy Tây, có nhánh rẽ.
    3. `Tunnel_Kitchen_StoveSink`: Chạy dọc sau chân quầy Bắc từ Cầu dao qua Bếp gas/Bồn rửa sang lỗ chuột Nhà ăn.
    4. `Tunnel_Dining_Living_Link`: Nối Nhà ăn ↔ Phòng khách, có nhánh rẽ.
  - Khi chuột chui vào `MouseHoleTunnel`, Đầu bếp không thể đi lọt hoặc nhìn thấy, và `VirtualMouse.stop_at_tunnel_entrance()` ngắt bám đuổi thẳng hàng.
  - **2 loại `HideZone`:**
    - `SHALLOW` (gầm Đảo bếp, Bàn ăn, kệ TV, quầy Bắc): chui nhanh, không giảm tốc độ, có thể bị Đầu bếp cúi soi/vồ trúng.
    - `DEEP_L_HIDE` (gầm quầy Tây, Sofa, Booth Nhà ăn, Bồn tắm): có vách chắn tầm nhìn vật lý (`DeepHideBaffles`) chặn tia nhìn khi Đầu bếp soi từ ngoài; tốc độ bên trong `0.72x`.
- **Tầng 2 — Tầng Trung (`y = 0.8m – 1.2m`):** Đảo bếp trung tâm thông thoáng (không có gầm sâu sát chân đảo bếp) + các cụm `PushableProp` sát mép Đảo bếp, quầy Bắc, quầy Tây và bàn ăn để đẩy rơi dụ Đầu bếp.
- **Tầng 3 — Tầng Cao (`y = 2.0m+`):** Dây điện leo cạnh Tủ lạnh (`FridgeClimbWire`) → nóc Tủ lạnh → nóc tủ trên phía Bắc → cầu nối qua Range Hood → bệ Ống thông gió (`-3.4, 2.08, -8.58`) → cầu ống đồng nối tới Giá treo nồi trên cao (`-5.0, 2.46, -3.8`) → kệ gia vị phía Tây. Gắn `DetectionZone` lộ thiên cao (`detection_multiplier = 2.3`, `base_detection_percent = 25.0`).
- **Bề mặt (`SurfaceZone.gd`) & Tạp âm nền (`AmbientNoiseZone.gd`):**
  - `CARPET` (Thảm Phòng khách): `noise_multiplier = 0.55` (-45% độ ồn bước chân).
  - `CREAKY_WOOD` (Ván sàn Phòng khách): phát tiếng `creaky_wood` (`radius = 12.0`, `loudness = 2.6`) khi đi bộ/chạy; **cúi người (`crouch`) để đi qua không phát tiếng**.
  - `PUDDLE` (Vũng nước dưới bồn rửa): `speed_multiplier = 0.75` (-25% tốc độ), `noise_multiplier = 1.45`.
  - `Ambient_BoilingPot` (Nồi nước sôi trên bếp gas): `masking_radius = 3.0m`, `noise_mask_multiplier = 0.50` (-50% độ ồn & bán kính âm thanh phát ra trong vùng), kèm hiệu ứng hơi nước.

### 3.3. AI Ông Đầu Bếp OOP (`ChefController.gd`, `ChefSuspicion.gd`, `VirtualMouse.gd`, `ChefGridPathfinder.gd`)
- **Kiến trúc OOP (`project/scripts/ai/states/`):**
  - `ChefPatrolState` (`PATROL`), `ChefChaseState` (`CHASE`), `ChefPredictConfusedState` (`SEARCH` / `CROSS_ROOM_SEARCH`), `ChefCatchState` (`GRAB_ATTEMPT` / `CHECK_HIDESPOT` / `HOLDING_PLAYER`), `ChefCooldownCurseState` (`COOLDOWN_CURSE`), `ChefTrapAmbushState` (`TRAP_AMBUSH`), cùng `ChefChaseSkillTree.gd` và `ChefPredictionSkillTree.gd`.
- **Tìm đường & Theo dõi:**
  - `ChefGridPathfinder`: lưới `AStarGrid2D` ô `0.5m`, tự quét vật cản Layer 1 và mở thông qua `RoomDoor`.
  - `VirtualMouse`: đồng bộ khi thấy chuột thật, tách ra chạy dự đoán tối đa `10s` khi mất dấu, dừng khi chuột vào `MouseHoleTunnel`, và bị điều hướng tới nguồn phát âm thanh lớn (`prop_crash`, `breaker_clack`, `kitchen_timer`, `mouse_trap_snap`, `mouse_trap_disarm`, `mouse_high_fall`).
- **Chỉ số AI chính:** `walk_speed = 2.45`, `run_speed = 4.65`, `vision_range = 10.5m`, `vision_fov_deg = 115°`, `grab_effective_reach = 1.95m`.
- **Suy giảm thính giác & Nghe xuyên tường (`ChefSuspicion.gd`):** Phân vùng nghe gần/xa, giảm âm khi bị tường chắn (`wall_occlusion_hearing_multiplier = 0.55`).

### 3.4. Giải Đố 2 Lớp, Blackout Chiến Thuật, Đồng Hồ & Bẫy Chuột
- **Lồng Phô Mai Hoàng Gia (`HelloNeighborPuzzleSystem.gd`):**
  1. Đẩy thùng gỗ kê chân dưới Cầu dao tổng tường Bắc để nhảy lên gạt cầu dao (`[E]`).
  2. Lấy Chìa khóa đồng ở Phòng khách (`[E]`).
  3. Mở Lồng trên Đảo bếp (`[E]`) để sinh ra `HeavyFoodItem` (Phô Mai Hoàng Gia), sau đó dùng `[Q]` kéo về `StashZone` cạnh cửa sau để chốt `+3` thức ăn (`royal_cheese_secured = true`).
- **Blackout chiến thuật (`AtmosphereDarknessController.gd` + `ChefController.gd`):**
  - Khi gạt cầu dao ngắt điện: toàn bộ đèn phòng/đèn thả tắt gần hết, chỉ còn tầm nhìn đêm yếu của chuột (`MouseNightVisionLight`) và các nguồn sáng sót lại (`residual_light_source` như lửa bếp gas, khe cửa sau).
  - Tầm nhìn Đầu bếp giảm từ `10.5m` xuống `blackout_vision_range = 3.8m` (tăng lại `blackout_lit_vision_range = 8.5m` nếu chuột đứng trong vùng `residual_light_source`).
  - Độ nhạy thính giác của Đầu bếp tăng lên `blackout_hearing_multiplier = 1.3` (+30%).
  - Đầu bếp tự đi tới cầu dao để bật lại điện; từ lần ngắt điện thứ 2 trở đi (`blackout_escalation_threshold = 2`), Đầu bếp chuyển sang `TRAP_AMBUSH` để rình và đặt bẫy chuột quanh góc bếp.
- **Đồng hồ hẹn giờ (`KitchenTimer.gd`):** 2 chiếc đặt trên Quầy Tây và Bàn Ăn; bấm `[Q]` đếm ngược `5.0s`, sau đó reo `3.0s` (`ring_noise_radius = 20.0`, `ring_loudness = 3.0`) hút `VirtualMouse` & Đầu bếp.
- **Bẫy chuột vật lý (`MouseTrapProp.gd`):** Đặt bởi `TRAP_AMBUSH` (tối đa `max_active_traps = 2`), có ánh sáng kim loại phản chiếu mờ giữ sáng cả khi mất điện. Chuột giẫm vào bị giữ chân `1.1s` + làm chậm `2.5s` (`0.45x`) + phát `mouse_trap_snap` (`radius = 22.0`); **đẩy `PushableProp` vào bẫy giúp phá bẫy an toàn** (`mouse_trap_disarm`).

### 3.5. Manh Mối, Nghe Lén, 2 Lối Thoát & Ending
- **Nghe lén (`COOLDOWN_CURSE`):** Khi Đầu bếp lẩm bẩm trong `eavesdrop_radius = 6.5m`, `PrototypeHUD` hiện phụ đề fade mượt ở góc dưới màn hình chứa manh mối thực tế.
- **3 Giấy Note (`NoteItem.gd` + `NoteViewerUI.tscn`):** Đặt tại Tủ lạnh, Bàn Phòng khách và Góc Cầu dao; bấm `[Q]` mở đọc, bấm `[Q]` hoặc `Esc` để đóng.
- **2 Lối thoát (`Chewable.gd`, `EscapeZone.gd`, `EndingScreen.tscn`):**
  - *Khe cửa sau (Tầng sàn, mở sẵn):* Nhấn `[Q]` thoát ngay → nếu chưa bảo toàn Phô Mai Hoàng Gia hoặc chưa đủ `5` thức ăn hoặc đi cửa sau → **Bad Ending**.
  - *Ống thông gió trên cao (`y >= 2.0m`):* Leo lên giữ `[Q]` trong `chew_duration = 3.5s` để gặm đứt dây lưới, rồi nhấn `[Q]` thoát khi đã bảo toàn Phô Mai Hoàng Gia và có `>= 5` thức ăn → **Good / True Ending**.
- **Onboarding lần chết đầu tiên (`DeathMenu.gd`):** Lần chết đầu tiên trong phiên chơi hiển thị dòng gợi ý tìm Note lịch trình trước Tủ lạnh, tận dụng Cầu dao và Lỗ chuột.

---

## 4. Cấu Trúc Thư Mục Dự Án

```text
Little-Kitchen-Theft/
├── README.md
├── GEMINI_CONTEXT.md                     # File ngữ cảnh này (upload lên Gemini Web)
├── PLAN.md
└── project/
    ├── project.godot                     # Input Map, Autoloads, Physics Layers
    ├── assets/sprites/                   # Sprite 2D 512px của Chuột & Đầu bếp
    ├── scenes/
    │   ├── main/Main.tscn
    │   ├── levels/Kitchen_Greybox.tscn
    │   ├── player/MousePlayer.tscn
    │   ├── ai/ChefAI.tscn
    │   ├── props/                        # HideZone.tscn, RoomDoor.tscn, ElectricalWire.tscn
    │   └── ui/                           # PrototypeHUD, StruggleOverlay, DeathMenu, NoteViewerUI, EndingScreen
    ├── scripts/
    │   ├── autoload/                     # GameManager.gd, SoundEventBus.gd, TimeManager.gd
    │   ├── player/                       # MouseController.gd, CameraRig.gd, Billboard8Dir.gd
    │   ├── ai/                           # ChefController.gd, VirtualMouse.gd, ChefSuspicion.gd, ChefGridPathfinder.gd, states/*.gd
    │   ├── interactables/                # HelloNeighborPuzzleSystem, PushableProp, HeavyFoodItem, StashZone, KitchenTimer, MouseTrapProp, MouseHoleTunnel, SurfaceZone, AmbientNoiseZone, NoteItem, Chewable, EscapeZone, HideZone, ClimbableWire, DetectionZone, HighShelfLoot, ElectricalWire, RoomDoor, RoomZone
    │   ├── main/                         # Main.gd, LevelExpansionBuilder.gd, KitchenEnvironmentDressing.gd, AtmosphereDarknessController.gd, GoldenDustMotes.gd
    │   └── ui/                           # PrototypeHUD, DebugGridMinimap, DebugVisionDrawer, NoteViewerUI, EndingScreen, DeathMenu, StruggleOverlay
    └── tests/
        └── run_all_tests.gd              # Bộ test tích hợp & hồi quy Godot Headless (65 assertions)
```

---

## 5. Lệnh Kiểm Thử Nhanh (Godot Headless CLI)

```powershell
# Import & kiểm tra parse toàn bộ project
Godot_v4.6.2-stable_mono_win64_console.exe --headless --path project --import --quit

# Chạy thử Main.tscn không lỗi runtime
Godot_v4.6.2-stable_mono_win64_console.exe --headless --path project --quit-after 30

# Chạy toàn bộ bộ test tích hợp (65 test cases)
Godot_v4.6.2-stable_mono_win64_console.exe --headless --path project -s res://tests/run_all_tests.gd
```

---

## 6. Ghi Chú Khi Làm Việc Với Gemini Web

Khi đưa file này lên Gemini Web để nhờ thiết kế thêm màn chơi, cân bằng thông số hoặc viết tính năng mới, hãy nhắc Gemini:
1. **Không sửa đổi** các file sprite 512px (`ChefBillboard.gd`, `Billboard8Dir.gd`), `CameraRig.gd` (Roblox Drag / Trauma² / Hit-stop) và phím `[E]` (`interact`).
2. Mọi tương tác mới gắn vào **`[Q]` (`env_interact`)** hoặc action mới riêng biệt, không ghi đè `[E]`.
3. Mọi hành vi mới của Đầu bếp đi theo **OOP State Pattern** trong `project/scripts/ai/states/` và đồng bộ với `VirtualMouse.gd`, `ChefSuspicion.gd`, `DebugGridMinimap.gd` (`M`) và `DebugVisionDrawer.gd` (`F4`).

# Mad Kitchen (Little Kitchen Theft)

Game **Stealth / Explore / Puzzle** góc nhìn thứ ba kết hợp **Môi trường 3D viền mực đen (Ink Outline)** và **Nhân vật 2D Paper-3D Billboard (512px)**, phát triển trên **Godot 4.6 (GDScript — Forward Plus)**.

Người chơi vào vai chú chuột nhỏ bắt đầu từ **Hẻm Bãi Rác phía Bắc** bên hông nhà hàng gỗ hổ phách cổ điển (*Ratatouille × Bendy*), giải câu đố **Thùng Sơn Rỗng + Nhặt Sỏi** để phá cửa thông gió lẻn vào trong, tận dụng bóng tối, bẫy vỏ chuối, cầu dao cúp điện và các manh mối để đánh lạc hướng Lão Đầu Bếp (`ChefAI`), trộm **Phô Mai Hoàng Gia** và thoát thân.

---

## 1. Điều khiển (Controls)

| Phím / Thao tác | Chức năng |
| :--- | :--- |
| **`W / A / S / D`** | Di chuyển (nhấn luân phiên để giãy thoát khi bị tóm) |
| **`Shift`** (hoặc **`C`**) | **Sneak / Cúi người siêu chậm & im lặng** — chui gầm tủ, hầm chuột |
| **`Ctrl`** | Chạy nước rút (`Sprint` — tốn thể lực, tạo tiếng ồn) |
| **`Space`** | Nhảy (`jump_velocity = 3.55`, ~`0.50m`) / Chuyển thoại Cutscene |
| **`[E]` (`interact`)** | **`[E] Grab`** nhặt Sỏi / Vỏ Chuối; **`[E] Push`** đẩy hộp gỗ (`PushableProp`) hoặc Thùng Sơn; gạt Cầu dao, nhặt Chìa đồng, mở Lồng Phô Mai |
| **`[Q]` (`drag_action`)** | **`[Q] Drop`** thả Sỏi / nhả Vỏ Chuối làm bẫy; Kéo/Buông Phô Mai Hoàng Gia; Đọc Note; Hẹn giờ; Thoát |
| **`Chuột phải`** | Giữ xoay camera (*Roblox Drag* — hoạt động ở **mọi chế độ camera**) |
| **`1 - 4` / `V`** | Đổi 4 chế độ Camera (Roblox Drag, Smooth Turn, Fixed 45°, Auto-Fix) |
| **`⚙ Cài đặt`** / **`Esc`** | Mở màn hình **`PauseMenu`** duy nhất (Âm thanh, Camera, Độ nhạy, toàn bộ nút Debug) |
| **`F2` / `F3` / `F4` / `M`** | Phím tắt Debug: Camera toàn cảnh (`F2`), Bảng thông số (`F3`), Tầm nhìn 3D (`F4`), Minimap A\* 2D (`M`) |

---

## 2. Kiến trúc Code & Hệ thống Kế thừa OOP (Đọc trước khi sửa code!)

> **Quy tắc kiến trúc:** Mọi script trong `project/scripts/` đều có docstring `##` ở đầu file. Khi thêm vật phẩm mới, **luôn kế thừa** từ lớp cha thay vì viết lặp lại từ đầu, và dùng `preload("res://...")` trong `Main.gd` khi tạo class mới để tránh lỗi cache `class_name`.

### 2.1 Chuỗi Kế thừa OOP cho Vật phẩm Tương tác (`scripts/interactables/`)
```text
Node3D
 └── InteractableBase.gd       # Base OOP: bind_mouse(), is_mouse_in_range(), tiny Label3D prompt, make_ink_material()
      └── CarryableItem.gd     # Vật nhặt/thả: [E] Grab -> ngậm trước miệng + HUD 3 vòng -> [Q] Drop rơi có trọng lực
           ├── PebbleItem.gd   # Sỏi ngoài hẻm: rơi trúng miệng Thùng Sơn -> bị hấp thụ tăng trọng lượng
           └── BananaPeelProp.gd # Vỏ Chuối: nhả ra sàn làm bẫy -> Đầu Bếp dẫm lên trượt ngã 8 hướng (choáng 3.6s)

RigidBody3D
 └── PushableProp.gd           # Đẩy chủ động [E] Push theo vector (Tâm Chuột -> Tâm Vật), tắt tự đẩy khi đụng thân chuột
```

### 2.2 Bản đồ Các Module Chính
- **Autoloads (`scripts/autoload/`):** `GameManager` (GameState, food quota, reset), `AudioManager` (SFX 2D/3D, Adaptive BGM, âm chân chuột lách tách tổng hợp), `SoundEventBus`, `TimeManager`.
- **Composition Root (`scripts/main/Main.gd`):** Nối toàn bộ scene, `AlleyIntroSequence`, `HelloNeighborPuzzleSystem`, `AtmosphereDarknessController`, `OutOfBoundsDeadzone`, `PebbleItem`, `BananaPeelProp` và các UI.
- **Map & Ánh sáng (`scripts/main/`):**
  - `RestaurantMapBuilder.gd` (`@tool`): Nhà hàng `32m × 25m` + Hẻm phía Bắc (Nhà đối diện có cửa sổ, Cầu thang vào bếp không khe dưới + lan can, Mái nhà 2 bên hẻm, Vỉa hè + Đèn đường, Đường xe cộ + Dãy nhà bên kia đường, model KayKit có hitbox tự động).
  - `AtmosphereDarknessController.gd`: Tối gầm tủ, Cúp điện tổng, và **Phòng Khách mặc định TẮT ĐÈN** (chỉ bật khi Đầu Bếp đi vào).
- **AI Đầu Bếp OOP (`scripts/ai/` + `scripts/ai/states/`):**
  - `ChefController.gd` + `ChefSuspicion.gd` + `ChefGridPathfinder.gd` (A\* 2D) + `VirtualMouse.gd` + `ChefBillboard.gd` (8 hướng gồm cả `chef_slip_5dir.png` 5×5 frame).
  - 7 State OOP kế thừa `ChefStateBase`: Patrol, Chase, PredictConfused, CooldownCurse, TrapAmbush, Catch.
  - Hệ thống mở rộng: `ChefAnnoyanceSystem` (Lv1–11 + Phô mai độc Lv5), `ChefChaseSkillTree`, `ChefPredictionSkillTree`.
- **UI (`scripts/ui/`):** `MainMenu` (Layer 20), `PauseMenu` (Layer 15 — màn hình cài đặt duy nhất), `PrototypeHUD` + `MouseInventoryRingsUI` (3 vòng tròn tối giản), `DeathMenu` (Cutscene song ngữ VI/EN), `EndingScreen` (Good/Bad Ending).

---

## 3. Các Tính năng & Câu đố Chính

### 3.1 Màn Mở Đầu Hẻm Phía Bắc (`AlleyIntroSequence.gd`)
- **Đầu Bếp AI (`ChefAI`) ở trạng thái `unactive`** trong lúc chuột ở ngoài hẻm.
- **Câu đố Thùng Sơn Rỗng & Nhặt Sỏi:**
  1. Thùng Sơn trên bệ gỗ ban đầu **rỗng (`0/3`)** và hở miệng.
  2. Chuột nhặt **Sỏi (`[E] Grab`)** dưới sàn hẻm, parkour theo dãy **Thùng rác tròn → Hộp đèn → Thùng rác lớn → Kệ Trên Thùng Sơn**, rồi thả sỏi (**`[Q] Drop`**) rơi thẳng vào miệng Thùng Sơn.
  3. Xuống bệ Thùng Sơn nhấn **`[E] Push`** (1 hướng đẩy cố định thẳng xuống dốc đứng `65°`, **không tự đẩy khi lại gần**):
     - **Nếu chưa đủ nặng (`< 3` sỏi):** Thùng bật nảy khỏi cửa thông gió, sỏi văng ra sàn → **Cutscene Đầu Bếp** (script thuần, không dùng AI) bước từ cầu thang ra chửi *"Lũ trẻ hư!"*, đặt lại Thùng Sơn lên kệ rồi quay vào bếp. **Nếu chuột không kịp trốn → Tutorial Lost Ending 💀!**
     - **Nếu đủ nặng (`>= 3` sỏi):** Đập vỡ bung Cửa Thông Gió (particle sơn văng + thanh sắt bay) → Chuột chui vào **Phòng Khách đang tắt đèn** (mũi tên chỉ gầm bàn trốn) → Cutscene Đầu Bếp bật đèn sảnh, sửa bịt lỗ thông gió, tắt đèn rồi quay lại bếp → **Gameplay chính bắt đầu!**

### 3.2 Gameplay Chính trong Nhà Hàng
- **Phòng Khách tắt đèn mặc định**, cửa nội thất (`RoomDoor.tscn`, `bottom_gap_height = 0.0`) kín sát sàn.
- **Cơ chế Vỏ Chuối (`BananaPeelProp.gd`):** Nhặt gần thùng rác (`[E] Grab`), nhả ra sàn (`[Q] Drop`) dụ Đầu Bếp trượt ngã 8 hướng (`chef_slip_5dir.png`) choáng `3.6s`.
- **Câu đố Chính (`HelloNeighborPuzzleSystem.gd` + `LevelExpansionBuilder.gd`):** Cúp điện Cầu Dao tổng, tìm Chìa Khóa Đồng, né Phô Mai Độc Lv5, mở Lồng Phô Mai Hoàng Gia và thoát hiểm (Cửa hậu / High Kitchen Vent Good Ending).

---

## 4. Cấu trúc Thư mục

```text
project/
├── project.godot                 # Input Map (Shift sneak, Ctrl sprint, [E]/[Q]), Autoloads & Physics Layers
├── assets/
│   ├── audio/sfx/                # 21 file SFX .ogg CC0 (Kenney Audio) + AUDIO_LIST.md
│   ├── models/                   # cheese_wedge/ + kaykit_restaurant/ (8 model low-poly CC0 có hitbox)
│   ├── sprites/                  # Sprite 2D 512px Chuột & Đầu bếp (gồm chef_slip_5dir.png 2560x2560)
│   └── ui/                       # ending_good.jpg, ending_bad.jpg, bad_ending_carry.jpg
├── shaders/                      # ink_outline.gdshader, night_sky_vintage.gdshader
├── scenes/                       # main/, levels/, props/, player/, ai/, ui/
├── scripts/
│   ├── autoload/                 # GameManager, AudioManager, SoundEventBus, TimeManager
│   ├── player/                   # MouseController, CameraRig, Billboard8Dir
│   ├── ai/                       # ChefController, ChefBillboard, ChefSuspicion, ChefGridPathfinder, VirtualMouse, states/*.gd
│   ├── interactables/            # InteractableBase, CarryableItem, PebbleItem, BananaPeelProp, PushableProp, AlleyIntroSequence, HelloNeighborPuzzleSystem...
│   ├── main/                     # Main, RestaurantMapBuilder, LevelExpansionBuilder, AtmosphereDarknessController, OutOfBoundsDeadzone, GoldenDustMotes
│   └── ui/                       # MainMenu, PauseMenu, PrototypeHUD, MouseInventoryRingsUI, DeathMenu, EndingScreen...
└── tests/
    └── run_all_tests.gd          # Bộ kiểm thử hồi quy chạy headless
```

---

## 5. Chạy game & Kiểm thử

1. **Chạy trong Godot Editor:** Mở `project/project.godot` bằng **Godot 4.6** và bấm **`F5`**.
2. **Kiểm tra cấu trúc project:**
   ```powershell
   python ".agents/skills/godot-nodes-scenes/scripts/check_godot_project.py" "project"
   ```
3. **Chạy kiểm thử Headless CLI:**
   ```powershell
   Godot_v4.6.2-stable_mono_win64_console.exe --headless --path project -s res://tests/run_all_tests.gd
   ```

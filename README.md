# Mad Kitchen (Little Kitchen Theft)

Game **Stealth / Explore / Puzzle** góc nhìn thứ ba kết hợp **Môi trường 3D viền mực đen (Ink Outline)**, **10 bộ texture vẽ tay Diffusion seamless** và **Nhân vật 2D Paper-3D Billboard (512px)**, phát triển trên **Godot 4.6 (GDScript — Forward Plus)**.

Người chơi vào vai chú chuột nhỏ bắt đầu từ **Hẻm Đen Xám Noir phía Bắc** dưới bầu trời sao 3 tầng và tiếng trời đêm thực tế, đồng hành cùng giọng nói **Tiềm Thức (giọng Anh-Anh `en-GB-RyanNeural`, tốc độ `~1.1x`)**, giải câu đố **Thùng Sơn Rỗng (chứa vật 3D thật, đầy 5 viên Sỏi)** để phá cửa thông gió đột nhập vào **Kho Đồ Lau Nhà**, parkour vượt khe cao `2.25m` sang **Kho Chính (Trắng Xám)**, rồi tiến vào **Nhà Bếp (Ấm Cúng)** để đánh lạc hướng Lão Đầu Bếp (`ChefAI`), mở **Két Sắt Quản Lý** trộm **Phô Mai Hoàng Gia** và thoát thân.

---

## 1. Điều khiển (Controls)

| Phím / Thao tác | Chức năng |
| :--- | :--- |
| **`W / A / S / D`** | Di chuyển (nhấn luân phiên để giãy thoát khi bị tóm) |
| **`Shift`** (hoặc **`C`**) | **Sneak / Cúi người siêu chậm & im lặng** — chui gầm tủ, hầm chuột |
| **`Ctrl`** | **Sprint / Chạy nước rút** (tăng đà nhảy parkour, tốn thể lực, tạo tiếng ồn) |
| **`Space`** | Nhảy (`jump_velocity = 3.55` + `0.12s` Coyote Time) |
| **`[E]` (`interact`)** | **`[E] Grab`** nhặt Sỏi (`0.55m`) / Vỏ Chuối; **`[E] Push`** đẩy hộp gỗ (`0.78m`, nhẹ & không tiếng) / lon nhỏ (`0.62m`) / Thùng Sơn (`0.78m`); **`[E] Interact`** kiểm tra vật (`InspectableProp`); **`[E] Eat`** ăn Phô Mai; **`[E] Flip Breaker`**, **`[E] Grab Key`**, **`[E] Open Safe`** |
| **`[Q]` (`drag_action`)** | **`[Q] Drop`** thả Sỏi / nhả Vỏ Chuối vào Thùng Sơn hoặc sàn làm bẫy; Kéo/Buông Phô Mai Hoàng Gia; Hẹn giờ; Thoát |
| **`Chuột phải`** | Giữ xoay camera (*Roblox Drag* — hoạt động ở các mode không khóa chuột) |
| **`1 - 5` / `V`** | Đổi **5 chế độ Camera**: `[1] Roblox Drag`, `[2] Smooth Turn`, `[3] Fixed 45°`, `[4] Auto-Fix`, **`[5] Mouse Lock` (Khóa chuột xoay tự do không cần giữ nút chuột!)** |
| **`Alt`** *(khi ở Mouse Lock)* | Tạm nhả con trỏ chuột để bấm nút UI, thả ra hoặc click màn hình để khóa lại |
| **`⚙ Cài đặt`** / **`Esc`** | Mở màn hình **`PauseMenu`** duy nhất (Âm thanh, Camera, Độ nhạy, toàn bộ nút Debug) |
| **`F2` / `F3` / `F4` / `M`** | Phím tắt Debug: Camera toàn cảnh (`F2`), Bảng thông số (`F3`), Tầm nhìn 3D (`F4`), Minimap A\* 2D (`M`) |

---

## 2. Kiến trúc Code & Data-Driven JSON (Đọc kỹ trước khi sửa!)

### 2.1 Quản lý Lời Thoại & Lồng Tiếng Bằng JSON (`61 cues`, Không Hardcode `if/else`)
- Toàn bộ lời thoại của **Tiềm Thức** (`???` → `You`), mô tả **Inspect** (cửa thông gió lỏng & cửa thông gió đã đóng), phản ứng thùng sơn/sỏi/vỏ chuối, **7 câu ăn Phô Mai (`cheese_eaten_1..6` + `royal_cheese_stolen`)**, **20 câu đạo lý / meme nói xàm trong nhà bếp (`kitchen_banter_01..20`, timer hiếm 6–10 phút shuffle không trùng)**, và các câu thoại cutscene của Đầu Bếp đều nằm tập trung trong **[project/data/dialogues.json](project/data/dialogues.json)**.
- Có thể sửa trực tiếp lời thoại Tiếng Việt (`text`), câu đọc Tiếng Anh (`voice_en`), `speaker`, `rate`, `pitch` trong `project/data/dialogues.json`, sau đó chạy 1 lệnh duy nhất để xuất lại toàn bộ file `.mp3` giọng Anh-Anh (`en-GB-RyanNeural`):
  ```powershell
  python tools/rebuild_voices.py
  ```
- **[SubconsciousVoiceSystem.gd](project/scripts/audio/SubconsciousVoiceSystem.gd)** tự đọc `dialogues.json`, nạp file `.mp3` trực tiếp qua `FileAccess.get_file_as_bytes()`, phát qua bus **`Voice`** trong trẻo không vang (`HighPass 120Hz` → `LowPass 8000Hz` → `Compressor`), hiện phụ đề tối giản không nền/không viền (`???` → `You` với đường kẻ thẳng trắng) và tự trượt lên mượt (`Tween`) khi trùng phụ đề Đầu Bếp.

### 2.2 Chuỗi Kế thừa OOP cho Vật phẩm Tương tác (`scripts/interactables/`)
```text
Node3D
 └── InteractableBase.gd         # Base OOP: bind_mouse(), is_mouse_in_range(), tiny Label3D prompt, make_ink_material()
      ├── InspectableProp.gd     # Điểm [E] Interact data-driven -> gọi play_cue(dialogue_id) từ dialogues.json (0 if/else!)
      └── CarryableItem.gd       # Vật nhặt/thả: ON_GROUND, CARRIED, FALLING, IN_CONTAINER, CONSUMED
           │                     # Hỗ trợ place_in_container() & eject_from_container() reparent node 3D thật vào/ra Thùng Sơn!
           ├── PebbleItem.gd     # Sỏi ngoài hẻm (weight = 1.0, 7 viên): thả vào Thùng Sơn thật (cần 5 viên)
           └── BananaPeelProp.gd # Vỏ Chuối (weight = 0.15, chỉ spawn ở bãi rác ngoài hẻm!): thả vào Thùng Sơn thật hoặc nhả bẫy Đầu Bếp (trượt 8 hướng 3.6s)

RigidBody3D
 └── PushableProp.gd             # Đẩy chủ động [E] Push theo vector (Tâm Chuột -> Tâm Vật); hộp gỗ nhẹ & im lặng, lon nhỏ êm (-16 dB)

Area3D
 └── NoteItem.gd                 # Tờ Note 3D diegetic đặt trên bàn/dán tường — nhìn trực tiếp để đọc (KHÔNG popup)
```

### 2.3 Bản đồ 3 Bảng Màu, Texture Diffusion & Collider Chuẩn
- **10 Texture Diffusion seamless (`512×512`) + Bảng Phấn Menu (`project/assets/textures/` & `project/assets/decals/`):**
  - Hẻm Noir: `alley_brick_noir.png`, `alley_asphalt_noir.png`, `sidewalk_stone_grey.png`, `roof_slate_dark.png`, `chalkboard_alley_menu.png` (*"LE FROMAGE ROYAL"*).
  - Kho Trắng Xám: `storage_plaster_grey.png`, `storage_concrete_grey.png`.
  - Nhà Bếp & Phòng Khách Ấm Cúng: `kitchen_checker_warm.png`, `dining_parquet_warm.png`, `wood_plank_amber.png`, `wall_cream_vintage.png`.
  - Nạp an toàn qua `_load_texture_safe()` (`Image.load_from_file` + `uv1_triplanar = true`) — không phụ thuộc `.import`.
- **Collider chống No-Clip 100% (`RestaurantMapBuilder.gd`):**
  - Mọi đạo cụ low-poly KayKit & Kho Đồ Lau Nhà đều có `StaticBody3D` collider.
  - Riêng thùng gỗ hở nắp **`crate.gltf`** dùng **`_build_hollow_crate_collider()`** (5 mặt mỏng: đáy + 4 thành, **mặt trên hở hoàn toàn** để chuột nhảy lọt vào trong lòng thùng được!).
  - Cầu dao tổng (`HelloNeighborPuzzleSystem.gd`) kiểm tra chặt chuột phải ở **bên trong Kho (`z > -12.45`)** + raycast không bị tường chắn (chống gạt cầu dao xuyên tường từ ngoài hẻm).

### 2.4 AI Đầu Bếp, Animation & Jumpscare Ending
- **AI Đầu Bếp (`scripts/ai/` + `scripts/ai/states/`):**
  - `ChefController.gd` + `ChefSuspicion.gd` + `ChefGridPathfinder.gd` (A\* 2D) + `VirtualMouse.gd` + `ChefBillboard.gd`.
  - 7 State OOP kế thừa `ChefStateBase` + `ChefAnnoyanceSystem` (Lv1–11 + Phô mai độc Lv5) + `ChefChaseSkillTree` + `ChefPredictionSkillTree`.
  - **Thoại môi trường của Đầu Bếp (`_update_ambient_chef_mutters`)**: chửi giận dữ khi đuổi/lại gần chuột (*"Con chuột chết tiệt! Chết tiệt! Chết tiệt!!"*) và 7 câu lầm bầm đời thường khi bình tĩnh đi tuần.
- **Animation 2D Paper-3D mượt (`Billboard8Dir.gd`, `ChefBillboard.gd`):**
  - Đã nâng FPS mượt (`9.5–15.0 FPS`) và hỗ trợ **`_detect_5dir_cols()`** tự động nhận diện cả sheet **4 cột** lẫn **8 cột** (sẵn sàng cho đợt nâng cấp sprite 8-frame/hướng bằng Diffusion).
- **Màn hình hù Jumpscare trước Ending (`DeathMenu.gd`):**
  - **`Phase -1: JUMPSCARE` (`1.15s`, không cho skip ngang)**: nhấp nháy Đỏ–Đen liên tục (~22Hz) + âm thanh giật mình `jumpscare_sting.wav` + bàn tay Lão Đầu Bếp vẽ bằng Diffusion (`chef_jumpscare_hand.png`, `1024×1024` RGBA trong suốt) phóng cực nhanh từ `0.22 → 2.65` vào mặt kèm rung giật, cắt bụp sang đen (`0.30s`) rồi mới sang **Phase 0** (xách chuột → quăng bãi rác) và **Phase 1** (thoại manh mối song ngữ).

---

## 3. Luồng Gameplay & Câu đố Chính

1. **Hẻm Phía Bắc (`AlleyIntroSequence.gd`):**
   - `ChefAI` tắt. Chuột có thể inspect cửa thông gió lỏng (`[E] Interact`), leo dốc `+56°` lên Thùng tròn → nhảy sang bệ cửa sổ (bộ đếm nhảy hụt hài hước `1..4`, `10..12`, nhảy được lần đầu `True Gamer` hoặc sau đó `There we go` & mở khóa tên `???` → `You`).
   - Nhặt Sỏi (`[E] Grab`) từ 7 viên giấu sát tường (hoặc nghịch thả cả Vỏ Chuối — nhặt chuối lần đầu kích hoạt *"Are you a monkey?"*) rồi thả (`[Q] Drop`) vào lòng **Thùng Sơn Rỗng** (bỏ viên sỏi đầu tiên → *"Clever!"*). Đẩy (`[E] Push`) xuống dốc `65°`:
     - **`< 5` sỏi (`_stored_weight < 5.0`)**: Thùng dội lại, toàn bộ đồ bên trong bắn ra sàn, giữ **1.0s không khóa cam** để người chơi thấy vent không vỡ → đúng `1.0s` cửa bếp bật tung, **khóa & xoay camera 2.0s** về vùng sáng trắng chỗ trốn cạnh cầu thang, Tiềm Thức hô *"Someone's coming!! Hide!!"* (lần đầu) hoặc *"Hide!!"* (lần 2+). Đầu Bếp chờ tới `9.0s` mới bước ra (chỉ bắt nếu lộ sau khi ổng xuống hết cầu thang ở `11.2s`), quay lưng chửi 7 giây, dựng lại thùng, vào bếp **đóng sầm cửa rung màn hình (`add_trauma(0.68)`)** → Tiềm Thức cà khịa theo từng nhánh (*"That was close..."*, *"Try thinking outside the 'bucket'"*, *"I mean... clever, NOT!"*, *"I knew it wasn't full."*).
     - **`>= 5` sỏi (`_stored_weight >= 5.0`)**: Phá tung cửa thông gió (toàn bộ 5 viên sỏi & đồ trong thùng vẫn bắn văng ra ngoài!) → chui vào **Kho Đồ Lau Nhà** → camera **tự xoay & khóa 2.0s** về tủ trốn góc Tây-Bắc → Cutscene Đầu Bếp mở cửa thật `Door_Janitor_Storage`, GUI hoảng loạn viền đen co bóp, vào sửa & bịt kín lỗ (bật `[E] Interact` *"Thôi xong!"* → *"Mà kệ đi, kiếm gì ăn cái đã."*), đi ra **đóng cửa RẦM** giật màn hình → `ChefAI` bắt đầu đi tuần.
2. **Kho Đồ Lau Nhà → Kho Chính → Nhà Bếp → Văn Phòng:**
   - Parkour 5 bậc đồ lau nhà lên độ cao `2.25m` chui khe sang **Kho Chính**, ăn 6 miếng Phô Mai thường (`cheese_eaten_1..6`), nghe 20 câu đạo lý nói xàm hiếm (6–10 phút/lần), ngắt Cầu Dao ở Kho + tìm Chìa Đồng → mở **Két Sắt Quản Lý** trong **Văn Phòng (`MNG Office`)** lấy **Phô Mai Hoàng Gia** (`royal_cheese_stolen`) và thoát hiểm!

---

## 4. Cấu trúc Thư mục

```text
├── README.md                     # Tài liệu kiến trúc & quy tắc bắt buộc cho AI Agent
├── tools/
│   └── rebuild_voices.py         # Script xuất lại toàn bộ MP3 giọng Anh-Anh từ dialogues.json
└── project/
    ├── project.godot             # Input Map (Shift sneak, Ctrl sprint, [E]/[Q]), Autoloads & Layers
    ├── data/
    │   └── dialogues.json        # Nguồn duy nhất cho 61 cues thoại & file voice (tự chỉnh bằng tay!)
    ├── assets/
    │   ├── audio/sfx/            # SFX CC0 + alley_night_ambience.ogg + jumpscare_sting.wav
    │   ├── audio/voice/          # 65+ file MP3 giọng Anh-Anh (en-GB-RyanNeural)
    │   ├── decals/               # chalkboard_alley_menu.png
    │   ├── models/               # cheese_wedge/ + kaykit_restaurant/ (low-poly CC0 có hitbox)
    │   ├── sprites/              # Sprite 512px Chuột & Đầu bếp (gồm chef_slip_5dir.png & chef_angry_scold_5dir.png)
    │   ├── textures/             # 10 texture Diffusion seamless 512x512 (3 bảng màu khu vực)
    │   └── ui/                   # chef_jumpscare_hand.png (RGBA), ending_good.jpg, ending_bad.jpg, bad_ending_carry.jpg
    ├── shaders/                  # ink_outline.gdshader, night_sky_vintage.gdshader
    ├── scenes/                   # main/, levels/, props/, player/, ai/, ui/
    ├── scripts/
    │   ├── autoload/             # GameManager, AudioManager, SoundEventBus, TimeManager
    │   ├── audio/                # SubconsciousVoiceSystem (JSON + dry Voice Bus + Minimalist UI)
    │   ├── player/               # MouseController, CameraRig (5 modes + Mouse Lock + 2s Focus Lock), Billboard8Dir
    │   ├── ai/                   # ChefController, ChefBillboard, ChefSuspicion, ChefGridPathfinder, VirtualMouse, states/*.gd
    │   ├── interactables/        # InteractableBase, InspectableProp, CarryableItem, PebbleItem, BananaPeelProp, PushableProp, RoomDoor, NoteItem, AlleyIntroSequence, HelloNeighborPuzzleSystem...
    │   ├── main/                 # Main, RestaurantMapBuilder, LevelExpansionBuilder, AtmosphereDarknessController, OutOfBoundsDeadzone, GoldenDustMotes
    │   └── ui/                   # MainMenu, PauseMenu, PrototypeHUD, MouseInventoryRingsUI, DeathMenu (Phase -1 Jumpscare), EndingScreen...
    └── tests/
        └── run_all_tests.gd      # Bộ kiểm thử hồi quy chạy headless
```

---

## 5. Chạy game & Kiểm thử

1. **Chạy trong Godot Editor:** Mở `project/project.godot` bằng **Godot 4.6** và bấm **`F5`**.
2. **Kiểm tra cấu trúc & tham chiếu (bắt buộc chạy trước khi commit):**
   ```powershell
   python ".agents/skills/godot-nodes-scenes/scripts/check_godot_project.py" "project"
   ```
3. **Chạy kiểm thử Headless CLI:**
   ```powershell
   Godot_v4.6.2-stable_mono_win64_console.exe --headless --path project -s res://tests/run_all_tests.gd
   ```

---

## 6. Hướng dẫn Bắt buộc cho AI Agent (Agent Guidelines)

> **Mọi AI Agent làm việc tiếp trên repo này PHẢI đọc mục này trước khi sửa code:**

1. **Chống lỗi cache `class_name` của Godot 4.6:**
   - Khi tạo script mới có `class_name`, **TUYỆT ĐỐI KHÔNG** gọi trực tiếp `TenClassMoi.new()` trong `Main.gd` hoặc `extends TenClassMoi` ở class con vì Godot Editor đang mở sẽ chưa kịp cập nhật `global_script_class_cache.cfg`.
   - **Luôn dùng:** `const X_SCRIPT := preload("res://scripts/.../X.gd")` trong `Main.gd`, và `extends "res://scripts/.../Base.gd"` ở class con!
2. **Chống lỗi `.import` với tài nguyên mới (`.png`, `.wav`, `.mp3`, `.ogg`):**
   - Không dùng `preload()` cho file tài nguyên vừa mới tạo.
   - Ảnh mới: dùng `Image.load_from_file(ProjectSettings.globalize_path(path))` → `ImageTexture.create_from_image()` (với fallback `ResourceLoader.exists` + `load()`).
   - Âm thanh mới: dùng `FileAccess.get_file_as_bytes()` → `AudioStreamMP3`, `AudioStreamWAV.load_from_file()`, hoặc `AudioStreamOggVorbis.load_from_file()`.
3. **Tuyệt đối không hardcode lời thoại hay thêm `if/else` cho interaction:**
   - Mọi lời thoại mới (Tiềm Thức, Đầu Bếp, Inspect) **bắt buộc** đưa vào `project/data/dialogues.json` và dùng `InspectableProp.gd` / `SubconsciousVoiceSystem.play_cue(id)`.
   - Không thêm lại các thông báo tường thuật cũ/spoil trên HUD (kiểu *"🧀 Đã ăn..."*, *"💥 RẦM!!"*, *"⚡ CỤP ĐIỆN..."*).
4. **Quy tắc Ảnh Mẫu Diffusion (`image-generator`):**
   - Khi sinh sprite animation hoặc tranh nhân vật dựa trên mẫu có sẵn, **luôn truyền đường dẫn ảnh mẫu nằm trong thư mục artifact / `.user_uploaded/`** (không trỏ trực tiếp đường dẫn workspace) để model Diffusion đọc chính xác ngoại hình nhân vật.
   - Với sprite sheet 5 hướng (`mouse_walk_5dir.png`, `chef_walk_5dir.png`, `chef_run_5dir.png`), `Billboard8Dir` & `ChefBillboard` tự nhận diện 4 cột hoặc 8 cột qua `_detect_5dir_cols()`.
5. **Chống No-Clip & Giữ Tương Thích Đồng Đội (Đạt):**
   - Mọi vật trang trí/đạo cụ trong map đều phải có `StaticBody3D` / `CSG` collision (`collision_layer = 1`); riêng thùng gỗ hở nắp `crate.gltf` dùng collider 5 mặt lõm (`_build_hollow_crate_collider`).
   - Không xóa hoặc đổi chữ ký hàm/signal của `HelloNeighborPuzzleSystem`, `ChefController`, `GameManager`, `AudioManager`, `NoteItem`, `DeathMenu` để 100% tương thích với bộ test `tests/run_all_tests.gd`.
   - Trước khi commit, luôn chạy `check_godot_project.py` đạt **`0 errors, 0 warnings`**, và chỉ `git add` đúng các file liên quan (không stage `.agents/` hay file ảnh tạm).

# Mad Kitchen (Little Kitchen Theft)

Game **Stealth / Explore / Puzzle** góc nhìn thứ ba kết hợp **Môi trường 3D viền mực đen (Ink Outline)** và **Nhân vật 2D Paper-3D Billboard (512px)**, phát triển trên **Godot 4.6 (GDScript — Forward Plus)**.

Người chơi vào vai chú chuột nhỏ bắt đầu từ **Hẻm Đen Xám Noir phía Bắc** dưới bầu trời sao và tiếng trời đêm thực tế, đồng hành cùng giọng nói **Tiềm Thức (giọng Anh-Anh `en-GB-RyanNeural`)**, giải câu đố **Thùng Sơn Rỗng + Nhặt Sỏi** để phá cửa thông gió đột nhập vào **Kho Đồ Lau Nhà**, parkour vượt khe cao `2.3m` sang **Kho Chính (Trắng Xám)**, rồi tiến vào **Nhà Bếp (Ấm Cúng)** để đánh lạc hướng Lão Đầu Bếp (`ChefAI`), mở **Két Sắt Quản Lý** trộm **Phô Mai Hoàng Gia** và thoát thân.

---

## 1. Điều khiển (Controls)

| Phím / Thao tác | Chức năng |
| :--- | :--- |
| **`W / A / S / D`** | Di chuyển (nhấn luân phiên để giãy thoát khi bị tóm) |
| **`Shift`** (hoặc **`C`**) | **Sneak / Cúi người siêu chậm & im lặng** — chui gầm tủ, hầm chuột |
| **`Ctrl`** | **Sprint / Chạy nước rút** (tăng đà nhảy parkour, tốn thể lực, tạo tiếng ồn) |
| **`Space`** | Nhảy (`jump_velocity = 3.55` + `0.12s` Coyote Time) |
| **`[E]` (`interact`)** | **`[E] Grab`** nhặt Sỏi / Vỏ Chuối; **`[E] Push`** đẩy hộp gỗ (`PushableProp`) hoặc Thùng Sơn; **`[E] Interact`** kiểm tra vật (`InspectableProp`); gạt Cầu Dao, nhặt Chìa Đồng, mở Két Sắt |
| **`[Q]` (`drag_action`)** | **`[Q] Drop`** thả Sỏi / nhả Vỏ Chuối làm bẫy; Kéo/Buông Phô Mai Hoàng Gia; Hẹn giờ; Thoát |
| **`Chuột phải`** | Giữ xoay camera (*Roblox Drag* — hoạt động ở **mọi chế độ camera**) |
| **`1 - 4` / `V`** | Đổi 4 chế độ Camera (Roblox Drag, Smooth Turn, Fixed 45°, Auto-Fix) |
| **`⚙ Cài đặt`** / **`Esc`** | Mở màn hình **`PauseMenu`** duy nhất (Âm thanh, Camera, Độ nhạy, toàn bộ nút Debug) |
| **`F2` / `F3` / `F4` / `M`** | Phím tắt Debug: Camera toàn cảnh (`F2`), Bảng thông số (`F3`), Tầm nhìn 3D (`F4`), Minimap A\* 2D (`M`) |

---

## 2. Kiến trúc Code & Data-Driven JSON (Đọc kỹ trước khi sửa!)

### 2.1 Quản lý Lời Thoại & Lồng Tiếng Bằng JSON (Không Hardcode `if/else`)
- Toàn bộ lời thoại của **Tiềm Thức** (`???` → `You`), mô tả **Inspect**, và **10 câu thoại của Đầu Bếp** đều nằm tập trung trong **[project/data/dialogues.json](project/data/dialogues.json)**.
- Bạn có thể mở `project/data/dialogues.json` bằng bất kỳ trình soạn thảo văn bản nào để sửa lời thoại Tiếng Việt (`text`), câu đọc Tiếng Anh (`voice_en`), tên người nói (`speaker`: `"???"`, `"You"`, `"auto"`, `"ĐẦU BẾP"`), tốc độ (`rate`) hoặc cao độ (`pitch`).
- Sau khi sửa `voice_en`, chạy 1 lệnh duy nhất để xuất lại toàn bộ file `.mp3` giọng Anh-Anh (`en-GB-RyanNeural`):
  ```powershell
  python tools/rebuild_voices.py
  ```
- **[SubconsciousVoiceSystem.gd](project/scripts/audio/SubconsciousVoiceSystem.gd)** tự động đọc `dialogues.json`, load file `.mp3` trực tiếp qua `FileAccess.get_file_as_bytes()` (không cần chờ Godot `.import`), xử lý không gian qua bus âm thanh riêng **`Voice`** (`HighPass 160Hz` → `LowPass 4400Hz` → `Reverb` → `Compressor`, `-2.5 dB`) và hiện phụ đề tối giản không nền/không viền (`???` → `You` với đường kẻ thẳng trắng).

### 2.2 Chuỗi Kế thừa OOP cho Vật phẩm Tương tác (`scripts/interactables/`)
```text
Node3D
 └── InteractableBase.gd         # Base OOP: bind_mouse(), is_mouse_in_range(), tiny Label3D prompt, make_ink_material()
      ├── InspectableProp.gd     # Điểm [E] Interact data-driven -> gọi play_cue(dialogue_id) từ dialogues.json (0 if/else!)
      └── CarryableItem.gd       # Vật nhặt/thả: [E] Grab -> ngậm trước miệng + HUD 3 vòng -> [Q] Drop rơi có trọng lực
           ├── PebbleItem.gd     # Sỏi ngoài hẻm: rơi trúng miệng Thùng Sơn rỗng -> bị hấp thụ tăng trọng lượng
           └── BananaPeelProp.gd # Vỏ Chuối: nhả làm bẫy -> Đầu Bếp trượt ngã 8 hướng (3.6s) + kiểm tra tầm nhìn chuột (Tiềm Thức bình luận)

RigidBody3D
 └── PushableProp.gd             # Đẩy chủ động [E] Push theo vector (Tâm Chuột -> Tâm Vật), tắt tự đẩy khi đụng thân chuột

Area3D
 └── NoteItem.gd                 # Tờ Note 3D diegetic đặt trên bàn/dán tường — nhìn trực tiếp để đọc (KHÔNG bấm phím/popup!)
```

### 2.3 Bản đồ Các Module & Phân vùng 3 Bảng Màu
- **3 Bảng màu & Ánh sáng khu vực (`RestaurantMapBuilder.gd` + `Kitchen_Greybox.tscn`):**
  1. **Hẻm Bắc & Đường Phố:** Đen Xám Noir + bầu trời đêm 3 tầng sao & Mặt Trăng (`night_sky_vintage.gdshader`) + đom đóm đêm (`GoldenDustMotes.gd`) + âm thanh trời đêm thực tế (`alley_night_ambience.ogg`) + đèn cửa sổ hắt sáng khu parkour.
  2. **Kho Đồ Lau Nhà (`Room_JanitorCloset`) & Kho Chính (`Room_Storage`):** Trắng Xám công nghiệp + đèn tuýp trắng lạnh + đạo cụ low-poly (xô, chổi, cây lau, thùng hóa chất, bình tẩy rửa, thùng các-tông) **100% có `StaticBody3D` collider chống no-clip**.
  3. **Nhà Bếp (`Room_Kitchen`) & Phòng Khách (`Dining Hall`):** Ấm cúng cổ điển *Ratatouille × Bendy* (gỗ hổ phách, đèn thả vàng mật ong, Phòng Khách mặc định tắt đèn).
- **AI Đầu Bếp OOP (`scripts/ai/` + `scripts/ai/states/`):**
  - `ChefController.gd` + `ChefSuspicion.gd` + `ChefGridPathfinder.gd` (A\* 2D) + `VirtualMouse.gd` + `ChefBillboard.gd` (8 hướng gồm `chef_slip_5dir.png`, `chef_angry_scold_5dir.png`).
  - 7 State OOP kế thừa `ChefStateBase`: Patrol, Chase, PredictConfused, CooldownCurse, TrapAmbush, Catch.
  - Hệ thống mở rộng: `ChefAnnoyanceSystem` (Lv1–11 + Phô mai độc Lv5), `ChefChaseSkillTree`, `ChefPredictionSkillTree`.

---

## 3. Luồng Gameplay & Câu đố Chính

1. **Hẻm Phía Bắc (`AlleyIntroSequence.gd`):**
   - `ChefAI` tắt (`unactive`). Chuột có thể inspect cửa thông gió (`[E] Interact`), leo dốc `+56°` lên Thùng tròn → nhảy sang bệ cửa sổ (kích hoạt thoại **Tiềm Thức** 2 nhánh: nhảy hụt `parkour_barrel_fail` hoặc nhảy thành công `parkour_barrel_success` và mở khóa tên `???` → `You`).
   - Nhặt Sỏi (`[E] Grab`), thả (`[Q] Drop`) vào miệng **Thùng Sơn Rỗng** (tạc rỗng 3D bằng `CSGCombiner3D`, thấy rõ sỏi bên trong), rồi đẩy (`[E] Push`) xuống dốc `65°`:
     - `< 3` sỏi: Thùng bật nảy, hẻm tự nhiên tối lại, chùm đèn trắng rọi chỗ trốn cạnh cầu thang, Đầu Bếp bước xuống quay lưng chửi 5 hướng (`chef_angry_scold_5dir.png`) rồi dựng lại thùng (không trốn trong vùng sáng → **Tutorial Lost Ending 💀**).
     - `>= 3` sỏi: Vỡ cửa thông gió → chui vào **Kho Đồ Lau Nhà** → trốn gầm tủ góc Tây-Bắc → Cutscene Đầu Bếp mở cửa thật `Door_Janitor_Storage`, GUI hoảng loạn viền đen co bóp, chân rầm rầm vào sửa lỗ, đi ra **đóng cửa RẦM** giật màn hình → `ChefAI` bắt đầu đi tuần.
2. **Parkour Kho Đồ Lau Nhà → Kho Chính → Nhà Bếp → Văn Phòng:**
   - Leo 5 bậc đồ lau nhà lên độ cao `2.25m` chui khe sang **Kho Chính** (`Door_Storage_Kitchen` nối xuống Nhà Bếp có Tủ Lạnh trang trí tường Đông & Bàn Đảo căn giữa).
   - Ngắt Cầu Dao ở Kho (Tiềm Thức bình luận lần 1, lần 2, lần 3 im luôn!) + tìm Chìa Đồng → mở **Két Sắt Quản Lý** trong **Văn Phòng (`MNG Office`)** lấy **Phô Mai Hoàng Gia** và thoát hiểm!

---

## 4. Cấu trúc Thư mục

```text
├── README.md                     # Tài liệu kiến trúc & quy tắc bắt buộc cho AI Agent
├── tools/
│   └── rebuild_voices.py         # Script xuất lại toàn bộ MP3 giọng Anh-Anh từ dialogues.json
└── project/
    ├── project.godot             # Input Map (Shift sneak, Ctrl sprint, [E]/[Q]), Autoloads & Layers
    ├── data/
    │   └── dialogues.json        # Nguồn duy nhất cho toàn bộ lời thoại & file voice (tự chỉnh bằng tay!)
    ├── assets/
    │   ├── audio/sfx/            # SFX CC0 + alley_night_ambience.ogg (bầu không khí trời đêm thật)
    │   ├── audio/voice/          # 11 file MP3 giọng Anh-Anh (en-GB-RyanNeural)
    │   ├── models/               # cheese_wedge/ + kaykit_restaurant/ (low-poly CC0 có hitbox)
    │   ├── sprites/              # Sprite 512px Chuột & Đầu bếp (gồm chef_slip_5dir.png & chef_angry_scold_5dir.png)
    │   └── ui/                   # ending_good.jpg, ending_bad.jpg, bad_ending_carry.jpg
    ├── shaders/                  # ink_outline.gdshader, night_sky_vintage.gdshader
    ├── scenes/                   # main/, levels/, props/, player/, ai/, ui/
    ├── scripts/
    │   ├── autoload/             # GameManager, AudioManager, SoundEventBus, TimeManager
    │   ├── audio/                # SubconsciousVoiceSystem (JSON + Voice Bus DSP + Minimalist UI)
    │   ├── player/               # MouseController, CameraRig, Billboard8Dir
    │   ├── ai/                   # ChefController, ChefBillboard, ChefSuspicion, ChefGridPathfinder, VirtualMouse, states/*.gd
    │   ├── interactables/        # InteractableBase, InspectableProp, CarryableItem, PebbleItem, BananaPeelProp, PushableProp, RoomDoor, NoteItem, AlleyIntroSequence, HelloNeighborPuzzleSystem...
    │   ├── main/                 # Main, RestaurantMapBuilder, LevelExpansionBuilder, AtmosphereDarknessController, OutOfBoundsDeadzone, GoldenDustMotes
    │   └── ui/                   # MainMenu, PauseMenu, PrototypeHUD, MouseInventoryRingsUI, DeathMenu, EndingScreen...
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
2. **Chống lỗi `.import` với tài nguyên mới (`.png`, `.mp3`, `.ogg`):**
   - Không dùng `preload()` cho file `.png`/`.mp3`/`.ogg` vừa mới tạo.
   - Ảnh mới: dùng `if ResourceLoader.exists(path): tex = load(path)` trong `_ready()`.
   - Âm thanh mới: dùng `FileAccess.get_file_as_bytes(path)` → `AudioStreamMP3` hoặc `AudioStreamOggVorbis.load_from_file(path)` (với fallback `load()`).
3. **Tuyệt đối không hardcode lời thoại hay thêm `if/else` cho interaction:**
   - Mọi lời thoại mới (Tiềm Thức, Đầu Bếp, Inspect) **bắt buộc** đưa vào `project/data/dialogues.json` và dùng `InspectableProp.gd` / `SubconsciousVoiceSystem.play_cue(id)`.
   - Không tự ý thêm các dòng dẫn truyện thừa/spoil trên HUD (kiểu *"💥 RẦM!!"*, *"⚡ CỤP ĐIỆN..."*).
4. **Quy tắc Ảnh Mẫu Diffusion (`image-generator`)**:
   - Khi sinh sprite animation hoặc tranh nhân vật dựa trên mẫu có sẵn, **luôn truyền đường dẫn ảnh mẫu nằm trong thư mục artifact / `.user_uploaded/`** (không trỏ trực tiếp đường dẫn workspace) để model Diffusion đọc chính xác ngoại hình nhân vật.
5. **Chống No-Clip & Giữ Tương Thích Đồng Đội (Đạt):**
   - Mọi vật trang trí/đạo cụ trong map đều phải có `StaticBody3D` / `CSG` collision (`collision_layer = 1`); riêng thùng gỗ hở nắp `crate.gltf` dùng collider 5 mặt lõm (`_build_hollow_crate_collider`).
   - Không xóa hoặc đổi chữ ký hàm/signal của `HelloNeighborPuzzleSystem`, `ChefController`, `GameManager`, `AudioManager`, `NoteItem`, `DeathMenu` để 100% tương thích với bộ test `tests/run_all_tests.gd`.
   - Trước khi commit, luôn chạy `check_godot_project.py` đạt **`0 errors, 0 warnings`**, và chỉ `git add` đúng các file liên quan (không stage `.agents/` hay file ảnh tạm).

# Mad Kitchen (Little Kitchen Theft)

Game **Stealth / Explore / Puzzle** góc nhìn thứ ba kết hợp **Môi trường 3D** và **Nhân vật 2D Paper-3D Billboard (512px)**, phát triển trên **Godot 4.6.2 (GDScript — Forward Plus)**.

Người chơi vào vai một chú chuột nhỏ lẻn vào căn bếp gỗ hổ phách khổng lồ (*Ratatouille × Bendy*), tận dụng mạng lưới lỗ chuột 3 tầng, bóng tối mất điện, đồ vật vật lý và các manh mối để đánh lạc hướng Lão Đầu Bếp (`ChefAI`), trộm **Phô Mai Hoàng Gia** và thoát thân.

---

## 1. Điều khiển (Controls)

| Phím / Thao tác | Chức năng |
| :--- | :--- |
| **`W / A / S / D`** | Di chuyển (nhấn liên tục để giãy thoát khi bị tóm) |
| **`Shift`** | Chạy nhanh (tốn thể lực, tăng tiếng ồn) |
| **`Space`** | Nhảy (hoặc nhảy rời dây điện khi đang leo) |
| **`C` / `Ctrl`** | Cúi người / Chui gầm tủ, hầm chuột, đi qua ván cọt kẹt không gây tiếng |
| **`[E]` (`interact`)** | Tương tác claim sẵn có: nhặt đồ trên kệ cao, gạt Cầu dao tổng, nhặt Chìa khóa đồng, mở khóa Lồng Phô Mai, gặm dây công tắc đèn |
| **`[Q]` (`env_interact`)** | Tương tác môi trường mở rộng: kích hoạt Đồng hồ hẹn giờ, Kéo/Buông Phô Mai Hoàng Gia, Mở/Đóng Giấy Note, **Giữ `[Q]`** gặm lưới Ống Thông Gió, Thoát ở lối thoát |
| **`Chuột phải`** | Giữ để xoay camera (*Roblox Drag*) hoặc buông nhanh đồ nặng khi đang kéo |
| **`1 - 4` / `V`** | Chuyển nhanh 4 chế độ Camera (Roblox Drag, Smooth Turn, Fixed 45°, Auto-Fix) |
| **`Esc`** | Mở khóa chuột / Đóng Note hoặc giao diện |
| **`F2` / `F3` / `F4` / `M`** | Debug: Camera toàn cảnh (`F2`), Bảng thông số (`F3`), Tầm nhìn & Âm thanh 3D (`F4`), Minimap lưới A\* 2D (`M`) |

---

## 2. Các tính năng đã có trong game

### 2.1. Nhân vật Chuột, Camera & Cảm giác chơi
- **Di chuyển & Thể lực (`MouseController.gd`):** Đi bộ, chạy nhanh (`sprint`), nhảy, cúi/chui có kiểm tra trần (`CeilingCheck`), leo dây điện dọc (`ClimbableWire`) và đi trên cầu dây điện trên cao (`ElectricalWire`).
- **Bộ Sprite 2D 512px (`Billboard8Dir.gd`):** Hiển thị 8 hướng đứng/di chuyển/nhảy và trạng thái bị bóp trong nắm tay đầu bếp (`mouse_caught_fist_8dir.png`), kèm bóng tròn định vị (`BlobShadow`) hỗ trợ căn khoảng cách nhảy.
- **Hệ thống Giãy giụa (`StruggleOverlay.gd`):** Khi bị Đầu bếp vồ trúng, người chơi phải bấm luân phiên `W/A/S/D` để vùng thoát trước khi hết thời gian; độ khó tăng theo số lần bị tóm, trọng lượng đồ mang theo và mức thể lực còn lại.
- **Camera 3D (`CameraRig.gd`):** Hỗ trợ 4 chế độ camera (mặc định *Smooth Turn* hoặc *Roblox Drag* giữ chuột phải), làm mượt chuyển động theo hàm mũ, làm mờ vật cản che tầm nhìn giữa camera và chuột, rung chấn **Trauma²** (khi thoát giãy giụa, rơi từ cao, bước chân Đầu bếp ở gần) và hiệu ứng **Hit-stop**.

### 2.2. Bản đồ 3 Tầng, Mạng lưới Lỗ chuột & Bề mặt địa hình
- **4 Phòng liên thông (`Kitchen_Greybox.tscn`):** Nhà bếp, Nhà ăn, Phòng khách và Nhà tắm nối với nhau qua cửa tự động (`RoomDoor.gd`) có khe hở chân cửa cho chuột chui.
- **Mỹ thuật & Bầu không khí (`KitchenEnvironmentDressing.gd`, `GoldenDustMotes.gd`):** Bếp gỗ hổ phách cổ điển với đèn thả đồng spotlight, nồi chảo, dao phay, giá treo nồi, tủ trên, hũ gia vị, xà gỗ trần, sương mù chiều sâu và hạt bụi vàng lơ lửng (`GPUParticles3D`).
- **Tầng 1 — Tầng Chuột (`y = 0.0m – 0.35m`):**
  - **4 tuyến đường hầm lỗ chuột (`MouseHoleTunnel.gd`):** Xuyên chân tường và phía sau quầy bếp (Bếp ↔ Phòng khách, Góc Cầu dao ↔ Sau Tủ lạnh ↔ Bếp Tây, Sau quầy Bắc qua Bếp gas/Bồn rửa, Nhà ăn ↔ Phòng khách), chặn tầm nhìn & bước đi của Đầu bếp đồng thời cắt đứt dự đoán của `VirtualMouse`.
  - **2 loại chỗ nấp (`HideZone.gd`):** *Gầm nông (`SHALLOW`)* chui nhanh nhưng vẫn có thể bị Đầu bếp cúi soi/vồ tới; *Gầm sâu chữ L (`DEEP_L_HIDE`)* có vách chắn tầm nhìn giúp an toàn hơn nhưng tốc độ di chuyển bên trong chậm hơn (`0.72x`).
- **Tầng 2 — Tầng Trung (`y = 0.8m – 1.2m`):** Đảo bếp trung tâm thông thoáng để dắt mũi Đầu bếp, cùng các cụm đồ vật vật lý đẩy được (`PushableProp.gd`) đặt sát mép Đảo bếp, quầy bếp và bàn ăn để đẩy rơi kích hoạt tiếng động (`prop_crash`) dụ Đầu bếp.
- **Tầng 3 — Tầng Cao (`y = 2.0m+`, `LevelExpansionBuilder.gd`):** Tuyến leo trèo liên thông từ dây điện cạnh Tủ lạnh → nóc Tủ lạnh → nóc tủ trên phía Bắc → cầu nối Giá treo nồi giữa bếp → kệ gia vị, gắn vùng lộ thiên cao (`DetectionZone` hệ số `x2.3`) và phát tiếng va chạm lớn (`mouse_high_fall`) nếu rơi từ trên cao xuống sàn.
- **Bề mặt & Tạp âm nền (`SurfaceZone.gd`, `AmbientNoiseZone.gd`):**
  - *Thảm Phòng khách (`CARPET`):* Giảm `45%` bán kính/độ ồn bước chân.
  - *Ván gỗ cọt kẹt (`CREAKY_WOOD`):* Kêu lớn khi đi bộ/chạy ngang qua; cúi người (`Crouch`) để đi qua không phát tiếng.
  - *Vũng nước dưới bồn rửa (`PUDDLE`):* Giảm `25%` tốc độ chạy và tăng tiếng động lép bép (`1.45x`).
  - *Nồi nước sôi trên bếp gas (`AmbientNoiseZone`):* Tạo vùng tạp âm nền (bán kính `3.0m`, kèm hiệu ứng hơi nước) giúp giảm `50%` độ ồn truyền tới Đầu bếp.

### 2.3. AI Ông Đầu Bếp OOP (`ChefController.gd` & `scripts/ai/`)
- **Tìm đường A\* 2D (`ChefGridPathfinder.gd`):** Tự động quét vật cản theo ô `0.5m` và mở thông các cửa `RoomDoor` mà không cần bake NavMesh thủ công.
- **Chuột Ảo (`VirtualMouse.gd`):** Nhập làm một khi thấy chuột thật, tách ra chạy dự đoán khi mất dấu, dừng lại ở cửa hầm chuột và bị hút tới vị trí phát ra âm thanh lớn (đồ vật rơi, cầu dao, đồng hồ hẹn giờ, bẫy sập).
- **Cảm biến & Thanh nghi ngờ (`ChefSuspicion.gd`):** Kết hợp tầm nhìn hình nón/raycast và thính giác qua `SoundEventBus` (có suy hao khi xuyên tường).
- **Kiến trúc State Pattern OOP (`scripts/ai/states/`):** `Patrol` (theo lịch trình `ChefScheduleStop`), `Investigate`, `Chase`, `Search` / `CrossRoomSearch`, `GrabAttempt`, `HighGrabAttempt`, `CheckHidespot` (nằm rạp soi gầm + bàn tay thò tách rời), `HoldingPlayer`, `Stunned`, `CooldownCurse` (lẩm bẩm manh mối), và `TrapAmbush` (rình & đặt bẫy), kết hợp cùng `ChefChaseSkillTree.gd` và `ChefPredictionSkillTree.gd`.

### 2.4. Giải đố 2 lớp, Blackout chiến thuật, Đồng hồ & Bẫy chuột
- **Lồng Phô Mai Hoàng Gia 2 lớp (`HelloNeighborPuzzleSystem.gd`):**
  1. Đẩy thùng gỗ kê chân sát tường Bắc để nhảy lên gạt **Cầu dao tổng** bằng `[E]` (có dây điện vàng phát sáng nối từ lồng phô mai tới cầu dao).
  2. Lẻn sang Phòng khách nhặt **Chìa khóa đồng** bằng `[E]`.
  3. Mở khóa lồng trên Đảo bếp bằng `[E]` để giải phóng **Phô Mai Hoàng Gia**.
- **Blackout chiến thuật (`AtmosphereDarknessController.gd`):**
  - Chui vào gầm tủ phủ vignette nâu sepia mượt mà.
  - Khi gạt cầu dao ngắt điện: toàn bộ đèn phòng/đèn thả tắt gần hết, chuột có tầm nhìn đêm yếu (`MouseNightVisionLight`); tầm nhìn Đầu bếp giảm từ `10.5m` xuống `3.8m` (tăng lại `8.5m` nếu chuột đứng gần ánh sáng sót lại như bếp gas hoặc khe cửa), nhưng thính giác tăng `+30%`.
  - Đầu bếp sẽ tự quay lại cầu dao bật điện (`~1.35s`); từ lần ngắt điện thứ 2 trở đi (`blackout_count >= 2`), Đầu bếp chuyển sang `TRAP_AMBUSH` để rình và đặt bẫy quanh góc bếp.
- **Đồng hồ hẹn giờ (`KitchenTimer.gd`):** Đặt trên quầy Tây và Bàn ăn; bấm `[Q]` để đếm ngược `5.0s`, sau đó reo lớn trong `3.0s` hút `VirtualMouse` và Đầu bếp về phía đồng hồ.
- **Bẫy chuột vật lý (`MouseTrapProp.gd`):** Do trạng thái `TRAP_AMBUSH` đặt (tối đa `2` bẫy), có ánh kim loại phản sáng nhẹ trong bóng tối để nhận diện; giẫm phải sẽ bị giữ chân, làm chậm và phát tiếng nổ lớn; đẩy bất kỳ `PushableProp` nào va vào bẫy sẽ phá hủy bẫy an toàn từ xa.
- **Kéo lùi Phô Mai Hoàng Gia (`HeavyFoodItem.gd`, `StashZone.gd`):** Nhấn `[Q]` để kéo lê miếng phô mai nặng (tốc độ giảm `40%`, không thể chạy nhanh hay nhảy, phát sóng âm kéo mỗi `0.5s`, buông ngay bằng `[Q]` hoặc chuột phải). Đưa phô mai vào **Vùng Tập Kết (`StashZone`)** cạnh cửa sau để bảo toàn và nhận `+3` thức ăn.

### 2.5. Manh mối, Nghe lén, 2 Lối thoát & Hệ thống Ending
- **Nghe lén tự nhiên (`PrototypeHUD.gd`):** Khi Đầu bếp ở trạng thái `COOLDOWN_CURSE` trong phạm vi `6.5m`, phụ đề lẩm bẩm chứa manh mối thực tế sẽ hiện mượt ở góc dưới màn hình.
- **3 Giấy Note (`NoteItem.gd`, `NoteViewerUI.tscn`):** Đặt trước Tủ lạnh, trên bàn Phòng khách và gần góc Cầu dao; nhấn `[Q]` để đọc nội dung và `[Q]`/`[Esc]` để đóng.
- **2 Lối thoát phân nhánh Ending (`Chewable.gd`, `EscapeZone.gd`, `EndingScreen.tscn`):**
  - *Lối thoát 1 — Khe cửa sau (Tầng sàn, mở sẵn):* Bấm `[Q]` để trốn bất cứ lúc nào. Nếu chưa bảo toàn Phô Mai Hoàng Gia hoặc chưa đủ chỉ tiêu thức ăn (`5` món) hoặc thoát bằng cửa sau → **Bad / Hungry Ending**.
  - *Lối thoát 2 — Ống thông gió trên cao (`y >= 2.0m`):* Leo tuyến tầng cao, **giữ `[Q]` trong `3.5s`** để gặm đứt dây lưới (`Chewable`), rồi bấm `[Q]` thoát khi đã bảo toàn Phô Mai Hoàng Gia và đủ `5` thức ăn → **Good / True Ending**.
- **Onboarding & Reset (`DeathMenu.tscn`, `GameManager.gd`):** Lần chết đầu tiên trong phiên chơi hiển thị gợi ý tìm Note lịch trình, cầu dao và lỗ chuột; hỗ trợ chơi lại (`reset_run()`) reset sạch toàn bộ trạng thái cầu dao, bẫy, phô mai, tiến độ gặm và các UI.

### 2.6. Bộ công cụ Debug trực quan
- **`M` (`DebugGridMinimap.gd`):** Minimap lưới A\* 2D hiển thị ô vật cản, đường đi A\*, hầm chuột, vùng bề mặt, vùng tạp âm, bẫy, vùng tập kết, lối thoát, góc nhìn Đầu bếp, Chuột thật và Chuột ảo.
- **`F2`:** Camera toàn cảnh từ trên cao.
- **`F3`:** Bảng thông số chi tiết (trạng thái chuột, thể lực, độ ồn, mức nghi ngờ, vùng nghe, trạng thái AI).
- **`F4` (`DebugVisionDrawer.gd`):** Vẽ nón tầm nhìn 3D (tự thu nhỏ khi Blackout), tia nhìn thẳng LOS, vòng tiếng ồn của chuột, vị trí/vector Chuột ảo, vòng tạp âm và vị trí bẫy trong không gian 3D.

---

## 3. Cấu trúc thư mục chính

```text
project/
├── project.godot                 # Cấu hình Input Map ([E] interact, [Q] env_interact), Autoloads & Physics Layers
├── assets/sprites/               # Bộ sprite 2D 512px của Chuột & Đầu bếp
├── scenes/
│   ├── main/Main.tscn            # Scene điều phối chính
│   ├── levels/Kitchen_Greybox.tscn
│   ├── player/MousePlayer.tscn
│   ├── ai/ChefAI.tscn
│   └── ui/                       # PrototypeHUD, StruggleOverlay, DeathMenu, NoteViewerUI, EndingScreen
├── scripts/
│   ├── autoload/                 # GameManager.gd, SoundEventBus.gd, TimeManager.gd
│   ├── player/                   # MouseController.gd, CameraRig.gd, Billboard8Dir.gd
│   ├── ai/                       # ChefController.gd, VirtualMouse.gd, ChefSuspicion.gd, states/*.gd (xem scripts/ai/README.md)
│   ├── interactables/            # HelloNeighborPuzzleSystem, PushableProp, HeavyFoodItem, StashZone, KitchenTimer, MouseTrapProp, MouseHoleTunnel, SurfaceZone, AmbientNoiseZone, NoteItem, Chewable, EscapeZone...
│   ├── main/                     # Main.gd, LevelExpansionBuilder.gd, KitchenEnvironmentDressing.gd, AtmosphereDarknessController.gd, GoldenDustMotes.gd
│   └── ui/                       # PrototypeHUD, DebugGridMinimap, DebugVisionDrawer, NoteViewerUI, EndingScreen, DeathMenu
└── tests/
    └── run_all_tests.gd          # Bộ kiểm thử tích hợp & hồi quy chạy headless
```

---

## 4. Chạy game & Kiểm thử Headless

1. **Chạy trong Godot Editor:** Mở `project/project.godot` bằng **Godot 4.6.2 (Standard/Mono)** và bấm **`F5`**.
2. **Chạy kiểm thử tự động (Headless CLI):**
   ```powershell
   Godot_v4.6.2-stable_mono_win64_console.exe --headless --path project -s res://tests/run_all_tests.gd
   ```

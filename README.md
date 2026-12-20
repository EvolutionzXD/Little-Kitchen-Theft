# Mad Kitchen (Little Kitchen Theft)

Game **Stealth / Explore / Puzzle** góc nhìn thứ ba kết hợp **Môi trường 3D viền mực đen (Ink Outline)** và **Nhân vật 2D Paper-3D Billboard (512px)**, phát triển trên **Godot 4.6 (GDScript — Forward Plus)**.

Người chơi vào vai một chú chuột nhỏ bắt đầu từ **Hẻm Bãi Rác ngoài trời** bên hông nhà hàng gỗ hổ phách cổ điển (*Ratatouille × Bendy*), phá cửa thông gió lẻn vào trong, tận dụng bóng tối, đồ vật vật lý, cầu dao cúp điện và các manh mối để đánh lạc hướng Lão Đầu Bếp (`ChefAI`), trộm **Phô Mai Hoàng Gia** và thoát thân.

---

## 1. Điều khiển (Controls)

| Phím / Thao tác | Chức năng |
| :--- | :--- |
| **`W / A / S / D`** | Di chuyển (nhấn luân phiên để giãy thoát khi bị tóm) |
| **`Shift`** (hoặc **`C`**) | **Sneak / Cúi người siêu chậm & im lặng** — chui gầm tủ, hầm chuột, khe dưới cửa |
| **`Ctrl`** | Chạy nước rút (`Sprint` — tốn thể lực, tạo tiếng ồn) |
| **`Space`** | Nhảy / Chuyển nhanh thoại ở Cutscene |
| **`[E]` (`interact`)** | Tương tác chính: gạt Cầu dao tổng, nhặt Chìa khóa đồng, mở Lồng Phô Mai, nhặt đồ kệ cao |
| **`[Q]` (`env_interact`)** | Tương tác môi trường: kích hoạt Đồng hồ hẹn giờ, Kéo/Buông Phô Mai Hoàng Gia, Đọc Note, Thoát ở lối thoát |
| **`Cuộn chuột`** | Đổi ô đang chọn trong **3 Vòng Tròn cầm đồ** |
| **`Chuột phải`** | Giữ để xoay camera (*Roblox Drag*) hoặc buông nhanh đồ nặng |
| **`1 - 4` / `V`** | Chuyển nhanh 4 chế độ Camera (Roblox Drag, Smooth Turn, Fixed 45°, Auto-Fix) |
| **`⚙ Cài đặt`** / **`Esc`** | Mở bảng Cài đặt & toàn bộ nút Debug / Tạm dừng |
| **`F2` / `F3` / `F4` / `M`** | Phím tắt Debug: Camera toàn cảnh (`F2`), Bảng thông số (`F3`), Tầm nhìn & Âm thanh 3D (`F4`), Minimap lưới A\* 2D (`M`) |

---

## 2. Các tính năng đã có trong game

### 2.1. Màn Giới Thiệu Hẻm Bãi Rác Ngoài Trời (`AlleyIntroSequence.gd`)
- **Không gian ngoài trời có bầu trời đêm trăng sao (`night_sky_vintage.gdshader`):** Con hẻm hẹp nằm ngang kẹp giữa 2 bức tường nhà, mở thẳng ra **Con Đường Phố Đêm** có vạch kẻ vàng và **xe hơi cổ đèn pha sáng chạy qua** (tự tắt khi chuột vào trong nhà để nhẹ máy).
- **Câu đố vật lý quán tính:** Chuột đẩy thùng gỗ kê chân leo lên nóc **Thùng Rác Lớn** (đặt đối diện trực diện cửa thông gió), đẩy **Quả Cầu Sắt Nặng** trượt thẳng theo **Tấm Ván Dốc** để tích quán tính đập vỡ bung **Cửa Thông Gió Lỏng**.
- **Chuyển cảnh vào nhà hàng:** Sau khi lưới sắt vỡ, **mặt đất rung chuyển liên tục** theo nhịp bước chân khổng lồ cho tới khi chuột chui vào trong nhà trốn; lúc này Đầu Bếp cúi xuống ngoài hẻm (`chef_bend_8dir.png`) sửa và **bịt kín cửa thông gió**, khóa lối quay ra bãi rác.

### 2.2. Bản đồ Nhà Hàng `32m × 25m` & Mỹ thuật Viền Mực Đen (`RestaurantMapBuilder.gd`)
- **Phong cách đồng nhất 2D–3D:** Toàn bộ tường, cửa, nội thất và model 3D gắn shader viền mực đen (`ink_outline.gdshader`) trên nền bảng màu **vàng gỗ cổ – hổ phách – đồng thau – nâu mực tối**, kết hợp **8 model 3D low-poly CC0 (KayKit Restaurant Bits)** (dao, thớt, giá úp đĩa, ghế bar, thùng gỗ, bếp, tủ lạnh...) và hạt bụi vàng (`GoldenDustMotes.gd`).
- **Bố cục đầy đủ theo sơ đồ nhà hàng:**
  - **Đông Bắc — `STORAGE` (Kho nguyên liệu):** 3 ngăn kệ kho có gầm trốn + **Cầu Dao Tổng** trên tường Bắc.
  - **Đông Giữa — `KITCHEN` (Bếp chính):** Vách ngăn chữ L, bếp gas 4 lò + nồi súp đồng đang sôi (`AmbientNoiseZone`), chảo gang, bồn rửa + chồng đĩa, tủ lạnh, **Đảo Bếp trung tâm** có dao phay cắm thớt, giá treo chảo đồng và **Lồng Phô Mai Hoàng Gia khóa 2 lớp**.
  - **Đông Nam — `RESTROOMS`, `MNG OFFICE`, `EMPLOYEE BREAK AREA`:** 2 nhà vệ sinh đối xứng, **Văn phòng Quản lý** (bàn chữ L giữ **Chìa Khóa Đồng**), khu nghỉ nhân viên, **Vùng Tập Kết (`StashZone`)** và **Khe Cửa Hậu thoát hiểm**.
  - **Tây Bắc — `PATIO / DINING NORTH`:** 2 đài phun nước bán nguyệt và các cụm bàn ăn 4 ghế xoay chéo 45°.
  - **Giữa Tây — `FOYER / ENTRY LOBBY`:** Tiền sảnh cửa đôi, quầy lễ tân gỗ và ghế chờ.
  - **Tây Nam — `MAIN DINING & U-BAR HALL`:** **Quầy Bar hình chữ U** có đảo pha chế, hàng chai rượu & ghế bar, các bàn ăn có đĩa/nến và **Đài Phun Nước tròn trung tâm**.
- **Cửa tự động (`RoomDoor.tscn`):** Có viền mực đen và **khe hở chân cửa `0.42m`** để chuột chui qua dễ dàng.

### 2.3. Nhân vật Chuột, Vật lý Đẩy Đồ & UI 3 Vòng Tròn
- **Di chuyển & Vật lý (`MouseController.gd`, `PushableProp.gd`):** Đi bộ, `Shift` sneak cực chậm không gây tiếng, `Ctrl` chạy nhanh, nhảy, đẩy đồ vật vật lý có giới hạn vận tốc (không bị văng), đẩy rơi chai/hũ/lon phát tiếng nổ (`prop_crash`) dụ Đầu bếp.
- **UI tối giản 3 Vòng Tròn (`MouseInventoryRingsUI.gd`, `PrototypeHUD.gd`):** Ẩn bảng thông số chữ cũ, chỉ hiển thị **3 vòng tròn viền mực đen** ở cạnh dưới cho 3 món chuột đang cầm (tự cập nhật khi nhặt Chìa Khóa Đồng, Phô Mai...).
- **Camera & Game Feel (`CameraRig.gd`, `GameManager.gd`):** Làm mượt hàm mũ độc lập FPS, rung chấn **Trauma²** theo bước chân Đầu bếp khổng lồ & va chạm, cùng hiệu ứng **Hit-stop**.

### 2.4. AI Ông Đầu Bếp OOP (`ChefController.gd` & `scripts/ai/`)
- **Tìm đường A\* 2D (`ChefGridPathfinder.gd`):** Quét ô `0.5m` tự động tránh tường/bàn và đi xuyên cửa mở.
- **Chuột Ảo (`VirtualMouse.gd`) & Thính giác thực tế (`ChefSuspicion.gd`):** Không nghe tiếng bước chân chuột xuyên phòng khác; nghe âm thanh lớn chỉ biết **hướng ước lượng** chứ không biết tọa độ GPS chính xác.
- **Blackout & Schedule bật cầu dao (`AtmosphereDarknessController.gd`):**
  - Chui gầm tủ phủ vignette tối màu nâu mực.
  - Khi gạt cầu dao cúp điện toàn nhà: đèn phòng tắt tối thui, chuột chỉ thấy lờ mờ xung quanh (`MouseNightVisionLight`), Đầu Bếp bị giảm mạnh tầm nhìn, đi chậm mò mẫm và **ưu tiên quay lại Kho bật Cầu Dao** trong lịch trình (`PATROL`).
- **Hệ thống nâng cao:** State Pattern OOP (`scripts/ai/states/`), `ChefAnnoyanceSystem.gd`, `ChefChaseSkillTree.gd`, `ChefPredictionSkillTree.gd`, bẫy chuột (`MouseTrapProp.gd`), đồng hồ hẹn giờ (`KitchenTimer.gd`) và phô mai 3D (`CheeseCollectible.gd`).

### 2.5. Cutscene Bị Bắt (Song ngữ VI/EN) & Tranh Ending Cinematic
- **Khi bị bắt (`DeathMenu.gd`):** Bỏ màn hình "Bạn đã thua" khô khan → chuyển sang **Cutscene 3 pha**: tranh Đầu bếp sải bước cầm chặt chuột (`bad_ending_carry.jpg`) → tranh chuột nằm bẹp trong thùng rác (`ending_bad.jpg`) → màn hình tối đen kèm **hội thoại manh mối giữa Đầu Bếp & Sếp (phụ đề Tiếng Việt + Tiếng Anh)** xoay vòng theo số lần bị tóm, rồi tỉnh dậy ở Bãi Rác!
- **Màn hình Kết thúc (`EndingScreen.gd`):** Hiển thị tranh vẽ tay toàn màn hình cho cả **Good Ending** (`ending_good.jpg` — góc rộng nhìn nhà hàng ấm áp từ xa dưới trời đêm trăng sao) và **Bad Ending** (`ending_bad.jpg`).

### 2.6. Âm thanh (`AudioManager.gd` & `assets/audio/sfx/`)
- Tích hợp **21 hiệu ứng âm thanh `.ogg` miễn phí CC0 (Kenney Audio)** tự động nạp bởi `AudioManager` (bước chân chuột/đầu bếp, cửa gỗ, cọt kẹt, rơi nồi/kim loại, công tắc cầu dao, bẫy chuột, lật giấy Note, cúp điện, cảnh báo...).

---

## 3. Cấu trúc thư mục chính

```text
project/
├── project.godot                 # Input Map (Shift sneak, Ctrl sprint, [E]/[Q]), Autoloads & Physics Layers
├── assets/
│   ├── audio/sfx/                # 21 file SFX .ogg CC0 (Kenney Audio) + AUDIO_LIST.md
│   ├── models/                   # cheese_wedge/ + kaykit_restaurant/ (8 model low-poly CC0)
│   ├── sprites/                  # Bộ sprite 2D 512px của Chuột & Đầu bếp
│   └── ui/                       # ending_good.jpg, ending_bad.jpg, bad_ending_carry.jpg
├── shaders/                      # ink_outline.gdshader, night_sky_vintage.gdshader
├── scenes/
│   ├── main/Main.tscn
│   ├── levels/Kitchen_Greybox.tscn
│   ├── props/RoomDoor.tscn, HideZone.tscn, ElectricalWire.tscn
│   ├── player/MousePlayer.tscn
│   ├── ai/ChefAI.tscn
│   └── ui/                       # PrototypeHUD, StruggleOverlay, DeathMenu, EndingScreen, MainMenu, PauseMenu...
├── scripts/
│   ├── autoload/                 # GameManager.gd, SoundEventBus.gd, TimeManager.gd, AudioManager.gd
│   ├── player/                   # MouseController.gd, CameraRig.gd, Billboard8Dir.gd
│   ├── ai/                       # ChefController.gd, VirtualMouse.gd, ChefSuspicion.gd, ChefGridPathfinder.gd, states/*.gd
│   ├── interactables/            # AlleyIntroSequence, HelloNeighborPuzzleSystem, PushableProp, HeavyFoodItem, StashZone, KitchenTimer, MouseTrapProp, CheeseCollectible...
│   ├── main/                     # Main.gd, RestaurantMapBuilder.gd, LevelExpansionBuilder.gd, AtmosphereDarknessController.gd, OutOfBoundsDeadzone.gd, GoldenDustMotes.gd
│   └── ui/                       # PrototypeHUD, MouseInventoryRingsUI, DebugGridMinimap, DebugVisionDrawer, DeathMenu, EndingScreen...
└── tests/
    └── run_all_tests.gd          # Bộ kiểm thử hồi quy chạy headless
```

---

## 4. Chạy game & Kiểm thử

1. **Chạy trong Godot Editor:** Mở `project/project.godot` bằng **Godot 4.6** và bấm **`F5`**.
2. **Kiểm tra cấu trúc project:**
   ```powershell
   python ".agents/skills/godot-nodes-scenes/scripts/check_godot_project.py" "project"
   ```
3. **Chạy kiểm thử Headless CLI:**
   ```powershell
   Godot_v4.6.2-stable_mono_win64_console.exe --headless --path project -s res://tests/run_all_tests.gd
   ```

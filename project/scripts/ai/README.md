# Tài Liệu Hệ Thống AI Ông Đầu Bếp (Chef AI)

Tài liệu này mô tả kiến trúc **OOP State Pattern**, sơ đồ trạng thái, bộ sprite 2D Paper-3D và hướng dẫn chia việc cho các thành viên phát triển AI **Ông Đầu Bếp (`ChefAI`)**.

---

## 1. Sơ Đồ Trạng Thái AI Đầu Bếp

```mermaid
flowchart LR
    PATROL["Lịch trình\n(ChefPatrolState)"]
    CHASE["Truy đuổi\n(ChefChaseState)\nĐộ khó tăng theo độ phá hoại"]
    CATCH["Bắt chuột\n(ChefCatchState)"]
    CONFUSED["Khó hiểu / Dự đoán\n(ChefPredictConfusedState)\nĐộ khó tăng theo số lần bắt hụt"]
    CURSE["Rửa tay vô nhà vệ sinh\nChửi rủa\n(ChefCooldownCurseState)"]
    AMBUSH["Canh me / Đặt bẫy\n(ChefTrapAmbushState)"]
    DEAD["Chuột chết\n(GameManager.DEAD)"]

    PATROL -->|Phát hiện| CHASE
    CHASE -->|Đủ gần / Vồ trúng| CATCH
    CHASE -->|Mất dấu| CONFUSED
    CONFUSED -->|Tìm thấy| CHASE
    CONFUSED -->|Tìm quá lâu & không thấy| CURSE
    CURSE -->|Rửa tay xong| PATROL

    CONFUSED -->|Độ khó chịu đạt cấp X| AMBUSH
    AMBUSH -->|Thấy chuột / Sập bẫy| CHASE
    AMBUSH -->|Hết thời gian canh| CONFUSED
    AMBUSH -->|Bẫy giết ngay| DEAD
    CHASE -->|Giãy giụa thất bại| DEAD
```

---

## 2. Kiến Trúc OOP (Mỗi Hành Vi Là 1 Class)

Toàn bộ AI Đầu Bếp nằm trong `project/scripts/ai/`:

```text
project/scripts/ai/
├── ChefController.gd            # Bộ điều phối chính (di chuyển, cảm biến tầm nhìn/âm thanh, chuyển trạng thái)
├── ChefBillboard.gd             # Điều khiển 2D Billboard 8 hướng & bàn tay rướng tách rời (ReachingHandSprite)
├── ChefSuspicion.gd             # Thanh nghi ngờ (tầm nhìn + nghe tiếng động từ SoundEventBus)
├── ChefScheduleStop.gd          # Resource cấu hình từng điểm dừng lịch trình (chỉnh bằng tay trong Inspector)
├── ChefGridPathfinder.gd        # Thuật toán tìm đường ngắn nhất 2D (AStarGrid2D) né bàn/tủ & xuyên cửa tự mở
├── VirtualMouse.gd              # Class Chuột Ảo: nhập làm 1 khi thấy chuột thật, tách ra chạy thẳng 10s khi mất dấu!
├── ChefChaseSkillTree.gd        # [JOB BẠN #1] Cây kỹ năng TRUY ĐUỔI (theo độ phá hoại của chuột)
├── ChefPredictionSkillTree.gd   # [JOB BẠN #2] Cây kỹ năng DỰ ĐOÁN & ĐẶT BẪY (theo số lần bắt hụt)
└── states/
    ├── ChefStateBase.gd             # Class cha trừu tượng (enter / exit / physics_update / get_state_label)
    ├── ChefPatrolState.gd           # Hành vi: Đi theo Lịch trình (nấu bếp, ngồi bàn sếp, đi vệ sinh)
    ├── ChefChaseState.gd            # Hành vi: Truy đuổi chuột
    ├── ChefPredictConfusedState.gd  # Hành vi: Suy đoán vận tốc khi mất dấu & Khó hiểu (???)
    ├── ChefCooldownCurseState.gd    # Hành vi: Đi vô nhà vệ sinh rửa tay & chửi rủa
    ├── ChefTrapAmbushState.gd       # Hành vi [Nhánh Đỏ]: Canh me / Đặt bẫy
    └── ChefCatchState.gd            # Hành vi: Vồ bắt, mò gầm tủ, giữ chuột
```

---

## 3. Hướng Dẫn Chia Việc Cho Team (Không Conflict Git)

### Job Bạn #1 — Nhánh TRUY ĐUỔI (Độ khó tăng theo mức độ phá hoại của chuột)
* **File phụ trách chính:**
  * `scripts/ai/ChefChaseSkillTree.gd`
  * `scripts/ai/states/ChefChaseState.gd`
* **Các hàm & biến đã chừa sẵn:**
  * `destruction_score`: Điểm phá hoại của chuột (gọi `add_destruction(amount)` khi chuột trộm đồ ăn, gặm dây, làm đổ đồ...).
  * `get_chase_speed()`: Trả về tốc độ chạy đuổi theo cây kỹ năng (hiện trả về `base_run_speed = 3.5`).
  * `get_chase_rage_tint()`: Đổi màu/hiệu ứng độ điên của Đầu bếp khi truy đuổi.

### Job Bạn #2 — Nhánh DỰ ĐOÁN & CANH ME / ĐẶT BẪY (Độ khó tăng theo số lần bắt hụt)
* **File phụ trách chính:**
  * `scripts/ai/ChefPredictionSkillTree.gd`
  * `scripts/ai/states/ChefPredictConfusedState.gd`
  * `scripts/ai/states/ChefTrapAmbushState.gd`
* **Các hàm & biến đã chừa sẵn:**
  * `missed_catch_count`: Tự động tăng mỗi khi Đầu bếp tìm chuột quá lâu mà không thấy.
  * `annoyance_level`: Độ khó chịu của Đầu bếp.
  * `predict_target(last_seen_pos, last_seen_vel, space_state)`: Bản cơ bản đang dự đoán thẳng theo vận tốc + chặn tường. Có thể nâng cấp để đoán góc cua, đoán gầm tủ gần nhất hoặc đoán hướng chạy về lối thoát!
  * `should_enter_trap_ambush()`: Khi trả về `true` (độ khó chịu đạt cấp X), `ChefController` sẽ tự động chuyển sang **Nhánh Đỏ (`ChefTrapAmbushState`)**!

---

## 4. Cách Chỉnh Lịch Trình Đầu Bếp Bằng Tay Trong Godot

1. Mở `scenes/main/Main.tscn` → chọn node **`ChefAI`**.
2. Ở khung **Inspector** bên phải, mở mục **`Manual Timetable`**:
   * `Use Manual Timetable`: Bật (`true`).
   * `Timetable`: Thêm/xóa các phần tử `ChefScheduleStop`, điền:
     * `Stop Name`: Tên điểm dừng (vd: `"Nấu bếp"`, `"Ngồi vô bàn"`, `"Đi vệ sinh"`).
     * `Target Position`: Tọa độ `(X, Y, Z)` trên bản đồ.
     * `Stay Duration`: Thời gian đứng lại (giây).
     * `Facing Angle Deg`: Góc quay mặt khi đứng lại.
     * `Activity`: `STAND_IDLE`, `COOK_STOVE`, `SIT_DESK`, `RESTROOM`.
3. Đầu bếp đi ngang qua các cửa `KitchenDoor` sẽ **tự động mở cửa đi qua và tự đóng sau lưng**.

---

## 5. Bộ Sprite 2D Paper-3D Của Đầu Bếp (`512×512` / khung)

Tất cả sprite nằm trong `project/assets/sprites/` và được `ChefBillboard.gd` tự động chọn theo trạng thái:

| File Sprite | Lưới | Dùng cho trạng thái |
| :--- | :---: | :--- |
| `chef_idle_8dir.png` | 4×2 (8 hướng) | Đứng yên / Lịch trình dừng |
| `chef_walk_5dir.png` | 4×5 (5 hướng × 4 frame) | Đi bộ tuần tra / Đi rửa tay (3 hướng trái tự lật ngang) |
| `chef_run_5dir.png` | 4×5 (5 hướng × 4 frame) | Chạy truy đuổi / Suy đoán |
| `chef_bend_8dir.png` | 4×2 (8 hướng) | Lấy đà vồ (`WINDUP`) / Cảnh báo soi gầm (`HIDE_TELEGRAPH`) |
| `chef_armless_8dir.png` | 4×2 (8 hướng) | Trống ống tay áo khi mô phỏng bàn tay rời (`BEND_GRAB`, `HOLD_SHAKE`) |
| `chef_prone_4dir.png` | 4×1 (4 hướng) | Nằm rạp xuống sàn soi gầm tủ (`HIDE_PEEK`, `HIDE_GRAB`) |
| `chef_reach_hand_4dir.png` | 4×1 (4 tư thế) | Bàn tay đầy lông tách rời (`ReachingHandSprite`) thò thẳng vào gầm tủ |
| `mouse_caught_fist_8dir.png` | 4×2 (8 hướng) | Skin chuột bị bóp mắt lồi trong nắm tay Đầu bếp |

---
description: Quy tắc làm việc Git tự động và các ràng buộc kỹ thuật Godot 4.6 cho dự án Little-Kitchen-Theft (Mad Kitchen).
---

# Little-Kitchen-Theft (Mad Kitchen) — Project Rules

## 1. Quy trình Git bắt buộc sau mỗi chỉnh sửa
- Sau mỗi lần chỉnh sửa code/scene/cấu hình và **đã xác minh chạy không lỗi** bằng Godot (`D:\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe`), **tự động `git add` các file liên quan, `git commit` với mô tả rõ ràng, và `git push origin main`** mà không cần hỏi lại người dùng.
- Trước khi push, nếu `origin/main` có commit mới hơn, thực hiện `git fetch` + `git merge origin/main`, giải quyết xung đột cẩn thận (giữ đủ tính năng mới và bản sửa lỗi), chạy lại kiểm thử xác minh rồi mới push.
- Không commit các file tạm hoặc `.import` rác phát sinh ngoài ý muốn trừ khi có asset mới đi kèm.

## 2. Ràng buộc kỹ thuật Godot 4.6 của dự án
- **Autoload âm thanh:** Luôn dùng `/root/AudioManager` (`play_sfx_2d`, `play_sfx_3d`), **không** gọi `/root/ProceduralAudio` (không tồn tại).
- **An toàn `get_viewport()` & Cutscene Input:**
  - Trong `_unhandled_input`, luôn lưu `var vp := get_viewport(); if vp: vp.set_input_as_handled()` **trước** khi gọi hàm có thể reload/gỡ scene (`reset_run`, `reload_current_scene`, `queue_free`).
  - Khi cutscene đang chạy (`DeathMenu`, `Act0IntroSequence`), chặn toàn bộ `InputEventKey` để phím bấm lung tung không lọt xuống gameplay/camera/debug.
  - Trước khi `emit()` tín hiệu có thể làm reload scene (như `reset_confirmed`), luôn lấy sẵn tham chiếu `GameManager` và `SceneTree`.
- **InputMap & Vật phẩm cầm tay (`CarryableItem`):**
  - Action `"drag"` trong `project.godot` gắn với Chuột Phải (trùng xoay camera mặc định). **Không** dùng `"drag"` để thả `CarryableItem` — chỉ dùng phím `KEY_Q` (`[Q] Drop`) hoặc tương tác `[E]` có chủ đích (như `[E] Bỏ vào lon`).
  - Kiểm tra `InputMap.has_action(...)` trước khi gọi `is_action_pressed(...)` để tránh spam lỗi trên mỗi sự kiện chuột.
- **Physics Interpolation & Rò rỉ Audio:**
  - Vì `physics/common/physics_interpolation=true`, mọi `Camera3D` cập nhật trong `_process()` phải đặt `physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF`.
  - Các `AudioStreamPlayer` tạo thủ công (như nhạc nền hẻm, thoại rượt đuổi) phải kiểm tra `DisplayServer.get_name() != "headless"` trước khi `.play()` và dừng + gán `stream = null` trong `_exit_tree()` để tránh `ObjectDB instances leaked at exit`.

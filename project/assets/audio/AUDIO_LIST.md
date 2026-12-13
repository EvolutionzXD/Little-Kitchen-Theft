# Mad Kitchen — Danh sách file âm thanh chuẩn (`res://assets/audio/`)

`AudioManager` tự động ưu tiên tải file thật nếu tồn tại theo đường dẫn dưới đây (`.ogg` được ưu tiên trước `.wav`). Nếu chưa có file, hệ thống sẽ tự động tổng hợp âm thanh procedural tương ứng trong RAM để không phát sinh lỗi thiếu tài nguyên.

## 1. Hiệu ứng 3D & 2D (`res://assets/audio/sfx/<id>.ogg` hoặc `.wav`)
- `mouse_walk.ogg` — Tiếng bước chân chuột đi thường
- `mouse_sprint.ogg` — Tiếng bước chân chuột chạy nhanh
- `mouse_crouch.ogg` — Tiếng bước chân chuột cúi người nhẹ
- `mouse_climb.ogg` — Tiếng leo dây điện / thùng gỗ
- `mouse_high_fall.ogg` — Tiếng rơi từ tầng cao xuống sàn
- `heavy_drag.ogg` — Tiếng kéo lê Phô Mai Hoàng Gia
- `chew_vent.ogg` — Tiếng gặm lưới ống thông gió
- `wire_chew.ogg` — Tiếng gặm dây điện
- `creaky_wood.ogg` — Tiếng ván gỗ cọt kẹt phòng khách
- `prop_crash.ogg` — Tiếng đồ vật rơi vỡ (lon thiếc, hũ gia vị, đĩa)
- `breaker_clack.ogg` — Tiếng gạt cầu dao cơ học
- `kitchen_timer.ogg` — Tiếng chuông đồng hồ hẹn giờ reo vang
- `timer_tick.ogg` — Tiếng tích tắc mỗi giây khi đếm ngược
- `mouse_trap_snap.ogg` — Tiếng bẫy chuột sập trúng
- `mouse_trap_disarm.ogg` — Tiếng phá bẫy chuột bằng đồ vật
- `wire_spark.ogg` — Tiếng tia lửa điện xẹt
- `wire_distraction.ogg` — Tiếng đánh lạc hướng gần dây điện
- `chef_door.ogg` — Tiếng cửa bếp đóng mở
- `boiling_pot.ogg` — Tiếng nồi nước sôi lăn tăn (loop 3D)
- `chef_footstep.ogg` — Tiếng bước chân nặng trầm của Đầu bếp
- `chef_mutter.ogg` — Tiếng Đầu bếp lẩm bẩm càu nhàu (`COOLDOWN_CURSE`)
- `chef_alert.ogg` — Tiếng cảnh báo `!` khi Đầu bếp phát hiện chuột
- `heartbeat.ogg` — Tiếng tim đập thình thịch (2D)
- `blackout_down.ogg` — Tiếng cúp điện / sụt nguồn (2D)
- `blackout_up.ogg` — Tiếng đóng điện sáng lại (2D)
- `ui_click.ogg` — Tiếng bấm nút giao diện
- `note_flip.ogg` — Tiếng lật giấy Note
- `struggle_tap.ogg` — Tiếng nhịp bấm `W/A/S/D` khi vùng vẫy

## 2. Nhạc nền động (`res://assets/audio/bgm/<id>.ogg` hoặc `.wav`)
- `bgm_patrol.ogg` — Nhạc nền bếp cổ điển êm dịu khi Đầu bếp tuần tra
- `bgm_tension.ogg` — Nhạc nền căng thẳng khi Đầu bếp nghi ngờ / tìm kiếm
- `bgm_chase.ogg` — Nhạc nền dồn dập khi bị truy đuổi

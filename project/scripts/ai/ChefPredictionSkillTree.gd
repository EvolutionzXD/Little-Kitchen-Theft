extends Node
class_name ChefPredictionSkillTree
## [TEAM TASK 2] Cây kỹ năng DỰ ĐOÁN — Độ khó tăng theo số lần bắt hụt chuột (+ nhánh Canh me / Đặt bẫy).
## Hiện tại chỉ cài đặt bản CƠ BẢN. Bạn phụ trách nhánh Dự đoán hãy mở rộng các kỹ năng tại đây!

@export var base_prediction_lead_time: float = 0.75
@export var base_max_prediction_distance: float = 3.0
@export var base_give_up_time: float = 10.0

## Số lần bắt hụt chuột & độ khó chịu của Đầu bếp
var missed_catch_count: int = 0
var annoyance_level: int = 0


func record_missed_catch() -> void:
	missed_catch_count += 1
	# TODO [Team Task 2]: Tính tăng annoyance_level & mở khóa kỹ năng dự đoán nâng cao


func predict_target(last_seen_pos: Vector3, last_seen_vel: Vector3, space_state: PhysicsDirectSpaceState3D) -> Vector3:
	# Bản cơ bản: dự đoán vị trí chuột = vị trí cuối + vận tốc * thời gian (chặn tường)
	var offset := last_seen_vel * base_prediction_lead_time
	offset.y = 0.0
	if offset.length() > base_max_prediction_distance:
		offset = offset.normalized() * base_max_prediction_distance
	var raw_pred := last_seen_pos + offset

	if space_state != null and offset.length_squared() > 0.04:
		var q := PhysicsRayQueryParameters3D.create(
			last_seen_pos + Vector3(0.0, 0.2, 0.0),
			raw_pred + Vector3(0.0, 0.2, 0.0),
			1
		)
		q.collide_with_areas = false
		var hit := space_state.intersect_ray(q)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"]
			return hit_pos - offset.normalized() * 0.25
	return raw_pred


func get_give_up_time() -> float:
	# TODO [Team Task 2]: Tăng thời gian kiên trì tìm kiếm theo cây kỹ năng Dự đoán
	return base_give_up_time


func should_enter_trap_ambush() -> bool:
	# TODO [Team Task 2]: Khi annoyance_level đạt cấp X -> chuyển sang trạng thái Canh me / Đặt bẫy!
	return false

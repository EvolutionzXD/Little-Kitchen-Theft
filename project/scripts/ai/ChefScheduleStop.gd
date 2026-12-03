extends Resource
class_name ChefScheduleStop
## One editable stop on the Chef's manual timetable (editable in Godot Inspector).

enum Activity {
	STAND_IDLE,
	COOK_STOVE,
	SIT_DESK,
	RESTROOM,
}

@export var stop_name: String = "Điểm dừng"
@export var target_position: Vector3 = Vector3.ZERO
@export var stay_duration: float = 4.5
@export var facing_angle_deg: float = 0.0
@export var activity: Activity = Activity.STAND_IDLE


static func create(p_name: String, p_pos: Vector3, p_stay: float = 4.5, p_facing_deg: float = 0.0, p_act: Activity = Activity.STAND_IDLE) -> ChefScheduleStop:
	var s := ChefScheduleStop.new()
	s.stop_name = p_name
	s.target_position = p_pos
	s.stay_duration = p_stay
	s.facing_angle_deg = p_facing_deg
	s.activity = p_act
	return s

extends VBoxContainer

enum Display { COMPACT, DETAIL, OFF }

const SAMPLE_US := 250000
const TEST_US := 10000000

var _body: CharacterBody3D
var _mode: int = Display.COMPACT
var _sample_start := 0
var _frames := 0
var _test_start := 0
var _test_frames := 0
var _last_frame := 0
var _worst_us := 0
var _peak_speed := 0.0

@onready var _live: Label = $Strip/Body/Row/Live
@onready var _details: Label = $Strip/Body/Details
@onready var _result: Label = $Strip/Body/Result


func _ready() -> void:
	set_process(false)
	if OS.is_debug_build():
		Input.joy_connection_changed.connect(_refresh_pad.unbind(2))


func bind_flight(body: CharacterBody3D) -> void:
	_body = body
	_refresh_pad()
	_update_layout()


func stop() -> void:
	set_process(false)
	hide()
	_body = null
	_test_start = 0
	_result.hide()


func _refresh_pad() -> void:
	var connected := not Input.get_connected_joypads().is_empty()
	$Guide/Stack/Header/Status.text = "Pad connected" if connected else "No gamepad"


func toggle_guide() -> void:
	$Guide.visible = not $Guide.visible
	_update_layout()


func cycle_stats() -> void:
	if _test_start != 0:
		return
	_result.hide()
	_mode = (_mode + 1) % Display.size()
	_update_layout()


func _update_layout() -> void:
	var enabled := _mode != Display.OFF
	$Strip.visible = enabled
	_details.visible = _mode == Display.DETAIL
	visible = enabled or $Guide.visible
	if enabled and not is_processing():
		_sample_start = Time.get_ticks_usec()
		_frames = 0
		_live.text = "– FPS"
	set_process(enabled)


func start_test() -> void:
	_mode = Display.COMPACT
	$Guide.hide()
	# Begin at the next frame boundary so the menu click isn't a partial sample.
	_test_start = -1
	_test_frames = 0
	_worst_us = 0
	_peak_speed = 0.0
	_result.text = "Flight test   10 s"
	_result.show()
	_update_layout()


func _process(_delta: float) -> void:
	if not is_instance_valid(_body):
		stop()
		return
	# Measure elapsed wall time, independent of game time scale and physics ticks.
	var now := Time.get_ticks_usec()
	_frames += 1
	var elapsed := now - _sample_start
	if _test_start == -1:
		_test_start = now
		_last_frame = now
	elif _test_start > 0:
		_record_frame(now, elapsed >= SAMPLE_US)
	if elapsed < SAMPLE_US:
		return
	var ms := elapsed / (1000.0 * _frames)
	_live.text = "%.0f FPS   %.1f ms" % [1000.0 / ms, ms]
	_sample_start = now
	_frames = 0
	if _details.visible:
		var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var memory := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
		_details.text = "Speed %5.1f m/s    Alt %5.1f m\nDraws %5d        Mem %5.1f MiB" % [
			_horizontal_speed(), _body.global_position.y, calls, memory
		]


func _horizontal_speed() -> float:
	return Vector2(_body.velocity.x, _body.velocity.z).length()


func _record_frame(now: int, refresh: bool) -> void:
	_test_frames += 1
	_worst_us = maxi(_worst_us, now - _last_frame)
	_last_frame = now
	_peak_speed = maxf(_peak_speed, _horizontal_speed())
	var duration := now - _test_start
	if duration >= TEST_US:
		_result.text = "Avg %.1f FPS   Worst %.1f ms\nPeak speed %.1f m/s" % [
			_test_frames * 1000000.0 / duration, _worst_us / 1000.0, _peak_speed
		]
		_test_start = 0
	elif refresh:
		_result.text = "Flight test   %d s" % ceili((TEST_US - duration) / 1000000.0)

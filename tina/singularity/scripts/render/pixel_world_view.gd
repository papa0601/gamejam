extends RefCounted

const BASE := Vector2i(480, 270)

var _near := false
var _initialized := false
var _lower_boundary_px := 1350.0
var _hysteresis_px := 60.0

## Physics provides the boundary and half-band in runtime pixels.
func configure_zoom_thresholds(lower_boundary_px: float, hysteresis_px: float) -> void:
	_lower_boundary_px = lower_boundary_px
	_hysteresis_px = hysteresis_px
	_initialized = false

## Without configuration, callers use GDD altitude and the legacy 1350 ± 60
## thresholds. After configuration, pass the same runtime units as the thresholds.
## The returned world buffer size is always in logical pixels.
func requested_size(radius: float, tactical: bool) -> Vector2i:
	if not _initialized:
		_near = radius < _lower_boundary_px
		_initialized = true
	elif _near and radius >= _lower_boundary_px + _hysteresis_px:
		_near = false
	elif not _near and radius <= _lower_boundary_px - _hysteresis_px:
		_near = true
	if _near:
		return BASE if tactical else Vector2i(240, 135)
	return BASE * 2 if tactical else BASE

## Control/TextureRect placement is in physical pixels. Center unscaled pixels
## in small windows and crop the available world span instead of downsampling.
static func layout(requested: Vector2i, output: Vector2i) -> Dictionary:
	var scale_factor := maxi(1, floori(minf(float(output.x) / requested.x, float(output.y) / requested.y)))
	var world := Vector2i(
		clampi(floori(float(output.x) / scale_factor), 1, requested.x),
		clampi(floori(float(output.y) / scale_factor), 1, requested.y)
	)
	var content := world * scale_factor
	return {"world_size": world, "scale": scale_factor, "rect": Rect2i(Vector2i((output - content) / 2.0), content)}

extends RefCounted

const CYAN := Color("#22D3EE")
const CORAL := Color("#FB7185")

static func clearance_color(can_enter: bool) -> Color:
	return CYAN if can_enter else CORAL

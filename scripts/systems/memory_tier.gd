extends RefCounted
## MemoryTier (P0-05): the device's RAM class, separate from its GPU class. Read from OS.get_memory_info()["physical"].
## A phone reports less than its box label (a "4 GB" phone reports about 3.6-3.8 GB), so the bounds sit below the labels
## (docs/research/02 section 4). GraphicsSettings starts a phone on min(GPU preset, memory preset[, bench preset]).
##   0 "2 GB"  < 2.6 GB  -> Low
##   1 "3 GB"  < 3.4 GB  -> Low
##   2 "4 GB"  < 4.6 GB  -> Medium   (the target floor, e.g. the POCO C75)
##   3 "6 GB"  < 6.8 GB  -> High
##   4 "8+ GB"           -> High     (phones never start on Ultra)
## Debug runs can pose as another phone with the user argument `as_mem_gb=3.7`.

const GB := 1073741824.0
const LABELS := ["2 GB", "3 GB", "4 GB", "6 GB", "8+ GB"]
const BOUNDS_GB := [2.6, 3.4, 4.6, 6.8]
const PRESET_CAP := [0, 0, 1, 2, 2]
const UNKNOWN_TIER := 2            # no reading: assume the 4 GB floor the game is built for
## Re-checked when the app comes back to the front: under this much available RAM the session drops one preset rung.
const LOW_AVAILABLE_GB := 0.6


static func tier_from_gb(physical_gb: float) -> int:
	if physical_gb <= 0.0:
		return UNKNOWN_TIER
	for i in BOUNDS_GB.size():
		if physical_gb < float(BOUNDS_GB[i]):
			return i
	return BOUNDS_GB.size()


static func tier_from_bytes(physical: int) -> int:
	return tier_from_gb(float(physical) / GB)


static func preset_cap(tier: int) -> int:
	return int(PRESET_CAP[clampi(tier, 0, PRESET_CAP.size() - 1)])


static func label(tier: int) -> String:
	return String(LABELS[clampi(tier, 0, LABELS.size() - 1)])


## Physical RAM in GB (the debug `as_mem_gb=` argument wins).
static func physical_gb() -> float:
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if String(a).begins_with("as_mem_gb="):
				return float(String(a).substr(10))
	return float(OS.get_memory_info().get("physical", 0)) / GB


## Available RAM in GB, or -1 when the platform does not report it.
static func available_gb() -> float:
	var m := OS.get_memory_info()
	if not m.has("available") or int(m["available"]) <= 0:
		return -1.0
	return float(m["available"]) / GB


static func current() -> int:
	return tier_from_gb(physical_gb())

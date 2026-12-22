class_name CleanRackBank
extends RefCounted
## Right wall: washed plates wait here until they are stacked into cash bundles.
## rack_banking_mode in data/shift/shift_config.json decides which share is paid when.

signal rack_changed(count: int)
signal banked(count: int, payout: int)

var plates: Array[int] = []

var _cfg: Dictionary = {}
var _mode: Dictionary = {}

func configure(cfg: Dictionary) -> void:
	_cfg = cfg
	_mode = cfg["modes"][str(cfg["rack_banking_mode"])]
	plates.clear()

## Puts one washed plate on the rack and returns the wage that is safe right away.
func add_plate(wage: int) -> int:
	var safe_share := float(_mode["wage_share_on_wash"])
	if is_full():
		# No room left to stack it, so it is settled now like any other unbanked plate.
		return roundi(float(wage) * (safe_share + float(_mode["unbanked_share"])))
	plates.append(wage)
	rack_changed.emit(plates.size())
	return roundi(float(wage) * safe_share)

## Stacks up to one bundle and returns its payout.
func bank_bundle() -> int:
	if plates.is_empty():
		return 0
	var size := int(_cfg["bundle_size"])
	var count := mini(size, plates.size())
	var wages := 0
	for _i in range(count):
		wages += plates.pop_front()
	var payout := maxi(1, roundi(float(wages) * float(_mode["bank_share"])))
	if count == size:
		payout += int(_cfg["full_bundle_bonus"])
	rack_changed.emit(plates.size())
	banked.emit(count, payout)
	return payout

## Pays whatever share the mode grants to plates that were never stacked.
func settle_unbanked() -> int:
	var wages := 0
	for w in plates:
		wages += w
	plates.clear()
	rack_changed.emit(0)
	return roundi(float(wages) * float(_mode["unbanked_share"]))

func has_full_bundle() -> bool:
	return plates.size() >= int(_cfg["bundle_size"])

func is_full() -> bool:
	return plates.size() >= int(_cfg["capacity"])

extends RefCounted

const COIN_PACK := &"coin_pack"
const NO_ADS := &"no_ads"


func is_available(_product: StringName) -> bool:
	return false


func request(_product: StringName) -> bool:
	return false

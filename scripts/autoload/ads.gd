extends Node

signal rewarded_finished(placement: StringName, granted: bool)
signal interstitial_closed
signal banner_space_changed

const AdsProvider := preload("res://scripts/ads/ads_provider.gd")
const FakeAds := preload("res://scripts/ads/fake_ads.gd")
const BridgeAds := preload("res://scripts/ads/bridge_ads.gd")
const Monetization := preload("res://scripts/ads/monetization_config.gd")
const DOUBLE_COINS := &"double_coins"
const FREE_COINS := &"free_coins"
const INTERSTITIAL := &"interstitial"
const TIMEOUT_SECONDS := 45.0

var _provider: AdsProvider = FakeAds.new()
var _session_started := Time.get_ticks_msec()
var _last_interstitial := -90000
var _placement: StringName
var _request_id := 0
var _previously_paused := false
var _previously_muted := false
var _game_ready := false
var _gameplay_active := false
var _banner_wanted := false
var _reported_gameplay := false
var _banner_shown := false
var _timeout: Timer
var _banner_space := 0.0
var _banner_fits_viewport := false
var _browser: JavaScriptObject
var _resize_callback: JavaScriptObject
var _document: JavaScriptObject
var _visibility_callback: JavaScriptObject
var _tab_hidden := false
var _portal_paused := false
var _portal_audio_enabled := true
var _pause_applied := false
var _mute_applied := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_timeout = Timer.new()
	_timeout.one_shot = true
	_timeout.ignore_time_scale = true
	_timeout.wait_time = TIMEOUT_SECONDS
	_timeout.timeout.connect(_on_timeout)
	add_child(_timeout)
	if OS.has_feature("web") and not Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
		var bridge := get_node("/root/Bridge")
		if bridge.advertisement != null:
			_provider = BridgeAds.new(bridge.advertisement, bridge.platform)
			_bind_platform(bridge.platform)
		else:
			var unavailable := FakeAds.new()
			unavailable.available = false
			_provider = unavailable
	_connect_provider()
	set_process(OS.has_feature("web"))
	if OS.has_feature("web"):
		_browser = JavaScriptBridge.get_interface("window")
		_resize_callback = JavaScriptBridge.create_callback(_on_browser_resize)
		_browser.addEventListener("resize", _resize_callback)
		_on_browser_resize([])
		_document = JavaScriptBridge.get_interface("document")
		_visibility_callback = JavaScriptBridge.create_callback(_on_visibility_changed)
		_document.addEventListener("visibilitychange", _visibility_callback)
		_on_visibility_changed([])



func _exit_tree() -> void:
	if _browser != null:
		_browser.removeEventListener("resize", _resize_callback)
		_document.removeEventListener("visibilitychange", _visibility_callback)


func _process(_delta: float) -> void:
	_on_banner_space_changed()


func _on_browser_resize(_args: Array) -> void:
	var width := float(_browser.innerWidth)
	_banner_fits_viewport = Monetization.banner_fits_viewport(width, float(_browser.innerHeight))
	_sync_platform()


func _bind_platform(platform: Object) -> void:
	platform.pause_state_changed.connect(_on_platform_pause)
	platform.audio_state_changed.connect(_on_platform_audio)
	_on_platform_audio(platform.is_audio_enabled)


func _on_platform_pause(value: bool) -> void:
	_portal_paused = value
	_apply_suspension()


func _on_platform_audio(value: bool) -> void:
	_portal_audio_enabled = value
	_apply_suspension()


func _on_visibility_changed(_args: Array) -> void:
	_tab_hidden = bool(_document.hidden)
	_apply_suspension()


func _apply_suspension() -> void:
	var pause := _tab_hidden or _portal_paused or _placement != &""
	if pause != _pause_applied:
		if pause:
			_previously_paused = get_tree().paused
		_pause_applied = pause
		get_tree().paused = pause or _previously_paused
	var mute := pause or not _portal_audio_enabled
	if mute != _mute_applied:
		if mute:
			_previously_muted = AudioServer.is_bus_mute(0)
		_mute_applied = mute
		AudioServer.set_bus_mute(0, mute or _previously_muted)
	_sync_platform()


func set_provider(provider: AdsProvider) -> bool:
	if provider == null or _placement != &"":
		return false
	if is_node_ready():
		if _banner_shown:
			_provider.set_banner_visible(false)
			_banner_shown = false
		if _reported_gameplay:
			_provider.set_gameplay_active(false)
			_reported_gameplay = false
		_provider.rewarded_finished.disconnect(_on_rewarded_finished)
		_provider.interstitial_closed.disconnect(_on_interstitial_closed)
		_provider.request_failed.disconnect(_on_request_failed)
		_provider.banner_space_changed.disconnect(_on_banner_space_changed)
	_provider = provider
	if is_node_ready():
		_connect_provider()
		if _game_ready:
			_provider.game_ready()
		_sync_platform()
		_on_banner_space_changed()
	return true


func _connect_provider() -> void:
	_provider.rewarded_finished.connect(_on_rewarded_finished, CONNECT_DEFERRED)
	_provider.interstitial_closed.connect(_on_interstitial_closed, CONNECT_DEFERRED)
	_provider.request_failed.connect(_on_request_failed, CONNECT_DEFERRED)
	_provider.banner_space_changed.connect(_on_banner_space_changed)


func _on_banner_space_changed() -> void:
	var next := banner_clearance()
	if not is_equal_approx(_banner_space, next):
		_banner_space = next
		banner_space_changed.emit()


func banner_clearance() -> float:
	return _provider.banner_clearance()


func banner_clearance_in(viewport_height: float) -> float:
	if _browser == null or float(_browser.innerHeight) <= 0.0:
		return 0.0
	return banner_clearance() * viewport_height / float(_browser.innerHeight)


func supports_rewarded() -> bool:
	return _provider.supports_rewarded()


func can_request_rewarded() -> bool:
	return _placement == &"" and _provider.can_request_rewarded()


func request_rewarded(placement: StringName) -> bool:
	if not can_request_rewarded() or placement not in [&"continue", &"booster", DOUBLE_COINS, FREE_COINS]:
		return false
	_begin(placement)
	_provider.request_rewarded(placement, _request_id)
	return true


func watch_rewarded(placement: StringName) -> bool:
	if not request_rewarded(placement):
		return false
	var outcome: Array = await rewarded_finished
	return outcome[0] == placement and outcome[1]


func request_interstitial_after_result(level: int) -> bool:
	var now := Time.get_ticks_msec()
	if Economy.no_ads() or _placement != &"" or not _provider.can_request_interstitial():
		return false
	if not _provider is BridgeAds and (level < 10 or now - _session_started < 120000 or now - _last_interstitial < 90000):
		return false
	_begin(INTERSTITIAL)
	_provider.request_interstitial(_request_id)
	return true


func notify_game_ready() -> void:
	if _game_ready:
		return
	_game_ready = true
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.velokityFirstScreenReady?.()", true)
	_provider.game_ready()
	_sync_platform()


func set_gameplay_active(active: bool, allow_banner := true) -> void:
	_gameplay_active = active
	set_gameplay_banner(active and allow_banner)


func set_gameplay_banner(visible: bool) -> void:
	_banner_wanted = visible
	_sync_platform()


func allows_support_link() -> bool:
	if not OS.has_feature("web"):
		return false
	var platform: Object = get_node("/root/Bridge").platform
	if platform != null and platform.is_external_links_allowed == false:
		return false
	var context: Variant = JSON.parse_string(str(JavaScriptBridge.eval("window.velokityHostContext?.() ?? '{}'", true)))
	if not context is Dictionary or not context.has("host"):
		return false
	var id := str(platform.id) if platform != null and platform.id != null else ""
	return Monetization.support_link_allowed(id, context.host, PackedStringArray(context.ancestors), context.embedded)


func _sync_platform() -> void:
	var active := _game_ready and _gameplay_active and not _pause_applied
	if active != _reported_gameplay:
		_reported_gameplay = active
		_provider.set_gameplay_active(active)
	var banner := active and _banner_wanted and _banner_fits_viewport and not Economy.no_ads()
	if banner != _banner_shown:
		_banner_shown = banner
		_provider.set_banner_visible(banner)


func _begin(placement: StringName) -> void:
	_placement = placement
	_request_id += 1
	_apply_suspension()
	_timeout.start()


func _end() -> void:
	_placement = &""
	_timeout.stop()
	_apply_suspension()


func _on_timeout() -> void:
	_provider.abandon_request(_request_id)
	_on_request_failed(_request_id)


func _on_request_failed(request_id: int) -> void:
	if _placement == INTERSTITIAL:
		_on_interstitial_closed(request_id)
	else:
		_on_rewarded_finished(request_id, false)


func _on_rewarded_finished(request_id: int, granted: bool) -> void:
	if request_id != _request_id or _placement in [&"", INTERSTITIAL]:
		return
	var placement := _placement
	_end()
	rewarded_finished.emit(placement, granted)


func _on_interstitial_closed(request_id: int) -> void:
	if request_id != _request_id or _placement != INTERSTITIAL:
		return
	_last_interstitial = Time.get_ticks_msec()
	_end()
	interstitial_closed.emit()

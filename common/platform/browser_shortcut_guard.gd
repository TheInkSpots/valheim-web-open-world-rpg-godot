class_name BrowserShortcutGuard
extends RefCounted
## Protects web players from browser-reserved shortcuts (Windows/Linux Ctrl+W closes the
## tab, Ctrl+T/N/R, F5, Alt+Left, macOS Cmd+W/Q...). Three layers:
## 1. Default bindings never put gameplay on Ctrl/Cmd/Alt in web builds
##    (`sanitize_input_map_for_web()` strips modifier keys; Sneak defaults to [C]).
## 2. The HTML shell (`web/index.html`) preventDefault()s every combo that browsers allow
##    pages to cancel (Ctrl+S/P/F/D/R/H/J/L/U, F1/F3/F5/F7/F12, Backspace, Alt+arrows, Tab).
## 3. Combos that browsers never let pages cancel (Ctrl+W/T/N, Cmd+Q) are covered by a
##    `beforeunload` "Leave site?" guard while in-world, and by the Keyboard Lock API in
##    fullscreen ([F11] / Pause > Fullscreen) on Chromium browsers.

## Modifier keys that must never be bound to gameplay actions on web.
const MODIFIER_KEYS: Array[Key] = [KEY_CTRL, KEY_META, KEY_ALT]
## Letters that, combined with Ctrl/Cmd, trigger un-cancellable browser actions.
const UNBLOCKABLE_CTRL_KEYS: Array[Key] = [KEY_W, KEY_T, KEY_N, KEY_Q, KEY_TAB]
## Ctrl/Cmd + key combos browsers let us preventDefault (mirrored in web/index.html).
const BLOCKABLE_CTRL_KEYS: Array[Key] = [KEY_S, KEY_P, KEY_F, KEY_D, KEY_R, KEY_H, KEY_J, KEY_L, KEY_U, KEY_O, KEY_G, KEY_E, KEY_K, KEY_B, KEY_A, KEY_Z, KEY_Y]
## Bare keys with a browser default action.
const BLOCKABLE_BARE_KEYS: Array[Key] = [KEY_F1, KEY_F3, KEY_F5, KEY_F6, KEY_F7, KEY_F12, KEY_BACKSPACE, KEY_TAB]
## Safe replacement used when a default binding is a modifier key on web.
const WEB_SNEAK_FALLBACK: Key = KEY_C


static func is_modifier_key(kc: Key) -> bool:
	return MODIFIER_KEYS.has(kc)


## True if this key event would trigger a browser action (tab close, reload, print...).
static func is_browser_reserved(ev: InputEventKey) -> bool:
	if ev == null:
		return false
	var kc: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
	var ctrl_like: bool = ev.ctrl_pressed or ev.meta_pressed
	if ctrl_like and (UNBLOCKABLE_CTRL_KEYS.has(kc) or BLOCKABLE_CTRL_KEYS.has(kc)):
		return true
	if ev.alt_pressed and (kc == KEY_LEFT or kc == KEY_RIGHT or kc == KEY_HOME):
		return true
	return BLOCKABLE_BARE_KEYS.has(kc) and not ctrl_like and not ev.alt_pressed


## True if browsers will close/replace the tab before the page can intervene.
static func is_unblockable(ev: InputEventKey) -> bool:
	if ev == null:
		return false
	var kc: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
	return (ev.ctrl_pressed or ev.meta_pressed) and UNBLOCKABLE_CTRL_KEYS.has(kc)


## Human readable label of a combo ("Ctrl+W").
static func combo_text(ev: InputEventKey) -> String:
	if ev == null:
		return ""
	var kc: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
	var parts: PackedStringArray = PackedStringArray()
	if ev.ctrl_pressed:
		parts.append("Ctrl")
	if ev.meta_pressed:
		parts.append("Cmd")
	if ev.alt_pressed:
		parts.append("Alt")
	if ev.shift_pressed:
		parts.append("Shift")
	parts.append(OS.get_keycode_string(kc))
	return "+".join(parts)


## Whether a key may be chosen in the rebind menu. Returns "" if OK, else a translation key.
static func validate_rebind_key(kc: Key, is_web: bool) -> String:
	if is_web and is_modifier_key(kc):
		return "SETTINGS_REBIND_BROWSER_RESERVED"
	if is_web and (kc == KEY_F5 or kc == KEY_F11 or kc == KEY_F12):
		return "SETTINGS_REBIND_BROWSER_RESERVED"
	return ""


## Strips Ctrl/Cmd/Alt key events from every InputMap action (web builds). Actions left
## without any key binding (e.g. Sneak) receive a safe fallback. Returns the changed actions.
static func sanitize_input_map_for_web() -> PackedStringArray:
	var changed: PackedStringArray = PackedStringArray()
	for action: StringName in InputMap.get_actions():
		if String(action).begins_with("ui_"):
			continue
		var had_modifier: bool = false
		var has_other_key: bool = false
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventKey:
				var kev: InputEventKey = ev as InputEventKey
				var kc: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
				if is_modifier_key(kc):
					InputMap.action_erase_event(action, ev)
					had_modifier = true
				else:
					has_other_key = true
		if had_modifier:
			if not has_other_key:
				var fallback: InputEventKey = InputEventKey.new()
				fallback.physical_keycode = WEB_SNEAK_FALLBACK
				InputMap.action_add_event(action, fallback)
			changed.append(String(action))
	return changed

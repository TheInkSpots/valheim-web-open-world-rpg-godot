The best practice pattern in Godot is to centralize localization around TranslationServer, store strings in gettext (.po/.pot), and remap locale-specific assets via Project Settings → Localization. Avoid hardcoding translated strings inside scenes or scripts, and keep your tr() keys decoupled from UI layout.

1. Data & Pipeline Pattern

• Use gettext (.pot/.po) for real shipping games: Extract strings from scenes/scripts into a .pot template, translate in tools like Poedit, and import .po files. It handles pluralization (tr_n()) and translation contexts much better than flat spreadsheets.
• Separate keys from prose: Prefer stable semantic keys (e.g., UI_PLAY_BUTTON, DIALOG_GUARD_01) or explicit contexts so wording tweaks don't silently break lookups.

2. Runtime & Code Pattern

• Rely on TranslationServer as the single source of truth: Detect initial locale with OS.get_locale_language(), apply user overrides with TranslationServer.set_locale(), and save the player's choice in your config/save system.
• Use tr() / tr_n() instead of custom dictionary lookups: Godot already auto-translates many built-in control texts when keys match, and Object.tr() covers scripts.
• Wrap runtime locale changes in a thin autoload/manager: If players can switch languages live without restarting, emit a signal (e.g., language_changed) from a small manager so custom-drawn HUDs, formatted numbers, or dynamic labels refresh cleanly.

3. Assets, Fonts & Layout Pattern

• Remap textures, audio, and scenes via Remaps: Use Godot's localization remapping rather than duplicating entire scenes per language.
• Design for CJK, RTL, and text expansion:
	• Configure font fallbacks so scripts like Simplified/Traditional Chinese, Japanese, or Korean don't turn into tofu boxes.
	• Keep containers flexible (HBoxContainer/VBoxContainer, wrapping, minimum sizes instead of fixed pixel widths) for German/French expansion.
	• Test RTL mirroring (Arabic/Hebrew) and space-less line breaking early.
• Turn on pseudolocalization in dev builds: Catch clipped labels, missing keys, and hardcoded strings before outsourcing translations.
Official setup details are in the Godot Internationalizing games documentation and the Godot Importing translations guide.
If you share a bit more context, I can tailor the setup (including a sample manager or folder layout):
• Target languages (especially CJK variants like zh-Hant/zh-Hans, or RTL scripts)
• Scale of text (UI-only vs. heavy dialogue/lore)
• Scripting stack (GDScript or C#)

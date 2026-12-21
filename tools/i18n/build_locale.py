#!/usr/bin/env python3
"""Deterministic localization build for Valheim: Web Edition.

Single source table (STRINGS) -> gettext catalogs Godot imports natively:
  locale/messages.pot   template for translators (Poedit / Weblate)
  locale/en.po          English (source language, fallback)
  locale/zh_TW.po       Traditional Chinese
and (optionally) a web-friendly CJK font subset:
  assets/fonts/NotoSansTC-Subset.otf  = ASCII + Latin-1 + punctuation
                                       + every glyph used in zh_TW.po
                                       + Big5 level-1 common hanzi (5,401 chars, so players can
                                         type Chinese world / Viking names without tofu boxes)

Usage:
  python3 tools/i18n/build_locale.py                       # catalogs only
  python3 tools/i18n/build_locale.py --font /path/NotoSansTC-Regular.otf   # + font subset (needs fonttools)

Keys are stable semantic IDs (MENU_CONTINUE) so English wording can change without
breaking lookups. Add a row, rerun, then reimport in Godot (--headless --import).
"""
from __future__ import annotations

import argparse
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

# (key, English, Traditional Chinese). Keep %s / %d placeholders identical in both columns.
STRINGS: list[tuple[str, str, str]] = [
    # --- Common ---
    ("UI_BACK", "< Back", "< 返回"),
    ("UI_DELETE", "Delete", "刪除"),
    ("UI_CONFIRM_Q", "Confirm?", "確定?"),
    ("UI_CANCEL", "Cancel", "取消"),
    ("UI_SAVE", "Save", "儲存"),
    ("UI_UNBOUND", "Unbound", "未設定"),
    ("UI_ON", "ON", "開"),
    ("UI_OFF", "OFF", "關"),
    # --- Main menu ---
    ("MENU_SUBTITLE", "WEB EDITION  |  NORSE SURVIVAL RPG", "網頁版  |  北歐神話生存 RPG"),
    ("MENU_CONTINUE", "CONTINUE", "繼續遊戲"),
    ("MENU_CONTINUE_FMT", "CONTINUE  (%s | Day %d)", "繼續遊戲  (%s | 第 %d 天)"),
    ("MENU_CONTINUE_NONE", "CONTINUE  (No Save)", "繼續遊戲  (無存檔)"),
    ("MENU_PLAY_WORLDS", "PLAY WORLDS", "遊玩世界"),
    ("MENU_CHARACTERS", "CHARACTERS", "角色"),
    ("MENU_SETTINGS", "SETTINGS", "設定"),
    ("MENU_GM_TEST_MAP", "GM TEST MAP", "GM 測試地圖"),
    ("MENU_QUIT", "QUIT", "離開遊戲"),
    ("MENU_AUDIO_ON", "Audio: ON", "音效: 開"),
    ("MENU_AUDIO_OFF", "Audio: OFF", "音效: 關"),
    ("MENU_LANGUAGE_FMT", "Lang: %s", "語言: %s"),
    ("MENU_COOP_HEADER", "QUICK CO-OP  (WebRTC P2P / Tunnel)", "快速連線合作  (WebRTC P2P / 通道)"),
    ("MENU_TUNNEL_PLACEHOLDER", "https://tunnel.trycloudflare.com or wss://...", "https://tunnel.trycloudflare.com 或 wss://..."),
    ("MENU_TEST", "Test", "測試"),
    ("MENU_ROOM_CODE", "Room Code", "房間代碼"),
    ("MENU_RANDOM_SHORT", "Rnd", "隨機"),
    ("MENU_QUICK_COOP", "Quick Co-op", "快速合作"),
    ("MENU_HOST", "Host", "開房"),
    ("MENU_JOIN", "Join", "加入"),
    ("MENU_STATUS_READY", "Ready. Choose a Viking, Realm, or WebRTC co-op room.", "準備就緒。請選擇維京人、世界或 WebRTC 合作房間。"),
    ("MENU_STATUS_ACTIVE_VIKING_FMT", "Active Viking: %s", "目前維京人: %s"),
    ("MENU_STATUS_TUNNEL_LOADED", "Tunnel URL loaded from ?ws= parameter. Ready to connect.", "已從 ?ws= 參數載入通道網址，可以連線。"),
    ("MENU_STATUS_TESTING_TUNNEL", "Testing signaling tunnel /health...", "正在測試信令通道 /health..."),
    ("MENU_STATUS_CONNECTING_FMT", "Connecting to signaling (%s)...", "正在連線至信令伺服器 (%s)..."),
    ("MENU_STATUS_HOSTING_FMT", "Hosting room '%s'...", "正在建立房間「%s」..."),
    ("MENU_STATUS_JOINING_FMT", "Joining room '%s'...", "正在加入房間「%s」..."),
    ("MENU_STATUS_CANCELLED", "Cancelled.", "已取消。"),
    # --- World select ---
    ("WORLD_TITLE", "REALMS & MULTIPLAYER", "世界與多人連線"),
    ("WORLD_TAB_SOLO", "Solo", "單人"),
    ("WORLD_TAB_HOST", "Host P2P", "P2P 開房"),
    ("WORLD_TAB_JOIN", "Join P2P", "P2P 加入"),
    ("WORLD_TAB_WS", "Direct WS", "直連 WS"),
    ("WORLD_SAVED_LIST", "Saved Worlds (Seed + Delta Persistence)", "已儲存的世界 (種子 + 差異存檔)"),
    ("WORLD_LIST_ITEM_FMT", "%s  |  Seed: %s  |  Day %d  |  Bosses %d/8  |  %.1f KB", "%s  |  種子: %s  |  第 %d 天  |  頭目 %d/8  |  %.1f KB"),
    ("WORLD_LOAD_SELECTED", "Load Selected", "載入所選"),
    ("WORLD_BACKUP", "Backup (.bak)", "備份 (.bak)"),
    ("WORLD_NEW_NAME", "New World Name", "新世界名稱"),
    ("WORLD_SEED", "World Seed", "世界種子"),
    ("WORLD_RANDOM_SEED", "Random Seed", "隨機種子"),
    ("WORLD_MOD_COMBAT", "Combat", "戰鬥"),
    ("WORLD_MOD_DEATH", "Death", "死亡"),
    ("WORLD_MOD_DROPS", "Drops", "掉落"),
    ("WORLD_MOD_PORTALS", "Portals", "傳送門"),
    ("WORLD_MOD_RAIDS", "Raids", "襲擊"),
    ("WORLD_MOD_CASUAL", "Casual", "休閒"),
    ("WORLD_MOD_NORMAL", "Normal", "普通"),
    ("WORLD_MOD_HARD", "Hard", "困難"),
    ("WORLD_MOD_SOFT", "Soft", "寬鬆"),
    ("WORLD_MOD_HARDCORE", "Hardcore", "硬派"),
    ("WORLD_MOD_ALL", "All", "全部"),
    ("WORLD_MOD_NONE", "None", "無"),
    ("WORLD_MOD_FREQUENT", "Frequent", "頻繁"),
    ("WORLD_CREATE_ENTER", "+ Create & Enter World", "+ 建立並進入世界"),
    ("WORLD_SIGNALING_URL", "Signaling Server URL", "信令伺服器網址"),
    ("WORLD_ROOM_CODE_PLAYERS", "Room Code (1-10 Players)", "房間代碼 (1-10 位玩家)"),
    ("WORLD_HOST_ROOM", "Host P2P Room", "建立 P2P 房間"),
    ("WORLD_JOIN_ROOM", "Join P2P Room", "加入 P2P 房間"),
    ("WORLD_RECENT_ROOMS", "Recent Rooms", "最近的房間"),
    ("WORLD_DIRECT_WS", "Direct WebSocket Server (LAN / Dedicated)", "直連 WebSocket 伺服器 (區網 / 專用伺服器)"),
    ("WORLD_JOIN_WS", "Join WS", "加入 WS"),
    ("WORLD_HOST_WS", "Host WS", "建立 WS"),
    ("WORLD_STATUS_SELECT_FIRST", "Select a saved world first.", "請先選擇一個已儲存的世界。"),
    ("WORLD_STATUS_BACKUP_OK", "Backup saved.", "備份已儲存。"),
    ("WORLD_STATUS_BACKUP_NONE", "No save file to back up yet.", "尚無可備份的存檔。"),
    ("WORLD_STATUS_ROOM_INVALID", "Enter a valid room code first.", "請先輸入有效的房間代碼。"),
    ("WORLD_STATUS_DELETE_CONFIRM_FMT", "Click Confirm? to permanently delete '%s'.", "再按一次「確定?」即永久刪除「%s」。"),
    ("WORLD_STATUS_DELETED_FMT", "Deleted '%s'.", "已刪除「%s」。"),
    ("WORLD_STATUS_SELECTED_FMT", "'%s' is saved at: %s", "「%s」存檔位置: %s"),
    # --- Save name & location ---
    ("SAVE_LOCATION_FMT", "Save Location: %s", "存檔位置: %s"),
    ("SAVE_LOCATION_HEADER", "Save Files", "存檔"),
    ("SAVE_OPEN_FOLDER", "Open Folder", "開啟資料夾"),
    ("SAVE_CHANGE_FOLDER", "Change Folder...", "變更資料夾..."),
    ("SAVE_RESET_FOLDER", "Reset Default", "恢復預設"),
    ("SAVE_PICK_FOLDER_TITLE", "Choose Save Folder", "選擇存檔資料夾"),
    ("SAVE_LOCATION_CHANGED_FMT", "Saves now go to: %s (existing saves copied).", "存檔改存到: %s (既有存檔已複製)。"),
    ("SAVE_LOCATION_WEB_HINT", "Browser saves live in localStorage. Use Download .vweb to keep a file copy.", "瀏覽器存檔位於 localStorage，可使用「下載 .vweb」保留檔案副本。"),
    ("SAVE_ERR_LOCATION_UNSUPPORTED", "Changing the save folder is not supported on this platform.", "此平台不支援變更存檔資料夾。"),
    ("SAVE_ERR_LOCATION_NOT_WRITABLE", "That folder is not writable. Choose another folder.", "該資料夾無法寫入，請選擇其他資料夾。"),
    ("SAVE_AS_TITLE", "SAVE WORLD AS", "另存世界"),
    ("SAVE_AS_NAME", "Save Name", "存檔名稱"),
    ("SAVE_AS_NAME_PLACEHOLDER", "e.g. Midgard_Base_Day12", "例如: 米德加德_基地_第12天"),
    ("SAVE_AS_PREVIEW_FMT", "Will be saved as '%s' at: %s", "將儲存為「%s」，位置: %s"),
    ("SAVE_AS_OVERWRITE_FMT", "A save named '%s' already exists. Press Save again to overwrite.", "已有名為「%s」的存檔，再按一次「儲存」即覆蓋。"),
    ("SAVE_DOWNLOAD_VWEB", "Download .vweb", "下載 .vweb"),
    ("SAVE_OK_FMT", "World '%s' saved to: %s", "世界「%s」已儲存至: %s"),
    ("SAVE_FAILED", "Save failed! Check the save folder in Settings > General.", "儲存失敗！請到「設定 > 一般」檢查存檔資料夾。"),
    # --- Pause menu ---
    ("PAUSE_TITLE", "PAUSED - MENU", "暫停 - 選單"),
    ("PAUSE_RESUME", "Resume Game", "繼續遊戲"),
    ("PAUSE_SETTINGS", "Settings", "設定"),
    ("PAUSE_SOCIAL", "Online Players & Chat [O]", "線上玩家與聊天 [O]"),
    ("PAUSE_TASKS", "Toggle Guided Tasks [J]", "切換任務指引 [J]"),
    ("PAUSE_SAVE_NOW", "Save World Now", "立即儲存世界"),
    ("PAUSE_SAVE_AS", "Save World As...", "另存世界..."),
    ("PAUSE_FULLSCREEN", "Fullscreen + Key Lock [F11]", "全螢幕 + 鎖定按鍵 [F11]"),
    ("PAUSE_SAVE_EXIT", "Save & Exit to Main Menu", "儲存並返回主選單"),
    ("PAUSE_QUIT", "Quit Game", "離開遊戲"),
    # --- Notifications ---
    ("NOTIFY_WELCOME_FMT", "Welcome to Valheim (%s, Seed %d)! Press [O] for Players, [Enter] for Chat.", "歡迎來到英靈神殿 (%s，種子 %d)！按 [O] 查看玩家，按 [Enter] 聊天。"),
    ("NOTIFY_SHORTCUT_BLOCKED_FMT", "%s is a browser shortcut and was ignored. Press [F11] for fullscreen key lock.", "%s 是瀏覽器快捷鍵，已忽略。按 [F11] 進入全螢幕以鎖定按鍵。"),
    ("NOTIFY_LANGUAGE_FMT", "Language: %s", "語言: %s"),
    # --- Settings ---
    ("SETTINGS_TITLE", "SETTINGS", "設定"),
    ("SETTINGS_TAB_GENERAL", "General", "一般"),
    ("SETTINGS_TAB_GRAPHICS", "Graphics", "畫面"),
    ("SETTINGS_TAB_AUDIO", "Audio", "音效"),
    ("SETTINGS_TAB_CONTROLS", "Controls", "操作"),
    ("SETTINGS_TAB_GAMEPLAY", "Gameplay", "遊戲性"),
    ("SETTINGS_LANGUAGE", "Language", "語言"),
    ("SETTINGS_PSEUDO", "Pseudolocalization (dev: find untranslated text)", "偽在地化 (開發用: 找出未翻譯文字)"),
    ("SETTINGS_PRESET_FMT", "Preset: %s", "預設品質: %s"),
    ("SETTINGS_PRESET_LOW", "Low", "低"),
    ("SETTINGS_PRESET_MEDIUM", "Medium", "中"),
    ("SETTINGS_PRESET_HIGH", "High", "高"),
    ("SETTINGS_RENDER_SCALE", "Render Scale", "渲染比例"),
    ("SETTINGS_DRAW_DISTANCE", "Draw Distance", "可視距離"),
    ("SETTINGS_SHADOWS", "Sun Shadows (2-split WebGL)", "日光陰影 (WebGL 2 分割)"),
    ("SETTINGS_FOG", "Atmospheric Fog", "大氣霧效"),
    ("SETTINGS_FPS_FMT", "FPS Cap: %s", "FPS 上限: %s"),
    ("SETTINGS_FPS_UNLIMITED", "Unlimited", "無上限"),
    ("SETTINGS_MASTER", "Master", "主音量"),
    ("SETTINGS_MUSIC", "Music", "音樂"),
    ("SETTINGS_SFX", "SFX", "音效"),
    ("SETTINGS_AMBIENT", "Ambient", "環境音"),
    ("SETTINGS_MOUSE_SENS", "Mouse Sens", "滑鼠靈敏度"),
    ("SETTINGS_INVERT_Y", "Invert Y Axis", "反轉 Y 軸"),
    ("SETTINGS_SHOW_TASKS", "Show Guided Task List", "顯示任務指引清單"),
    ("SETTINGS_HUD_SCALE", "HUD Scale", "HUD 縮放"),
    ("SETTINGS_CAM_SHAKE", "Camera Shake", "鏡頭晃動"),
    ("SETTINGS_REVERT", "Revert", "還原"),
    ("SETTINGS_REVERT_FMT", "Revert (%ds)", "還原 (%d 秒)"),
    ("SETTINGS_APPLY", "Apply & Save", "套用並儲存"),
    ("SETTINGS_KEEP", "Keep Changes", "保留變更"),
    ("SETTINGS_PRESS_KEY", "Press key...", "請按鍵..."),
    ("SETTINGS_PRESS_KEY_FMT", "Press a key for %s (Esc cancels).", "請為「%s」按下按鍵 (Esc 取消)。"),
    ("SETTINGS_REBIND_CANCELLED", "Rebind cancelled.", "已取消重新綁定。"),
    ("SETTINGS_REBIND_CONFLICT_FMT", "Conflict: key %s is already bound to %s.", "衝突: 按鍵 %s 已綁定至「%s」。"),
    ("SETTINGS_REBIND_BOUND_FMT", "Bound %s to %s.", "已將「%s」綁定至 %s。"),
    ("SETTINGS_REBIND_BROWSER_RESERVED", "That key is reserved by the browser (e.g. Ctrl+W closes the tab). Pick another key.", "此按鍵被瀏覽器保留 (例如 Ctrl+W 會關閉分頁)，請選擇其他按鍵。"),
    ("SETTINGS_STATUS_DISPLAY_CONFIRMED", "Display settings confirmed.", "畫面設定已確認。"),
    ("SETTINGS_STATUS_APPLIED_REVERT", "Applied! Click Keep Changes or wait 10s to revert display changes.", "已套用！請按「保留變更」，或等待 10 秒自動還原畫面設定。"),
    ("SETTINGS_STATUS_SAVED", "Settings saved.", "設定已儲存。"),
    ("SETTINGS_STATUS_REVERTED", "Reverted to previous settings.", "已還原為先前的設定。"),
    ("ACTION_MOVE_FORWARD", "Move Forward", "前進"),
    ("ACTION_MOVE_BACK", "Move Back", "後退"),
    ("ACTION_MOVE_LEFT", "Move Left", "左移"),
    ("ACTION_MOVE_RIGHT", "Move Right", "右移"),
    ("ACTION_JUMP", "Jump", "跳躍"),
    ("ACTION_SPRINT", "Sprint", "衝刺"),
    ("ACTION_SNEAK", "Sneak / Crouch", "潛行 / 蹲下"),
    ("ACTION_INTERACT", "Interact", "互動"),
    ("ACTION_FORSAKEN_POWER", "Forsaken Power", "遺棄者之力"),
    ("ACTION_TOGGLE_MAP", "World Map", "世界地圖"),
    ("ACTION_TOGGLE_INVENTORY", "Inventory", "背包"),
    # --- Loading screen ---
    ("LOADING_TITLE", "ENTERING MIDGARD", "進入米德加德"),
    ("LOADING_TIP_FMT", "Tip: %s", "提示: %s"),
    ("LOADING_TIP_1", "Warm by a campfire to banish mountain chill before entering the snowline.", "進入雪線前，先在營火旁取暖以驅散山中寒氣。"),
    ("LOADING_TIP_2", "A Shield Parry right as an enemy strikes exposes them for bonus crit damage.", "在敵人攻擊瞬間以盾牌格擋，可使其破綻百出並造成額外爆擊傷害。"),
    ("LOADING_TIP_3", "Bring a Swamp Key to unlock Sunken Crypts and mine Muddy Scrap Piles.", "攜帶沼澤鑰匙即可開啟沉沒墓穴並開採泥濘廢鐵堆。"),
    ("LOADING_TIP_4", "Ruin chests lock their loot on first discovery; mark rich sites on your map.", "遺跡寶箱的戰利品在首次發現時即固定，記得在地圖上標記豐富的地點。"),
    ("LOADING_TIP_5", "Rest beneath a roof near a lit fire to earn longer stamina regeneration.", "在屋頂下靠近燃燒的火堆休息，可獲得更長的耐力恢復效果。"),
    ("LOADING_TIP_6", "Playing in a browser? Press [F11] for fullscreen so Ctrl+W cannot close your tab.", "在瀏覽器中遊玩？按 [F11] 進入全螢幕，Ctrl+W 就不會關閉分頁。"),
    ("LOADING_STAGE_1", "Carving coastlines and fjord basins...", "正在雕刻海岸線與峽灣盆地..."),
    ("LOADING_STAGE_2", "Raising ruins and ancient shrines...", "正在豎立遺跡與古老神殿..."),
    ("LOADING_STAGE_3", "Stirring winds across the Midgard sea...", "正在掀起米德加德海上的風..."),
    ("LOADING_STAGE_4", "Waking Eikthyr in the deep woods...", "正在喚醒深林中的艾克瑟..."),
    ("LOADING_ERR_SCENE_FMT", "Failed to load world scene '%s'.", "無法載入世界場景「%s」。"),
    ("LOADING_ERR_INVALID", "Loaded resource was not a valid scene.", "載入的資源不是有效的場景。"),
    ("LOADING_ERR_FAILED", "World load failed. Returning to menu.", "世界載入失敗，返回主選單。"),
    # --- Character select ---
    ("CHAR_TITLE", "VIKING ROSTER", "維京人名冊"),
    ("CHAR_NEW", "+ New Viking", "+ 新增維京人"),
    ("CHAR_NAME", "Name:", "名稱:"),
    ("CHAR_BUILD_FMT", "Build: %s", "體型: %s"),
    ("CHAR_BUILD_BROAD", "Broad", "壯碩"),
    ("CHAR_BUILD_LITHE", "Lithe", "精瘦"),
    ("CHAR_HAIR_FMT", "Hair: %s", "髮型: %s"),
    ("CHAR_HAIR_BRAID", "Braid", "辮子"),
    ("CHAR_HAIR_SWEPT", "Swept", "後梳"),
    ("CHAR_HAIR_SHAVED", "Shaved", "光頭"),
    ("CHAR_BEARD", "Beard", "鬍子"),
    ("CHAR_SKIN", "Skin:", "膚色:"),
    ("CHAR_HAIR_COLOR", "Hair:", "髮色:"),
    ("CHAR_TUNIC", "Tunic:", "上衣:"),
    ("CHAR_CAPE", "Cape:", "披風:"),
    ("CHAR_RANDOMIZE", "Randomize", "隨機"),
    ("CHAR_SAVE_SELECT", "Save & Select", "儲存並選擇"),
    ("CHAR_LIST_ITEM_FMT", "%s  [%s | %dm]", "%s  [%s | %d 分鐘]"),
    ("CHAR_STATUS_DRAFT", "Drafting new Viking. Click Save & Select.", "正在建立新維京人，請按「儲存並選擇」。"),
    ("CHAR_STATUS_SAVE_FAILED", "Failed to save character.", "角色儲存失敗。"),
    ("CHAR_STATUS_SELECTED_FMT", "Selected %s.", "已選擇 %s。"),
    ("CHAR_STATUS_KEEP_ONE", "Keep at least one Viking in your roster.", "名冊中至少需保留一位維京人。"),
    ("CHAR_STATUS_DELETE_CONFIRM", "Click Confirm? to delete this Viking.", "再按一次「確定?」即刪除此維京人。"),
    # --- Inventory ---
    ("INV_SAVED_FMT", "Saved world '%s' (Seed %d)!", "已儲存世界「%s」(種子 %d)！"),
]

HEADER = (
    'msgid ""\n'
    'msgstr ""\n'
    '"Project-Id-Version: Valheim Web Edition\\n"\n'
    '"MIME-Version: 1.0\\n"\n'
    '"Content-Type: text/plain; charset=UTF-8\\n"\n'
    '"Content-Transfer-Encoding: 8bit\\n"\n'
    '"Language: {lang}\\n"\n'
    '"Plural-Forms: {plural}\\n"\n'
    '"X-Generator: tools/i18n/build_locale.py\\n"\n'
)


def _esc(text: str) -> str:
    return text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def _write_po(path: str, lang: str, plural: str, column: int | None) -> None:
    lines = [HEADER.format(lang=lang, plural=plural)]
    for row in STRINGS:
        key = row[0]
        lines.append(f"#. {_esc(row[1])}")
        lines.append(f'msgid "{_esc(key)}"')
        lines.append(f'msgstr "{_esc(row[column]) if column is not None else ""}"')
        lines.append("")
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines))


def _validate() -> None:
    seen: set[str] = set()
    for key, en, zh in STRINGS:
        if key in seen:
            sys.exit(f"duplicate key {key}")
        seen.add(key)
        for ph in ("%s", "%d", "%.1f"):
            if en.count(ph) != zh.count(ph):
                sys.exit(f"placeholder mismatch in {key}: {ph}")


def _subset_font(src: str, dst: str) -> None:
    from fontTools import subset  # type: ignore

    chars: set[int] = set(range(0x20, 0x7F)) | set(range(0xA0, 0x100))
    chars |= set(range(0x2000, 0x2070))  # general punctuation (— … “ ” ‘ ’)
    chars |= set(range(0x3000, 0x3040))  # CJK symbols & punctuation (「」、。)
    chars |= set(range(0xFF01, 0xFF5F))  # full-width forms (，！？：)
    chars |= {0x2190, 0x2191, 0x2192, 0x2193, 0x2605, 0x2606, 0x2022, 0x00B7}
    for _key, _en, zh in STRINGS:
        chars |= {ord(c) for c in zh}
    chars |= {ord(c) for c in "繁體中文英靈神殿米德加德"}
    # Big5 level-1 "frequently used" hanzi: lead bytes 0xA4-0xC6.
    for lead in range(0xA4, 0xC7):
        for trail in list(range(0x40, 0x7F)) + list(range(0xA1, 0xFF)):
            try:
                ch = bytes([lead, trail]).decode("big5")
            except UnicodeDecodeError:
                continue
            chars.add(ord(ch))
    opts = subset.Options()
    opts.layout_features = ["*"]
    opts.name_IDs = ["*"]
    opts.notdef_outline = True
    opts.hinting = False
    opts.desubroutinize = False
    font = subset.load_font(src, opts)
    sub = subset.Subsetter(opts)
    sub.populate(unicodes=sorted(chars))
    sub.subset(font)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    subset.save_font(font, dst, opts)
    print(f"font subset: {len(chars)} codepoints -> {dst} ({os.path.getsize(dst) // 1024} KB)")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--font", help="path to NotoSansTC-Regular.otf to subset")
    args = ap.parse_args()
    _validate()
    out_dir = os.path.join(ROOT, "locale")
    os.makedirs(out_dir, exist_ok=True)
    _write_po(os.path.join(out_dir, "messages.pot"), "", "nplurals=2; plural=(n != 1);", None)
    _write_po(os.path.join(out_dir, "en.po"), "en", "nplurals=2; plural=(n != 1);", 1)
    _write_po(os.path.join(out_dir, "zh_TW.po"), "zh_TW", "nplurals=1; plural=0;", 2)
    print(f"wrote {len(STRINGS)} keys to {out_dir}")
    if args.font:
        _subset_font(args.font, os.path.join(ROOT, "assets", "fonts", "NotoSansTC-Subset.otf"))


if __name__ == "__main__":
    main()

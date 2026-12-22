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
    ("INV_TITLE", "VIKING INVENTORY, EQUIPMENT & CRAFTING", "維京背包、裝備與製作"),
    ("INV_PVP_ON", "PvP: ON", "PvP: 開"),
    ("INV_PVP_OFF", "PvP: OFF", "PvP: 關"),
    ("INV_SAVE_WORLD", "Save World", "儲存世界"),
    ("INV_CLOSE", "Close [Tab]", "關閉 [Tab]"),
    ("INV_FOOTER_HINT", "Drag items to rearrange/equip/drop · RMB Use/Equip · Shift+Click Split/Move · Ctrl+Click Drop", "拖曳整理/裝備/丟棄 · 右鍵使用/裝備 · Shift+點擊拆分/存入 · Ctrl+點擊丟棄"),
    ("INV_CHAR_GEAR", "CHARACTER & GEAR", "角色與裝備"),
    ("INV_STATS_FMT", "Armor: %.0f  |  Move: %d%%\nWeight: %.0f / %.0f\nComfort: %d  |  Res: %s", "護甲: %.0f  |  移速: %d%%\n負重: %.0f / %.0f\n舒適度: %d  |  抗性: %s"),
    ("INV_RES_FROST", "Frost", "抗寒"),
    ("INV_RES_POISON", "Poison", "抗毒"),
    ("INV_RES_NONE", "None", "無"),
    ("INV_WEIGHT_FMT", "Weight: %.0f / %.0f", "負重: %.0f / %.0f"),
    ("INV_FILTER_ALL", "All", "全部"),
    ("INV_FILTER_GEAR", "Gear", "裝備"),
    ("INV_FILTER_FOOD", "Food", "食物"),
    ("INV_FILTER_MATS", "Mats", "材料"),
    ("INV_SORT", "Sort", "整理"),
    ("INV_STACK_CHEST", "Stack->Chest", "堆疊存入"),
    ("INV_BAG_HDR", "Row 1 = Hotbar (1–8)  |  Bag (8×4)", "第 1 排 = 快捷列 (1–8)  |  背包 (8×4)"),
    ("INV_SUPPLY_TITLE_FMT", "%s (Click to take stack)", "%s (點擊領取整組)"),
    ("INV_CHEST_TITLE_FMT", "Storage Chest (%d/%d — Click to take, Shift+Click bag to store)", "儲物箱 (%d/%d — 點擊取出，Shift+點擊背包存入)"),
    ("INV_HAND_CRAFTING", "HAND CRAFTING", "手動製作"),
    ("INV_STATION_LV_FMT", "%s  Lv. %d", "%s  Lv. %d"),
    ("INV_TAB_CRAFT", "Craft", "製作"),
    ("INV_TAB_UPGRADE", "Upgrade", "升級"),
    ("INV_TAB_SKILLS", "Skills", "技能"),
    ("INV_DETAIL_SELECT", "Select a recipe or gear item above.", "請在上方選擇配方或裝備。"),
    ("INV_CRAFT_EMPTY", "No recipes available at this station.", "此工作台沒有可用配方。"),
    ("INV_CRAFT_BTN", "Craft", "製作"),
    ("INV_LV_REQ_FMT", "  [Lv.%d Req]", "  [需 Lv.%d]"),
    ("INV_RECIPE_HDR_FMT", "%s x%d  (Station Lv.%d)", "%s x%d  (工作台 Lv.%d)"),
    ("INV_UPGRADE_BTN", "Upgrade", "升級"),
    ("INV_UPGRADE_EMPTY", "No upgradeable gear here.", "此處沒有可升級裝備。"),
    ("INV_UPGRADE_DETAIL_FMT", "%s (*%d -> *%d)\nRequires %s Lv.%d | %s: %d/%d\n+20%% Damage / +2 Armor / +25%% Durability", "%s (*%d -> *%d)\n需要 %s Lv.%d | %s: %d/%d\n+20%% 傷害 / +2 護甲 / +25%% 耐久"),
    ("INV_REPAIR_FMT", "Repair (%d)", "修理 (%d)"),
    ("INV_REPAIR_NONE", "Nothing to repair here", "此處無須修理"),
    ("INV_REPAIR_NEEDS_FMT", "Needs %s to repair %s", "需要 %s 才能修理 %s"),
    ("INV_REPAIR_TIP_FMT", "Click: repair 1 item (Free) · Shift+Click: repair all (%d)", "點擊: 免費修理 1 件 · Shift+點擊: 全部修理 (%d)"),
    ("INV_REPAIRED_FMT", "Repaired %d item(s) for free at %s!", "已在 %s 免費修理 %d 件物品！"),
    ("INV_REPAIRED_NOTIFY_FMT", "Repaired %d item(s) at %s!", "已在 %s 修理 %d 件物品！"),
    ("INV_TIP_WEIGHT_TIER_FMT", "Weight: %.1f  |  Tier %d", "重量: %.1f  |  階級 %d"),
    ("INV_TIP_DMG_BLOCK_FMT", "Dmg: %.0f  |  Block: %.0f (x%.1f)", "傷害: %.0f  |  格擋: %.0f (x%.1f)"),
    ("INV_TIP_ARMOR_FMT", "Armor: %.0f%s", "護甲: %.0f%s"),
    ("INV_TIP_FROST_RESIST", "  |  Frost Resist", "  |  抗寒"),
    ("INV_TIP_FOOD_FMT", "HP +%.0f  Stam +%.0f  Eitr +%.0f  (%ds)", "生命 +%.0f  耐力 +%.0f  魔力 +%.0f  (%d 秒)"),
    ("INV_TIP_DUR_FMT", "Durability: %.0f / %.0f  |  Repairs at: %s", "耐久: %.0f / %.0f  |  修理站: %s"),
    ("INV_TIP_CONTROLS", "[RMB] Use/Equip · [Shift] Split/Move · [Ctrl] Drop", "[右鍵] 使用/裝備 · [Shift] 拆分/存入 · [Ctrl] 丟棄"),
    # --- Build menu ---
    ("BUILD_TITLE", "HAMMER BUILD MENU", "建築選單"),
    ("BUILD_CLOSE", "Close [B]", "關閉 [B]"),
    ("BUILD_SELECTED_FMT", "Selected: %s", "已選擇: %s"),
    ("BUILD_NONE", "None", "無"),
    ("BUILD_CAT_ALL", "All", "全部"),
    ("BUILD_CAT_STRUCTURE", "Structure", "建築結構"),
    ("BUILD_CAT_CRAFTING", "Crafting", "工作站"),
    ("BUILD_CAT_FURNITURE", "Furniture", "家具"),
    ("BUILD_CAT_SHIP", "Vessels", "船隻"),
    ("STATION_FREE", "Free", "無需工作台"),
    ("STATION_WORKBENCH", "Workbench", "工作台"),
    ("STATION_FORGE", "Forge", "鍛爐"),
    ("STATION_STONECUTTER", "Stonecutter", "切石機"),
    ("STATION_BLACK_FORGE", "Black Forge", "黑鐵鍛爐"),
    ("STATION_CAULDRON", "Cauldron", "烹飪鍋"),
    ("STATION_ARTISAN_TABLE", "Artisan", "工匠桌"),
    # --- HUD ---
    ("HUD_MAP_HINT", "[M] Map  [Tab] Bag  [O] Players", "[M] 地圖  [Tab] 背包  [O] 玩家"),
    ("HUD_CLOCK_FMT", "Day %d | %02d:00 (%s) | %s", "第 %d 天 | %02d:00 (%s) | %s"),
    ("HUD_TIME_DAY", "Day", "白天"),
    ("HUD_TIME_NIGHT", "Night", "夜晚"),
    ("HUD_WIND_FMT", "Wind: %s (%d%%)", "風向: %s (%d%%)"),
    ("HUD_GEAR_FMT", "Arm: %d  |  Wt: %.0f/%.0f  |  Comf: %d%s", "護甲: %d  |  負重: %.0f/%.0f  |  舒適: %d%s"),
    ("HUD_ONLINE_SOLO_FMT", "Online: 1/%d (Solo)", "線上: 1/%d (單人)"),
    ("HUD_ONLINE_MP_FMT", "Online %d/%d | %s%s", "線上 %d/%d | %s%s"),
    ("HUD_BUILD_BANNER_FMT", "BUILD: %s  |  Stab: %d%%  |  [LMB] Place  [RMB] Break  [Q/R] Rot  [B] Menu", "建造: %s  |  穩固: %d%%  |  [左鍵] 放置  [右鍵] 拆除  [Q/R] 旋轉  [B] 選單"),
    ("HUD_SAIL_FMT", "%s  |  %s  |  %.1f kt  |  %s", "%s  |  %s  |  %.1f 節  |  %s"),
    ("HUD_SAIL_STOP", "STOP", "停船"),
    ("HUD_SAIL_REVERSE", "REVERSE", "倒退"),
    ("HUD_SAIL_PADDLE", "> PADDLE", "> 划槳"),
    ("HUD_SAIL_HALF", ">> HALF SAIL", ">> 半帆"),
    ("HUD_SAIL_FULL", ">>> FULL SAIL", ">>> 全帆"),
    ("HUD_SAIL_HEADWIND", "HEADWIND (TACK/PADDLE!)", "逆風 (請轉向或划槳！)"),
    ("HUD_SAIL_GOODWIND", "GOOD WIND", "順風"),
    ("HUD_FORSAKEN_RDY", "RDY", "就緒"),
    ("HUD_MOUNT_FMT", "%s Stamina (%d / %d)  [E] Dismount", "%s 耐力 (%d / %d)  [E] 下坐騎"),
    ("DIR_E", "E", "東"),
    ("DIR_SE", "SE", "東南"),
    ("DIR_S", "S", "南"),
    ("DIR_SW", "SW", "西南"),
    ("DIR_W", "W", "西"),
    ("DIR_NW", "NW", "西北"),
    ("DIR_N", "N", "北"),
    ("DIR_NE", "NE", "東北"),
    ("WEATHER_CLEAR", "Clear", "晴朗"),
    ("WEATHER_RAIN", "Rain", "下雨"),
    ("WEATHER_THUNDERSTORM", "Thunderstorm", "雷雨"),
    ("WEATHER_FOG", "Fog", "濃霧"),
    ("WEATHER_SNOWSTORM", "Snowstorm", "暴風雪"),
    ("WEATHER_ASH_RAIN", "Ash Rain", "灰燼雨"),
    ("BIOME_MEADOWS", "Meadows", "青青草原"),
    ("BIOME_BLACK_FOREST", "Black Forest", "黑暗林山"),
    ("BIOME_SWAMPS", "Swamps", "沼澤"),
    ("BIOME_MOUNTAINS", "Mountains", "雪山"),
    ("BIOME_PLAINS", "Plains", "北境平原"),
    ("BIOME_OCEAN", "Ocean", "海洋"),
    ("BIOME_MISTLANDS", "Mistlands", "迷霧之地"),
    ("BIOME_ASHLANDS", "Ashlands", "灰燼之地"),
    ("BIOME_DEEP_NORTH", "Deep North", "極北之地"),
    ("EFFECT_RESTED", "Rested", "休息充足"),
    ("EFFECT_WET", "Wet", "潮濕"),
    ("EFFECT_COLD", "Cold", "寒冷"),
    ("EFFECT_FREEZING", "Freezing", "結凍"),
    ("EFFECT_POISON", "Poison", "中毒"),
    ("EFFECT_SMOKED", "Smoked", "嗆煙"),
    ("EFFECT_BURNING", "Burning", "燃燒"),
    ("EFFECT_POISON_RESIST", "Psn Res", "抗毒"),
    ("EFFECT_NO_SKILL_DRAIN", "No Drain", "技能保護"),
    # --- Skills (18) ---
    ("SKILL_SWORDS", "Swords", "劍"),
    ("SKILL_AXES", "Axes", "斧"),
    ("SKILL_CLUBS", "Clubs", "棍棒"),
    ("SKILL_KNIVES", "Knives", "小刀"),
    ("SKILL_POLEARMS", "Polearms", "長柄武器"),
    ("SKILL_SPEARS", "Spears", "長矛"),
    ("SKILL_BOWS", "Bows", "弓"),
    ("SKILL_CROSSBOWS", "Crossbows", "弩"),
    ("SKILL_UNARMED", "Unarmed", "徒手"),
    ("SKILL_ELEMENTAL_MAGIC", "Elemental Magic", "元素魔法"),
    ("SKILL_BLOOD_MAGIC", "Blood Magic", "血魔法"),
    ("SKILL_RUNNING", "Running", "奔跑"),
    ("SKILL_JUMPING", "Jumping", "跳躍"),
    ("SKILL_SNEAKING", "Sneaking", "潛行"),
    ("SKILL_SWIMMING", "Swimming", "游泳"),
    ("SKILL_BLOCKING", "Blocking", "格擋"),
    ("SKILL_WOOD_CUTTING", "Wood Cutting", "伐木"),
    ("SKILL_PICKAXES", "Pickaxes", "採礦"),
    # --- Build pieces (35) ---
    ("PIECE_WORKBENCH", "Workbench", "工作台"),
    ("PIECE_WOOD_FLOOR", "Wood Floor 2x2", "木地板 2x2"),
    ("PIECE_WOOD_WALL", "Wood Wall", "木牆"),
    ("PIECE_WOOD_POST", "Wood Beam 2m", "木樑 2m"),
    ("PIECE_WOOD_ROOF", "Thatch Roof 2x2", "茅草屋頂 2x2"),
    ("PIECE_CORE_WOOD_POLE", "Core Wood Pole 4m", "核心木柱 4m"),
    ("PIECE_STONE_WALL", "Stone Wall 2x2", "石牆 2x2"),
    ("PIECE_WOOD_IRON_BEAM", "Wood-Iron Beam", "木鐵樑"),
    ("PIECE_BLACK_MARBLE_BLOCK", "Black Marble Block", "黑大理石塊"),
    ("PIECE_CAMPFIRE", "Campfire", "營火"),
    ("PIECE_BED", "Viking Bed", "維京床"),
    ("PIECE_DEER_RUG", "Deer Hide Rug", "鹿皮地毯"),
    ("PIECE_FORGE", "Forge", "鍛爐"),
    ("PIECE_STONECUTTER", "Stonecutter", "切石機"),
    ("PIECE_BLACK_FORGE", "Black Forge", "黑鐵鍛爐"),
    ("PIECE_WOOD_CHEST", "Wooden Chest", "木箱"),
    ("PIECE_CAULDRON", "Cauldron", "烹飪鍋"),
    ("PIECE_ARTISAN_TABLE", "Artisan Table", "工匠桌"),
    ("PIECE_CHOPPING_BLOCK", "Chopping Block", "木砧"),
    ("PIECE_TANNING_RACK", "Tanning Rack", "鞣革架"),
    ("PIECE_FORGE_COOLER", "Forge Cooler", "鍛爐冷卻槽"),
    ("PIECE_SMITHS_ANVIL", "Smith's Anvil", "鐵砧"),
    ("PIECE_BLACK_FORGE_COOLER", "Black Forge Cooler", "黑鐵冷卻槽"),
    ("PIECE_SPICE_RACK", "Spice Rack", "香料架"),
    ("PIECE_CHARCOAL_KILN", "Charcoal Kiln", "木炭窯"),
    ("PIECE_SMELTER", "Smelter", "熔爐"),
    ("PIECE_BLAST_FURNACE", "Blast Furnace", "高爐"),
    ("PIECE_SPINNING_WHEEL", "Spinning Wheel", "紡車"),
    ("PIECE_WINDMILL", "Windmill", "風車"),
    ("PIECE_BEEHIVE", "Beehive", "蜂箱"),
    ("PIECE_PORTAL", "Runic Portal", "符文傳送門"),
    ("PIECE_SHIP_RAFT", "Raft", "木筏"),
    ("PIECE_SHIP_KARVE", "Karve", "卡爾維帆船"),
    ("PIECE_SHIP_LONGSHIP", "Longship", "長船"),
    ("PIECE_SHIP_DRAKKAR", "Drakkar", "龍首戰船"),
    # --- Items ---
    ("ITEM_WOOD", "Wood", "木材"),
    ("ITEM_STONE", "Stone", "石頭"),
    ("ITEM_FLINT", "Flint", "燧石"),
    ("ITEM_LEATHER_SCRAPS", "Leather Scraps", "碎皮革"),
    ("ITEM_DEER_HIDE", "Deer Hide", "鹿皮"),
    ("ITEM_RESIN", "Resin", "樹脂"),
    ("ITEM_DEER_TROPHY", "Deer Trophy", "鹿戰利品"),
    ("ITEM_CORE_WOOD", "Core Wood", "核心木"),
    ("ITEM_COPPER_ORE", "Copper Ore", "銅礦"),
    ("ITEM_TIN_ORE", "Tin Ore", "錫礦"),
    ("ITEM_BRONZE", "Bronze", "青銅"),
    ("ITEM_ANCIENT_SEED", "Ancient Seed", "古老種子"),
    ("ITEM_IRON_SCRAP", "Scrap Iron", "廢鐵"),
    ("ITEM_IRON", "Iron", "鐵錠"),
    ("ITEM_ANCIENT_BARK", "Ancient Bark", "古樹皮"),
    ("ITEM_WITHERED_BONE", "Withered Bone", "枯骨"),
    ("ITEM_SILVER", "Silver", "銀錠"),
    ("ITEM_WOLF_PELT", "Wolf Pelt", "狼皮"),
    ("ITEM_DRAGON_EGG", "Dragon Egg", "龍蛋"),
    ("ITEM_BLACK_METAL", "Black Metal", "黑金屬"),
    ("ITEM_FULING_TOTEM", "Fuling Totem", "平原圖騰"),
    ("ITEM_CHITIN", "Chitin", "幾丁質"),
    ("ITEM_BLACK_MARBLE", "Black Marble", "黑大理石"),
    ("ITEM_YGGDRASIL_WOOD", "Yggdrasil Wood", "世界樹木材"),
    ("ITEM_REFINED_EITR", "Refined Eitr", "精煉魔力"),
    ("ITEM_SEALBREAKER", "Sealbreaker", "破印器"),
    ("ITEM_FLAMETAL", "Flametal", "烈焰金屬"),
    ("ITEM_ASHWOOD", "Ashwood", "灰燼木"),
    ("ITEM_FADERS_BELL", "Fader's Bell", "法德之鐘"),
    ("ITEM_FROST_ALLOY", "Frost-Forged Alloy", "霜鑄合金"),
    ("ITEM_JOTUNN_HEART", "Jotunn Heart", "霜巨之心"),
    ("ITEM_WOOD_ARROW", "Wood Arrow", "木箭"),
    ("ITEM_BONE_BOLT", "Bone Bolt", "骨弩箭"),
    ("ITEM_FLINT_ARROW", "Flint Arrow", "燧石箭"),
    ("ITEM_FROST_ARROW", "Frost Arrow", "冰霜箭"),
    ("ITEM_COINS", "Gold Coins", "金幣"),
    ("ITEM_AMBER", "Amber", "琥珀"),
    ("ITEM_AMBER_PEARL", "Amber Pearl", "琥珀珠"),
    ("ITEM_RUBY", "Ruby", "紅寶石"),
    ("ITEM_FEATHERS", "Feathers", "羽毛"),
    ("ITEM_FINE_WOOD", "Fine Wood", "細木"),
    ("ITEM_CHAIN", "Chain", "鐵鍊"),
    ("ITEM_ENTRAILS", "Entrails", "內臟"),
    ("ITEM_OBSIDIAN", "Obsidian", "黑曜石"),
    ("ITEM_BRONZE_NAILS", "Bronze Nails", "青銅釘"),
    ("ITEM_NEEDLE", "Needle", "毒針"),
    ("ITEM_TURNIP_SEEDS", "Turnip Seeds", "蕪菁種子"),
    ("ITEM_ONION_SEEDS", "Onion Seeds", "洋蔥種子"),
    ("ITEM_YELLOW_MUSHROOM", "Yellow Mushroom", "黃蕈"),
    ("ITEM_RAW_MEAT", "Raw Meat", "生肉"),
    ("ITEM_WISPLIGHT", "Wisplight", "鬼火燈"),
    ("ITEM_COAL", "Coal", "木炭"),
    ("ITEM_SURTLING_CORE", "Surtling Core", "焰靈核心"),
    ("ITEM_COPPER", "Copper Bar", "銅錠"),
    ("ITEM_TIN", "Tin Bar", "錫錠"),
    ("ITEM_SILVER_ORE", "Silver Ore", "銀礦"),
    ("ITEM_BLACK_METAL_SCRAP", "Black Metal Scrap", "黑金屬廢料"),
    ("ITEM_FLAMETAL_ORE", "Flametal Ore", "烈焰礦"),
    ("ITEM_FLAX", "Flax", "亞麻"),
    ("ITEM_LINEN_THREAD", "Linen Thread", "亞麻線"),
    ("ITEM_BARLEY", "Barley", "大麥"),
    ("ITEM_BARLEY_FLOUR", "Barley Flour", "大麥粉"),
    ("ITEM_QUEEN_BEE", "Queen Bee", "蜂后"),
    ("ITEM_LOX_SADDLE", "Lox Saddle", "牛鞍"),
    ("ITEM_POISON_RESIST_MEAD", "Poison Resist Mead", "抗毒蜜酒"),
    ("ITEM_RED_MUSHROOM", "Red Mushroom", "紅蕈"),
    ("ITEM_BLUEBERRY", "Blueberries", "藍莓"),
    ("ITEM_CARROT", "Carrot", "胡蘿蔔"),
    ("ITEM_TURNIP", "Turnip", "蕪菁"),
    ("ITEM_ONION", "Onion", "洋蔥"),
    ("ITEM_NECK_TAIL", "Neck Tail", "蜥尾"),
    ("ITEM_RASPBERRY", "Raspberries", "覆盆子"),
    ("ITEM_HONEY", "Honey", "蜂蜜"),
    ("ITEM_COOKED_BOAR_MEAT", "Cooked Boar Meat", "烤野豬肉"),
    ("ITEM_COOKED_DEER_MEAT", "Cooked Deer Meat", "烤鹿肉"),
    ("ITEM_QUEENS_JAM", "Queen's Jam", "女王果醬"),
    ("ITEM_SAUSAGES", "Sausages", "香腸"),
    ("ITEM_LOX_MEAT_PIE", "Lox Meat Pie", "野牛肉派"),
    ("ITEM_CLOUDBERRY", "Cloudberries", "雲莓"),
    ("ITEM_SEEKER_ASPIC", "Seeker Aspic", "尋覓肉凍"),
    ("ITEM_STUFFED_MUSHROOM", "Stuffed Mushroom", "釀蕈"),
    ("ITEM_HAMMER", "Hammer", "木槌"),
    ("ITEM_STONE_AXE", "Stone Axe", "石斧"),
    ("ITEM_CLUB", "Wooden Club", "木棒"),
    ("ITEM_FLINT_SPEAR", "Flint Spear", "燧石矛"),
    ("ITEM_FLINT_KNIFE", "Flint Knife", "燧石小刀"),
    ("ITEM_ANTLER_PICKAXE", "Antler Pickaxe", "鹿角鎬"),
    ("ITEM_BRONZE_SWORD", "Bronze Sword", "青銅劍"),
    ("ITEM_BRONZE_AXE", "Bronze Axe", "青銅斧"),
    ("ITEM_BRONZE_ATGEIR", "Bronze Atgeir", "青銅長戟"),
    ("ITEM_IRON_MACE", "Iron Mace", "鐵鎚"),
    ("ITEM_SILVER_SWORD", "Silver Sword", "銀劍"),
    ("ITEM_BLACKMETAL_SWORD", "Blackmetal Sword", "黑金屬劍"),
    ("ITEM_CRUDE_BOW", "Crude Bow", "粗糙弓"),
    ("ITEM_FINEWOOD_BOW", "Finewood Bow", "細木弓"),
    ("ITEM_ARBALEST", "Arbalest", "重弩"),
    ("ITEM_STAFF_OF_EMBERS", "Staff of Embers", "餘燼法杖"),
    ("ITEM_STAFF_OF_FROST", "Staff of Frost", "冰霜法杖"),
    ("ITEM_STAFF_OF_PROTECTION", "Staff of Protection", "護盾法杖"),
    ("ITEM_BUTCHER_KNIFE", "Butcher Knife", "屠宰刀"),
    ("ITEM_DEAD_RAISER", "Dead Raiser", "喚骸法杖"),
    ("ITEM_WOOD_SHIELD", "Wood Shield", "木盾"),
    ("ITEM_BRONZE_BUCKLER", "Bronze Buckler", "青銅圓盾"),
    ("ITEM_IRON_BUCKLER", "Iron Buckler", "鐵圓盾"),
    ("ITEM_SILVER_SHIELD", "Silver Shield", "銀盾"),
    ("ITEM_RAG_TUNIC", "Rag Tunic", "破布上衣"),
    ("ITEM_LEATHER_TUNIC", "Leather Tunic", "皮甲上衣"),
    ("ITEM_LEATHER_HELM", "Leather Helmet", "皮頭盔"),
    ("ITEM_BRONZE_CUIRASS", "Bronze Plate Cuirass", "青銅胸甲"),
    ("ITEM_WOLF_FUR_CAPE", "Wolf Fur Cape", "狼毛披風"),
    ("ITEM_HARD_ANTLER", "Hard Antler", "堅硬鹿角"),
    ("ITEM_SWAMP_KEY", "Swamp Key", "沼澤鑰匙"),
    ("ITEM_WISHBONE", "Wishbone", "許願骨"),
    ("ITEM_DRAGON_TEAR", "Dragon Tears", "龍淚"),
    ("ITEM_TORN_SPIRIT", "Torn Spirit", "撕裂之魂"),
    ("ITEM_QUEEN_DROP", "Majestic Carapace", "女王甲殼"),
    ("ITEM_ASHLANDS_RELIC", "Ashlands Relic", "灰燼遺物"),
    ("ITEM_CROWN_OF_VALHEIM", "Crown of Valheim", "英靈之冠"),
    ("ITEM_TROPHY_EIKTHYR", "Eikthyr Trophy", "艾克瑟戰利品"),
    ("ITEM_TROPHY_ELDER", "The Elder Trophy", "長老戰利品"),
    ("ITEM_TROPHY_BONEMASS", "Bonemass Trophy", "骨塊戰利品"),
    ("ITEM_TROPHY_MODER", "Moder Trophy", "莫德戰利品"),
    ("ITEM_TROPHY_YAGLUTH", "Yagluth Trophy", "亞格魯斯戰利品"),
    ("ITEM_TROPHY_QUEEN", "The Queen Trophy", "女王戰利品"),
    ("ITEM_TROPHY_FADER", "Fader Trophy", "法德戰利品"),
    ("ITEM_TROPHY_FROST_SOVEREIGN", "Frost Sovereign Trophy", "冰霜君王戰利品"),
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

Fixed the WebRTC P2P multiplayer bugs that caused missing remote Viking avatars and missing World Chat messages, added regression tests, and re-exported `docs/`.

### Root Causes & Fixes
1. **[network_manager.gd](common/autoloads/network_manager.gd)**
   - **Pre-connect RPC guard (`_is_peer_connected()`):** Client-to-host senders (`broadcast_local_player_state`, `broadcast_public_player_status`, `broadcast_player_action`, `broadcast_projectile_spawn`/`hit`, `broadcast_world_delta`, chest/enemy/PvP/boss/loot/ship requests, `set_local_sleeping`, and `notify_terrain_ready`) now wait until `MultiplayerPeer.CONNECTION_CONNECTED`. This stops the `Trying to call an RPC via a multiplayer peer which is not connected` flood, avoids caching unsent `_last_sent_public_status` / `_last_sent_state_flags`, and stops early calls from consuming `_pending_terrain_ready`. `send_chat_message()` now posts a local system notice if sent before connecting, and `_on_connected_to_server()` resets diff caches before `_rpc_register_profile`.
   - **WebRTC ICE race & state logging:** `_handle_signaling_message()` keeps `_remote_desc_set[from_id] = false` until the browser's async `setRemoteDescription()` resolves (queued candidates wait in `_pending_ice`, flushing when `"answer"` is created in `_on_rtc_sdp_created()` or via `_tick_ice_flush_timers()` once stable / timed out). `_poll_signaling()` logs `STATE_FAILED` / `STATE_DISCONNECTED` peer transitions into debug log and chat.
   - **Hydration & visibility races:** Extracted `_complete_peer_hydration()` with a `3s` auto-hydration timer (`5s` from `_on_peer_connected`, or `0.5s` grace fallback when `_rpc_submit_player_state` arrives), guarded RPC emits with `can_send_to_peer` (`multiplayer.get_peers().has(peer_id)`), and stopped `_relay_player_state()` from marking `_peer_visible_peers[sender_id]` while `sender_id` is unhydrated.
   - **Cached peer replay & spawn alignment:** Client `_rpc_receive_player_state()` / `_rpc_receive_public_status()` now cache `_last_peer_states` and `_peer_public_status`, added `replay_cached_remote_peers()`, and `_rpc_sync_world_meta()` clears stale solo-world `pos` / `active_dungeon` keys from `SaveManager.player_state`.
2. **[main_game.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/scenes/main_game.gd)**
   - Calls `NetworkManager.replay_cached_remote_peers()` in `_ready()` so peers received during menu/loading spawn immediately.
   - Snaps joining clients to `player.respawn_position` on `_on_world_synced()` when `_pending_terrain_ready` is set so both players start in zone `(0, 0)`.
   - Added self-skip guard (`if peer_id == local_id: return`) to `_on_remote_player_public_status()`.
3. **[test_runner.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/tests/test_runner.gd)**
   - Added assertions covering pre-connect guards, ICE queueing & timer cleanup, premature-visibility prevention, hydration timer fallback, `replay_cached_remote_peers()`, and solo spawn-position reset.
4. **Web export (`docs/index.html`, `docs/index.pck`)**
   - Re-exported release build with `Godot --headless --path . --export-release "Web" docs/index.html`.

### Verification
- `--import --quit`: passed.
- `--check-only -s` on `network_manager.gd` and `main_game.gd`: exited `0` (only expected standalone autoload-identifier messages).
- `tests/test_runner.tscn`: **288 passed, 0 failed** (with zero unknown-peer RPC errors).
- `gl_compatibility` smoke tests (`main_game.tscn`, `gm_test_map.tscn`): exited `0`, no `SHADER ERROR` or `SCRIPT ERROR`.
- Live 2-client test of exported `docs/` against headless `--server` (`ws://127.0.0.1:8765`): both browser clients connected with zero RPC errors, both rendered remote avatars (`Viking [HOST]` and `Bjorn` with live `20 / 25 HP`), and P1's `"hi p1"` chat appeared live on P2.

Skipped: live 2-tab **WebRTC** ICE exchange over `trycloudflare.com` / `valheim.298787.xyz` (headless Chromium returns 0 ICE candidates in this environment, so live verification used the Direct WS transport with the same RPC/hydration/chat path) and no TURN relay was added. Risk: hard-refresh both browser tabs after pushing `docs/` so neither loads a cached older `index.pck`, and strict symmetric NATs may still require a TURN server.

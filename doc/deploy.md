cd server && pnpm install && pnpm start
cd server && pnpm run tunnel
# (Uses server/cloudflared-quick.yml so any global ~/.cloudflared/config.yml does not return HTTP 404 / WS code 1006)
/Applications/Godot.app/Contents/MacOS/Godot --headless --export-release "Web" docs/index.html

https://theinkspots.github.io/valheim-web-open-world-rpg-godot/?ws=wss://opera-popularity-sarah-commercial.trycloudflare.com

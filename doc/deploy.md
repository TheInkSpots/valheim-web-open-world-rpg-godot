cd server && pnpm install && pnpm start
cd server && pnpm run tunnel
# (Uses server/cloudflared-quick.yml so any global ~/.cloudflared/config.yml does not return HTTP 404 / WS code 1006)
/Applications/Godot.app/Contents/MacOS/Godot --headless --export-release "Web" docs/index.html

https://theinkspots.github.io/valheim-web-open-world-rpg-godot/?ws=wss://opera-popularity-sarah-commercial.trycloudflare.com


curl -sS -i http://localhost:8012/health


curl -sS -i https://badge-logan-longitude-derek.trycloudflare.com/health
dig +short @1.1.1.1 badge-logan-longitude-derek.trycloudflare.com

Add an ingress rule in ~/.cloudflared/config.yml:
- hostname: valheim.8819033.xyz
  service: http://localhost:8080
Route DNS once:
cloudflared tunnel route dns 8522091f-d888-4372-bf51-c446e633fe73 valheim.298787.xyz


cloudflared tunnel route dns f1300c20-2c4c-4463-b1c0-929481912298 valheim.298787.xyz


Run the named tunnel:
cloudflared tunnel run f1300c20-2c4c-4463-b1c0-929481912298
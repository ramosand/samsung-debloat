# Samsung Smart TV (Tizen) Debloat & Optimization Kit

> **[Leia em Português (PT-BR)](README.pt-BR.md)**

A practical, 3-layer toolkit to speed up Samsung Smart TVs running **Tizen OS** by disabling tracking/ACR, blocking UI ads via DNS, and uninstalling heavy native background bloatware over **SDB (Smart Development Bridge)** — **without needing Java or the full Tizen Studio IDE**.

Tested on **Samsung The Frame 32" (`QN32LS03B`, Tizen 6.5)** and **Samsung Q80T 55" (`QN55Q80TAGXZD`, Tizen 5.5)**; compatible with most 2020–2026 Samsung Tizen Smart TVs.

---

## Why 3 Layers?

Unlike Android TV / Google TV, Samsung Smart TVs run **Tizen OS**, where:
1. **Native system `.tpk` services** (such as Samsung TV Plus, Gaming Hub, Alexa, wake-up voice engines, AdPlayer, Targeted Ads, and Samsung Health Daemon) **can be uninstalled cleanly via SDB**.
2. **Pre-installed Samsung App Store apps** (`.wgt`) are protected from SDB removal (`wascmd`), so they must be removed or hidden from the TV's own Apps menu.
3. **Home Screen banners, recommendations, and ACR telemetry** are served over the network and are best stopped at the **DNS layer**.

Combining all three layers delivers the biggest real-world improvement in UI responsiveness and RAM usage.

---

## Layer 1: Native TV Settings (5 minutes, zero risk)

Menu labels may vary slightly depending on your Tizen version.

1. **Disable ACR tracking & interest-based ads:**
   - **Settings → All Settings → General & Privacy → Terms & Privacy** → **Privacy Choices**.
   - Turn **OFF** *Viewing Information Services* (ACR), *Interest-Based Advertisements*, and *Voice Recognition Services* (if unused).
2. **Disable heavy auto-launch:**
   - **Settings → General & Privacy → Start Screen Options**.
   - Turn **OFF** *Start with Smart Hub Home* and *Autorun Last App*.
3. **Clear cache & RAM:**
   - **Settings → Support → Device Care → Start Device Care**.
   - Perform a **Cold Reboot** (hold the Power button for ~5 seconds until the Samsung logo reappears, or unplug the TV for 15 seconds).

---

## Layer 2: DNS Ad & Telemetry Blocking

Blocking Samsung's ad and ACR domains prevents the TV from loading heavy banners and previews on the Home Screen.

### Option A: NextDNS (Recommended — free, no extra hardware)
1. Create a free account at [nextdns.io](https://nextdns.io).
2. Under **Privacy → Blocklists**, enable **HaGeZi - Native Tracker - Samsung** (or toggle **Samsung** under *Native Tracking Protection*).
3. Optionally import custom domains from [`dns/samsung-blocklist.txt`](dns/samsung-blocklist.txt) and keep [`dns/samsung-whitelist.txt`](dns/samsung-whitelist.txt) handy if you ever need to allowlist login/store/update domains.
4. On your TV: **Settings → Connection → Network → Network Status → IP Settings → DNS Setting → Enter manually**, enter your NextDNS IPv4 address, and **Cold Reboot** the TV.

### Option B: AdGuard Public DNS (quickest test, no account)
Set your TV's manual DNS to **`94.140.14.14`** and Cold Reboot.

### Option C: Pi-hole / AdGuard Home
Subscribe to HaGeZi's community-maintained Samsung blocklist:
```text
https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/native.samsung.txt
```
See [`dns/samsung-blocklist.txt`](dns/samsung-blocklist.txt) and [`dns/samsung-whitelist.txt`](dns/samsung-whitelist.txt) for curated core domains.

---

## Layer 3: Remove Native Bloatware via SDB (macOS & Linux)

### 1. Install standalone SDB (no Java or Tizen Studio required)
```bash
git clone https://github.com/ramosand/samsung-debloat.git
cd samsung-debloat
./scripts/tizen-debloat.sh install-sdb
```
> **Apple Silicon Macs (M1/M2/M3/M4):** Samsung's official `sdb` binary is `x86_64`. The installer automatically checks for **Rosetta 2** and offers to install it if missing.

### 2. Enable Developer Mode on your Samsung TV
1. Find your computer's local IP address (you can run `./scripts/tizen-debloat.sh local-ip`, e.g. `192.168.1.15`).
2. On the TV, open the **Apps** screen.
3. Type **`1 2 3 4 5`** on the remote (on minimalist remotes, press `123` to open the on-screen keypad).
4. Toggle **Developer Mode** to **ON**.
5. Enter your computer's local IP in **Host PC IP** and press **OK**.
6. **Unplug the TV from power for 15 seconds (Cold Reboot)** and turn it back on. *(Note: On The Frame models, pressing Power only enters Art Mode/standby and will NOT open port `26101`.)*
7. Find the TV's IP under **Settings → Connection → Network → Network Status**.

### 3. Diagnose, connect, and debloat
```bash
# 1. Verify Developer Mode status and port 26101
./scripts/tizen-debloat.sh info <TV_IP>

# 2. Connect to the TV
./scripts/tizen-debloat.sh connect <TV_IP>

# 3. Back up the full list of installed apps (saved in logs/)
./scripts/tizen-debloat.sh list

# 4. Preview the safe native debloat preset (dry run)
./scripts/tizen-debloat.sh remove-file presets/safe-debloat.txt --dry-run

# 5. Apply the safe preset (asks for confirmation; pass -y to skip prompt)
./scripts/tizen-debloat.sh remove-file presets/safe-debloat.txt

# 5b. Example: keep Samsung TV Plus without editing the preset
./scripts/tizen-debloat.sh remove-file presets/safe-debloat.txt --exclude com.samsung.tv.tvplus,com.samsung.tv.tvPlusDeeplinker

# 6. Disconnect and stop local SDB server
./scripts/tizen-debloat.sh disconnect
```

### Safe Preset Packages ([`presets/safe-debloat.txt`](presets/safe-debloat.txt))

| Package ID | Description | Tested Result |
|---|---|---|
| `com.samsung.tv.tvplus` | Samsung TV Plus | Removed cleanly |
| `com.samsung.tv.tvPlusDeeplinker` | Samsung TV Plus Deeplinker | Removed cleanly |
| `com.samsung.tv.gaminghub` | Samsung Gaming Hub | Removed cleanly |
| `com.samsung.tv.targeted-ad-service` | Targeted Advertisement Service | Removed cleanly |
| `com.samsung.tv.adplayer` | Built-in Ad Player | Removed cleanly |
| `com.samsung.tv.alexa-client` | Alexa Client (+ fullscreen app) | Removed cleanly |
| `com.samsung.tv.wakeup-engine-alexa` | Alexa always-listening wake-up engine | Removed cleanly |
| `com.samsung.tv.wakeup-engine-bixby` | Bixby always-listening wake-up engine | Removed cleanly |
| `samsunghealth-service-tv` | Samsung Health background daemon | Removed cleanly |

### After Debloating
1. **Cold Reboot** the TV (unplug for 10 seconds) to free RAM from the removed background services.
2. **Turn OFF Developer Mode** (`Apps → 1 2 3 4 5 → OFF`) to close port `26101` for security. Removed packages remain uninstalled.

---

## Restoring Removed Packages
All changes are reversible: performing a **Factory Reset** on the TV restores all pre-installed Tizen packages.

## Disclaimer
Use at your own risk. Always inspect [`presets/safe-debloat.txt`](presets/safe-debloat.txt) and comment out any service you actively use (such as Alexa, Gaming Hub, or Samsung TV Plus) before running. This project is not affiliated with Samsung Electronics.

## License
[MIT](LICENSE)

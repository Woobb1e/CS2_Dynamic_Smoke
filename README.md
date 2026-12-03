# [CS:S v34] CS2 Dynamic Smoke

## Requirements
| Requirement | Version |
| :--- | :--- |
| SourceMod | `1.11+` |
| Server Build | `4100` Or `4044`

---

## Installation
1. Compile `CS2_Dynamic_Smoke.sp` into `CS2_Dynamic_Smoke.smx`.
2. Upload `CS2_Dynamic_Smoke.smx` to your server's `cstrike/addons/sourcemod/plugins/` folder.
3. Restart your server or change the map to load the plugin.
4. A config file will be automatically generated at:
   `cstrike/cfg/sourcemod/CS2_Dynamic_Smoke.cfg`

---

## Configuration (ConVars)

You can edit these settings in `cfg/sourcemod/CS2_Dynamic_Smoke.cfg`:

| ConVar | Default | Description |
| :--- | :---: | :--- |
| `sm_cs2smoke_enabled` | `1` | Enable (`1`) or disable (`0`) the plugin. |
| `sm_cs2smoke_radius` | `260.0` | Blast radius around the HE grenade that clears smoke. |
| `sm_cs2smoke_smoke_life` | `18.0` | Total expected lifetime of a smoke grenade (in seconds). |
| `sm_cs2smoke_respawn_delay` | `1.3` | How long the smoke stays cleared before reappearing (in seconds). |
| `sm_cs2smoke_min_remaining` | `1.0` | Minimum lifetime (in seconds) for a respawned smoke. |
| `sm_cs2smoke_register_delay` | `0.20` | Delay before detecting the smoke entity after detonation. |
| `sm_cs2smoke_find_distance` | `220.0` | Search radius used to match the smoke particle entity. |
| `sm_cs2smoke_debug` | `0` | Enable (`1`) or disable (`0`) debug messages in server logs. |

---

## Credits
- **Authors:** Woobbie & @kam.moh
- **Repository:** [GitHub - CS2_Smoke](https://github.com/Woobb1e/CS2_Smoke)

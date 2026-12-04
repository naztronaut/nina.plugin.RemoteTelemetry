# Remote Telemetry for N.I.N.A.

A N.I.N.A. 3.x plugin that runs a small, **read-only** HTTP server inside NINA and publishes live session telemetry as JSON, plus a built-in multi-device dashboard.

- Connected equipment: camera, mount, guider, focuser, filter wheel, rotator, dome, flat panel, switches
- Weather and safety monitor
- Advanced sequence state, current target, running instructions
- Last saved frame: metadata, HFR, star count, statistics and an auto-stretched JPEG preview
- NINA log tail and a separate errors/warnings feed
- Image history (HFR / stars chart)

## Install / build

```powershell
dotnet build -c Release
```

The build copies the DLL to `%LOCALAPPDATA%\NINA\Plugins\3.0.0\Naztronomy.NINA.RemoteTelemetry`. Restart NINA, then open **Options → Plugins → Remote Telemetry**.

To produce a release zip + manifest locally: `./Package-Plugin.ps1` (output in `artifacts/release`).

### Releasing

1. Bump `AssemblyVersion`/`AssemblyFileVersion` in `Properties/AssemblyInfo.cs` and add a `## <version>` section to `CHANGELOG.md`.
2. Either push a tag `v<version>` (e.g. `git tag v1.1.0.0; git push origin v1.1.0.0`) or run the **Release** workflow from the Actions tab.
3. The workflow builds the DLL and publishes a GitHub release with the plugin zip and its NINA `manifest.json` (Installer URL and SHA256 already filled in).
4. Copy the manifest to `manifests/r/Remote Telemetry/3.0.0/<version>/manifest.json` in a fork of [nina.plugin.manifests](https://github.com/isbeorn/nina.plugin.manifests) and open a pull request. If the `MANIFESTS_PAT` secret is set, the workflow pushes this to a `remote-telemetry-<version>` branch on your fork and links the PR in the run summary.

## Settings

| Setting           | Default | Notes                                                                                          |
| ----------------- | ------- | ---------------------------------------------------------------------------------------------- |
| Server enabled    | on      |                                                                                                |
| Port              | `8787`  | Windows Firewall may prompt to allow NINA on first start.                                      |
| API key           | empty   | When set, `/api/*` requires `X-Api-Key: <key>`, `Authorization: Bearer <key>` or `?key=<key>`. |
| Allowed origins   | `*`     | CORS. Restrict to e.g. `http://100.101.102.103:8787` if you host the dashboard elsewhere.      |
| Preview max width | `1280`  | Width of the JPEG preview.                                                                     |
| HTTPS on tailnet  | off     | Runs `tailscale serve` so the dashboard is also at `https://<pc>.<tailnet>.ts.net:<port>/`.    |
| HTTPS port        | `8788`  | Tailnet port for the HTTPS address. Only this one Serve rule is ever added or removed.         |

The options page lists the URLs this machine is reachable on (LAN, Tailscale `100.x` address, hostname, and the HTTPS address when enabled).

### HTTPS on your tailnet (Tailscale Serve)

Tick **Serve the dashboard over HTTPS on my tailnet** to publish the dashboard at an HTTPS address with a certificate managed by Tailscale. This is needed for the hosted dashboard (an https page can't call `http://` NINAs) and for copying card snapshots to the clipboard. The plain LAN address keeps working.

- One-time tailnet setup: enable **MagicDNS** and **HTTPS Certificates** in the Tailscale admin console (DNS page). The status line tells you if they're missing.
- Only devices on your tailnet can reach it (`tailscale serve`, never Funnel). The rule survives reboots; unticking removes it.
- If Windows refuses because NINA isn't running as the Tailscale operator, the status shows the one-line command to run in an administrator terminal.
- Certificate names (`<pc>.<tailnet>.ts.net`) appear in public certificate-transparency logs.

## Dashboard

Open `http://<nina-host>:8787/` in a browser. The page served by any NINA instance can add **other** NINA instances (Devices → Add); the device list and layout are stored in the browser's local storage. The chips in the top bar show each device's health (green = OK, amber = unsafe or errors, red = offline, ▶ = sequence running).

- **Full view**: pick a NINA from the view dropdown (or click its chip) to see every card for that instance.
- **My dashboard**: a custom layout where each card has its own source, e.g. _Guiding_ from NINA A and NINA B side by side plus _Last frame_ from NINA A. Use **Edit layout → Add card**, then ◀ ▶ to reorder, ⇔ to change width, ✕ to remove.

Each NINA is polled once no matter how many cards use it.

**Config** (top bar) exports your devices, layout and display settings to a JSON file (optionally including API keys) and imports it again, e.g. to move to another browser or as a backup. Everything is stored only in the browser.

**Cards per NINA** (in Config, or **Cards** next to a device in Devices) chooses which cards each NINA shows. Unticked cards disappear from the Full view, My dashboard and Add card for that NINA, and the dashboard stops requesting their data. The choice is saved per device and included in config exports. Log, Errors & warnings and Guiding history start off; tick them to turn them on.

**Help** (top bar, or press `?`) explains each part of the screen and every card, lists keyboard shortcuts and links to the documentation, GitHub issues and Discord. Card titles and top-bar buttons also have tooltips.

Each card's camera button saves a snapshot of that card as JPG or copies it to the clipboard (copying needs an `https://` or `localhost` page).

- **At a glance**: the Full view starts with a strip showing safety, sequence/exposure, target and filter, guiding RMS, HFR trend, time to the meridian flip and time to astronomical dawn/dark at the observatory.
- **Cards** can be collapsed with the chevron (Log and Errors & warnings start collapsed). In **Edit layout**, drag cards to reorder them (or use ◀ ▶), and **Reset layout** restores the default cards.
- **Last frame**: click the preview to open a viewer with zoom (wheel, pinch, +/−, double-click), pan (drag) and the 12 most recent frames (← →).
- **Guiding**: hover or tap the graph for a step's values; an optional target band shades the error you're happy with; RMS is shown for the last 20 steps and for the visible window.
- **Guiding history**: average RMS by hour for tonight and last night side by side, from PHD2's guide logs (`Documents\PHD2` on the NINA PC; nights run noon to noon, settling after dithers is left out). Hours above the Guiding card's target band are highlighted.
- **Compact** (top bar) shrinks text and spacing for small screens or wall displays.

### Hosted dashboard

The [nina-remote-telemetry-web](../nina-remote-telemetry-web) repo builds the same dashboard as a static Astro site for Cloudflare Pages (or any static host), so you can open your observatories from a domain. Because that site is https, each NINA needs the **HTTPS on your tailnet** option above, and its **Allowed origins** should include the site's address.

## API (v1)

All responses are JSON (camelCase, UTC timestamps, `null` for unavailable values). Only `GET`/`HEAD`/`OPTIONS` are accepted; nothing can control NINA.

| Endpoint                                           | Description                                                                                                                                                                                    |
| -------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `GET /api/v1/openapi.json`                         | OpenAPI 3 spec with every field documented (no API key needed). Import into Postman/Insomnia or any OpenAPI tool. Source: [Api/openapi.json](Naztronomy.NINA.RemoteTelemetry/Api/openapi.json) |
| `GET /api/v1/info`                                 | Plugin/NINA version, machine name, profile, site location, server time                                                                                                                         |
| `GET /api/v1/status`                               | Everything the dashboard needs in one call: info, safety, sequence, devices, last image, issue summary                                                                                         |
| `GET /api/v1/devices`                              | All device snapshots (`connected`, `name`, `driver` + device-specific fields)                                                                                                                  |
| `GET /api/v1/weather`                              | Weather device snapshot                                                                                                                                                                        |
| `GET /api/v1/safety`                               | `{ connected, name, isSafe, state: "safe" \| "unsafe" \| "unknown" }`                                                                                                                          |
| `GET /api/v1/sequence`                             | `isRunning`, `activeTarget`, `runningItems`, `targets`                                                                                                                                         |
| `GET /api/v1/sequence/targets`                     | Advanced Sequencer targets: per-instruction done / total frames, imaged and remaining exposure time                                                                                            |
| `GET /api/v1/images?limit=50`                      | Metadata of recent saved frames (max 300, since NINA start)                                                                                                                                    |
| `GET /api/v1/images/latest`                        | Metadata of the last saved frame                                                                                                                                                               |
| `GET /api/v1/images/latest/preview.jpg`            | JPEG preview of the last saved frame (`X-Image-Id` header)                                                                                                                                     |
| `GET /api/v1/images/{id}/preview.jpg`              | JPEG preview of one of the 12 most recent frames (`hasPreview` in `/api/v1/images`)                                                                                                            |
| `GET /api/v1/logs?limit=200&level=Info&after=<id>` | Log tail; `after` returns only newer entries                                                                                                                                                   |
| `GET /api/v1/issues?limit=100`                     | Recent warnings/errors/fatals                                                                                                                                                                  |
| `GET /api/v1/guiding?after=<unixMs>&limit=600`     | Guide steps (RA/Dec error in px and ″, correction pulses in ms) and dither times; `after` returns only newer steps                                                                             |
| `GET /api/v1/guiding/history`                      | Hourly guiding RMS (total, RA, Dec in ″, frames, lost frames) for tonight and last night, read from PHD2's guide logs in `Documents\PHD2`                                                      |
| `GET /api/v1/scheduler`                            | Target Scheduler right now: imaging / waiting / stopped, project, target, filter, exposure, when the target sets                                                                               |
| `GET /api/v1/scheduler/plan`                       | Tonight's plan (Target Scheduler preview), refreshed automatically once an hour                                                                                                                |
| `POST /api/v1/scheduler/plan/refresh`              | Re-run the preview now (15 s cooldown). Changes nothing in NINA                                                                                                                                |
| `GET /api/v1/scheduler/progress`                   | Projects → targets → per-filter desired / acquired / accepted, remaining count and exposure time                                                                                               |
| `GET /api/v1/scheduler/targets/{id}/statistics`    | HFR / FWHM / eccentricity per filter for a target                                                                                                                                              |
| `GET /api/v1/autofocus`                            | Latest autofocus run (measured points, chosen focus position, fit, R², temperature) plus the last 10 focus positions                                                                           |
| `GET /api/v1/allsky`                               | Latest all-sky image metadata (`imageId`, file name, time, error)                                                                                                                              |
| `POST /api/v1/allsky/refresh`                      | Re-read the all-sky source now                                                                                                                                                                 |
| `GET /api/v1/allsky/image?v=<imageId>&t=<now>`     | The all-sky image (`v`/`t` are cache busters)                                                                                                                                                  |

### Target Scheduler

Enable **API** in Target Scheduler's profile preferences, then check the port (default 8188) under **Target Scheduler** in this plugin's options. Target Scheduler's API has no authentication, so this plugin only calls it on the NINA machine itself and re-serves the data through its own API and key. Leave Target Scheduler's port closed to the network.

Example:

```powershell
Invoke-RestMethod http://astro-pc:8787/api/v1/status -Headers @{ 'X-Api-Key' = '...' }
```

## Security

- Intended for a trusted private network such as Tailscale. **Do not port-forward it to the internet.**
- The API is read-only, but it exposes log content and file names. Set an API key if others share the network.
- Requests are limited to 16 KB headers, 10 s, and 32 concurrent connections. Static files are served only from an embedded allow-list.
-

## License

Remote Telemetry is licensed under the [Mozilla Public License 2.0](LICENSE).

## Authors

- **Nazmus Nasir** - [Naztronomy](https://www.naztronomy.com)

### Social Media & Support:

- **YouTube** - [YouTube.com/Naztronomy](https://www.youtube.com/naztronomy)
- **Patreon** - [Become a Patron](https://www.patreon.com/c/naztronomy)
- **Buy Me a Coffee** - [Become a Supporter](https://www.buymeacoffee.com/naztronomy)
- **Discord** - [Join our Online community](https://discord.gg/yXKqrawpjr)
- **Bluesky** - [Bluesky/Naztronomy.com](https://bsky.app/profile/naztronomy.com)
- **Instagram** - [IG/Naztronomy](https://instagram.com/naztronomy)

## Support the Project

If these scripts have been useful to you, consider supporting the project — it helps fund continued development and new features:

- **Patreon** — [patreon.com/c/naztronomy](https://www.patreon.com/c/naztronomy)
- **Buy Me a Coffee** — [buymeacoffee.com/naztronomy](https://www.buymeacoffee.com/naztronomy)
- **YouTube Memberships** — [youtube.com/naztronomy/join](https://www.youtube.com/naztronomy/join)
- **GitHub Sponsors** — [github.com/sponsors/naztronomy](https://github.com/sponsors/naztronaut)

## Support & Questions

Have questions? You can reach out through several channels:

- Create an issue in the [issues forum](/../../issues)
- Join our [Discord community](https://discord.gg/yXKqrawpjr)
- Comment on the demo videos on YouTube
- Check the help sections within each script

## Contributing

Pull requests are welcome! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for full guidelines. Key points:

- **All pull requests must target the `develop` branch** — do not open PRs against `main` directly
- **New features must be non-breaking** — all existing functionality must continue to work as expected
- Test your changes thoroughly before submitting
- Follow the existing code style and update documentation as needed
- Bug fixes and new features will be reviewed before merging

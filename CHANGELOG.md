# Changelog

## 1.0.0.0 - Unreleased

- First stable release, submitted to the N.I.N.A. plugin manifest repository.

## 0.9.0.0 - Pre-release

First public pre-release.

### Added

- Read-only HTTP server inside NINA (default port `8787`, `GET`/`HEAD`/`OPTIONS` only; nothing can control NINA). Built on a raw TCP listener, so no URL ACL or administrator rights are needed.
- JSON API v1: info, status, devices, weather, safety, sequence and sequence targets, images, logs, issues, guiding, scheduler, autofocus and all-sky. See the README for the full endpoint list.
- OpenAPI 3 spec at `GET /api/v1/openapi.json` with every field documented.
- Device snapshots for camera, mount, guider, focuser, filter wheel, rotator, dome, flat panel, switches, weather and safety monitor.
- Advanced Sequencer state: running instructions, active target and per-target done/total frames with imaged and remaining exposure time.
- **Last frame**: metadata, HFR, star count, statistics and an auto-stretched JPEG preview (16-bit data binned before stretching to keep precision).
- Image history (HFR / stars chart) for the last 300 frames since NINA started.
- NINA log tail and a separate errors/warnings feed.
- Built-in multi-device dashboard served at `/`: add several NINA instances, Full view per NINA and a custom **My dashboard** layout mixing cards from different NINAs. Each NINA is polled once regardless of how many cards use it.
- Plugin options: server on/off, port, optional API key (`X-Api-Key`, `Authorization: Bearer` or `?key=`), allowed CORS origins, preview width, and the URLs this machine is reachable on (LAN, Tailscale, hostname).
- Security limits: 16 KB headers, 10 s request timeout, 32 concurrent connections, static files only from an embedded allow-list, and a Content Security Policy that blocks inline scripts and styles.
- **Target Scheduler**: tonight's plan, project/target progress with per-filter breakdown, imaged time per target and project, and the running target on the Overview.
- **Guiding history** card: hourly RMS for tonight and last night from PHD2's guide logs (`GET /api/v1/guiding/history`).
- **Autofocus** card: latest focus curve, fit, R² and recent focus positions (`GET /api/v1/autofocus`).
- **All-sky** card from a file, folder or URL.
- **HTTPS on your tailnet**: optional Tailscale Serve setup from the plugin options.
- **Hosted dashboard** support (static site for Cloudflare Pages); see the nina-remote-telemetry-web repo.
- **Frame viewer** for the 12 most recent frames, with zoom and pan (`GET /api/v1/images/{id}/preview.jpg`).
- **At a glance** strip: safety, sequence, target, guiding RMS, HFR trend, meridian flip and time to dawn/dark.
- Guide graph hover values, target band and RMS in arcseconds (kept after the guider disconnects).
- Dashboard: collapsible cards, drag-and-drop layout, reset layout, compact mode, card snapshots (JPG/clipboard), and config export/import.
- **Cards per NINA**: choose which cards each NINA shows; hidden cards make no API requests and the choice is exported with the config. Log, Errors & warnings and Guiding history are off by default.
- **Help** (top bar, or press `?`): what each part of the screen and each card shows, keyboard shortcuts and where to get help. Card titles and top-bar buttons have tooltips.
- Target Scheduler progress: projects collapse to a single list with Expand all / Collapse all, aligned columns, row hover highlighting and a live indicator for the imaging target.
- Accessibility: keyboard focus outlines, skip link, tab roles and reduced-motion support; device chips announce their status, charts have text descriptions, and the At a glance strip doesn't interrupt screen readers on every refresh.
- Release workflow (GitHub Actions) that builds the plugin and publishes the zip and NINA manifest.
- Licensed under MPL-2.0.

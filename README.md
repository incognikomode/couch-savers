# Couch Savers

Eight full-screen screensavers for an **Xbox One in Dev Mode**, drawn live by the GPU at 1080p. A small native app written in C++/WinRT and Direct3D 11, with no game engine: the whole package is about 70 KB.

![Lava running on an Xbox One S](screenshots/on-xbox.jpg)
*Lava, captured from an Xbox One S*

## The screensavers

| | |
|---|---|
| ![Starfield](screenshots/starfield.jpg) **Starfield**: drifting through deep space | ![Aurora](screenshots/aurora.jpg) **Aurora**: northern lights over dark hills |
| ![Rain](screenshots/rain.jpg) **Rain**: falling green code | ![Lava](screenshots/lava.jpg) **Lava**: slow blobs that merge and split |
| ![Tunnel](screenshots/tunnel.jpg) **Tunnel**: a glowing, twisting grid | ![Fireworks](screenshots/fireworks.jpg) **Fireworks**: rockets and bursts |
| ![Plasma](screenshots/plasma.jpg) **Plasma**: the demoscene classic | ![Kaleido](screenshots/kaleido.jpg) **Kaleido**: a neon kaleidoscope |

They fade from one to the next every three minutes, with a new random variation each time.

## Controls

| Button | Action |
|---|---|
| A, RB or right | Next screensaver |
| LB or left | Previous |
| X | Stop or resume changing automatically |
| Y | New variation of the current one |

## Build

You need Windows, PowerShell 7, the Visual Studio C++ build tools and Windows SDK 10.0.26100.

```powershell
pwsh -File build.ps1            # makes build\CouchSavers.msix
pwsh -File build.ps1 -Preview   # also draws every saver to build\preview.png
```

The first build creates a self-signed certificate (`CN=HomeDev`) in your Windows account to sign the package.

## Install on the Xbox

1. Put the console in Dev Mode and turn on **Remote Access** in Dev Home.
2. Open the address it shows (`https://<xbox-ip>:11443`) and add `CouchSavers.msix`.

If Remote Access has no password, `python tools/deploy.py <xbox-ip>` installs it, starts it and saves a screenshot.

It opens like any other app. Xbox doesn't let apps replace the built-in idle screensaver. If a heavier one looks choppy, change the app's type from App to Game in Dev Home.

## Support

Couch Savers is free. If you like it, you can [buy me a coffee on Ko-fi](https://ko-fi.com/incogniko).

## Add your own

Each screensaver is one pixel shader in `src/savers.hlsl`. Write a new one, then add its name to `build.ps1` and `src/renderer.h`.

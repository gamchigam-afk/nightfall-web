NIGHTFALL WEB — HYBRID PREVIEW 0.1
===================================

FILES
- index.html              Browser dashboard
- nightfall-bridge.ps1    Local, read-only Windows telemetry bridge
- NIGHTFALL-WEB-START.bat Launcher

QUICK START
1. Extract this folder.
2. Double-click NIGHTFALL-WEB-START.bat.
3. Keep the PowerShell window open.
4. Copy the one-time LOCAL ACCESS TOKEN shown in that window.
5. Open index.html in a browser, or open your GitHub Pages dashboard.
6. Paste the token and press CONNECT.

WHAT WORKS IN THIS PREVIEW
- CPU and RAM usage
- GPU engine peak usage when Windows exposes the counter
- CPU temperature when the existing NIGHTFALL NF-GetTemperature function is available
- Fixed disks, network adapters, top memory processes
- 2-second refresh while connected

CORE COMPATIBILITY
The bridge optionally dot-sources a file named nightfall-core.ps1 in this folder.
For a compatible core adapter, copy the existing NIGHTFALL PowerShell source to
nightfall-core.ps1 only after confirming it does not automatically launch an
interactive menu or perform startup actions when dot-sourced.
The bridge reuses NF-GetTemperature when available. It otherwise falls back to
built-in read-only Windows collectors. This preview does NOT claim that every
3.3 command-line feature has been ported to the browser.

HYBRID MODEL
- Public static interface: GitHub Pages
- Private telemetry: local bridge on 127.0.0.1
- Remote access: not enabled in this preview. For access from another device,
  use a properly authenticated private VPN/overlay network and a separately
  hardened gateway. Do not port-forward 8765 or expose this bridge to the
  public internet.

SECURITY
- The bridge binds only to 127.0.0.1.
- Each launch generates a new 256-bit random access token.
- API requires X-NIGHTFALL-TOKEN.
- Only GET/OPTIONS endpoints exist. No remote command execution or settings
  modification is implemented.
- Keep the token private and close the bridge window when finished.
- Do not weaken the machine-wide PowerShell execution policy.
- If Windows blocks the script, verify the files first and use the normal
  Windows file Properties > Unblock option only when you trust the source.

TROUBLESHOOTING
- Port busy: close another bridge instance or change $Port in the PS1 and
  the endpoint field in index.html.
- Browser CORS error: open index.html locally or serve it from the configured
  GitHub Pages origin. Some browser security configurations may restrict
  public HTTPS pages from calling a local HTTP service; if so, use the local
  dashboard page. Do not disable browser security.
- Missing temperature/GPU: sensor counters are hardware/driver dependent.
- PowerShell 5.1 is the target runtime.

This is a preview scaffold, not a signed installer or a full NIGHTFALL 3.3
feature port. Test on a non-critical Windows account/device first.

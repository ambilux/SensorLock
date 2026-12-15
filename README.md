<p align="center">
  <img src="assets/banner.png" alt="SensorLock — Block unauthorized accelerometer & gyroscope access on Apple Silicon MacBooks" width="100%">
</p>

# SensorLock

A lightweight, native macOS menu bar utility for Apple Silicon MacBooks that blocks unauthorized apps from reading the internal **accelerometer** and **gyroscope** (`AppleSPUHIDDevice`).

No root privileges, no kernel extensions, no Input Monitoring permission, and no disabling System Integrity Protection (SIP).

---

## Install & Build

Requires an Apple Silicon MacBook running macOS 13+ and Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/ambilux/SensorLock.git
cd SensorLock
make
```

This builds `build/SensorLock.app`. Drag it into `/Applications`, open it, and optionally enable **Start at Login** from the menu bar icon.

---

## The Problem

Apple Silicon MacBooks include an internal accelerometer and gyroscope accessible through an undocumented IOKit HID interface (`AppleSPUHIDDevice`) at ~800 Hz.

Unlike the camera, microphone, or keyboard (Input Monitoring), **macOS does not gate these motion sensors behind Privacy & Security (TCC)**. Any local non-root process can silently read raw vibration data with no prompt and no indicator.

Security research — including [BRUTUS (*"Et Tu, MacBook?"*)](https://arxiv.org/abs/2609.21569) and the open-source proof of concept [KeyTremor](https://github.com/ds-kimi/keytremor) — demonstrated that these chassis vibrations are distinct enough per key position to reconstruct typed text at high accuracy (~88–91% of characters with a language model, ~68–70% single-key accuracy without one) using motion sensors alone.

---

## How SensorLock Mitigates It

SensorLock acts as a clean hardware-level lock switch for the two motion sensors:

1. **Exclusive HID Seize (`kIOHIDOptionsTypeSeizeDevice`):** On launch, SensorLock opens only the internal **Accelerometer** (`PrimaryUsagePage = 0xFF00, PrimaryUsage = 3`) and **Gyroscope** (`PrimaryUsagePage = 0xFF00, PrimaryUsage = 9`) in exclusive mode.
2. **Zero Sensor Overhead:** SensorLock never enables sensor reporting (`SensorPropertyReportingState`), so the sensors stay idle with negligible CPU and battery impact.
3. **Kernel-Enforced Rejection:** While SensorLock holds the lock, any other non-root process attempting to open either sensor via `IOHIDDeviceOpen` (normal or seize) or `IOHIDManager` is immediately rejected by macOS with `kIOReturnExclusiveAccess` (`0xe00002c5`) and receives **0 reports**.
4. **Everyday Mac Functions Untouched:** The lid-angle sensor (`0x20 / 138`), ambient light, keyboard, trackpad, display brightness, and sleep/wake are completely untouched.

---

## Features

- **Menu Bar Lock Switch:** Quiet SF Symbol lock indicator showing live status for Accelerometer and Gyroscope.
- **Temporary or Indefinite Unlock:** Unlock for **5 minutes** (auto-relocks on countdown) or **indefinitely** whenever you legitimately want sensor access.
- **Live Active Readers:** While unlocked (or if a sensor is busy), SensorLock inspects the IORegistry and lists which processes currently hold the sensors open.
- **Built-in Protection Test:** Click **Run Protection Test…** to spawn an independent OS process simulating a third-party app and verify live that Accelerometer & Gyroscope are blocked while the Lid Angle sensor and other internal sensors remain accessible.
- **Auto Re-Lock After Sleep:** Automatically re-acquires the exclusive lock after waking from sleep.
- **Start at Login:** Native macOS Login Item integration (`SMAppService`).
- **Hide Menu Bar Icon:** Run completely invisibly in the background; re-opening `SensorLock.app` from Spotlight or Applications brings the icon right back.

---

## Verification

### Inside the App
Open the SensorLock menu and click **Run Protection Test…**. You can test both while **Locked** and while **Unlocked** to observe the difference directly.

### From the Terminal
You can also run the included headless verification suite:

```sh
make verify-bin
./build/verify_sensorlock
```

This tests locking, blocking an external process (`kIOReturnExclusiveAccess`), unlocking, live reader detection, and re-locking.

---

## Threat Model & Limitations

SensorLock is a practical user-space mitigation until Apple adds native TCC privacy controls for motion sensors. Be aware of what it does and does not cover:

- **Blocks:** Any normal (non-root) app, script, or dependency attempting to read the internal accelerometer or gyroscope while SensorLock is running and locked — including attempts to steal the exclusive lock (`kIOHIDOptionsTypeSeizeDevice`) or force 800 Hz reporting on `AppleSPUHIDDriver`.
- **Does not block `HIDIdleTime`:** macOS still exposes keystroke timing (when a key was pressed, not which key) via `HIDIdleTime`. Without accelerometer and gyroscope data, however, vibration-based keystroke reconstruction cannot identify which keys were pressed.
- **Startup order:** If a malicious process already opened the sensors *before* SensorLock started, SensorLock will report the sensor as **In use by another app** and display the active reader so you can inspect or quit it. Enabling **Start at Login** is recommended.
- **Root malware:** A process running with root privileges can terminate any user-space app, including SensorLock.
- **Hardware support:** Designed for Apple Silicon MacBooks running macOS 13 or later.

---

## License

MIT — see [LICENSE](LICENSE).

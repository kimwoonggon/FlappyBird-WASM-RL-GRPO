#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-${ROOT_DIR}/build-wasm}"
PORT="${PORT:-8090}"
HOST="${HOST:-127.0.0.1}"
SAMPLE_WAIT_MS="${SAMPLE_WAIT_MS:-220}"

HTML_FILE="${BUILD_DIR}/flappy-bird.html"
if [[ ! -f "${HTML_FILE}" ]]; then
  echo "[ERROR] Missing ${HTML_FILE}. Build wasm first: ./scripts/build_wasm.sh" >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "[ERROR] python3 is required to serve wasm build." >&2
  exit 1
fi

if ! command -v node >/dev/null 2>&1; then
  echo "[ERROR] node is required for playwright e2e." >&2
  exit 1
fi

if ! command -v npx >/dev/null 2>&1; then
  echo "[ERROR] npx is required for playwright e2e." >&2
  exit 1
fi

if ! node -e "require('playwright')" >/dev/null 2>&1; then
  echo "[INFO] Installing local playwright dependency"
  if [[ ! -f "${ROOT_DIR}/package.json" ]]; then
    npm init -y >/dev/null
  fi
  npm i -D playwright >/dev/null
fi

echo "[INFO] Ensuring Playwright Chromium is installed"
npx playwright install chromium >/dev/null

echo "[INFO] Serving ${BUILD_DIR} on http://${HOST}:${PORT}"
python3 -m http.server "${PORT}" --bind "${HOST}" --directory "${BUILD_DIR}" >/tmp/flappy_wasm_server.log 2>&1 &
SERVER_PID=$!
trap 'kill ${SERVER_PID} >/dev/null 2>&1 || true' EXIT

HOST="${HOST}" PORT="${PORT}" SAMPLE_WAIT_MS="${SAMPLE_WAIT_MS}" node <<'NODE'
const { chromium } = require('playwright');

(async () => {
  const host = process.env.HOST || '127.0.0.1';
  const port = process.env.PORT || '8090';
  const sampleWaitMs = Number.parseInt(process.env.SAMPLE_WAIT_MS || '220', 10);
  const url = `http://${host}:${port}/flappy-bird.html`;

  const browser = await chromium.launch({
    headless: true,
    args: [
      '--use-angle=swiftshader',
      '--use-gl=angle',
      '--enable-webgl',
      '--ignore-gpu-blocklist',
      '--disable-gpu-sandbox'
    ],
  });

  const page = await browser.newPage();
  const errors = [];
  const isIgnorableConsoleError = (text) =>
    text.includes("cpuid_info.cc:95") && text.includes("Unknown CPU vendor");
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (msg) => {
    if (msg.type() === 'error') {
      const text = msg.text();
      if (!isIgnorableConsoleError(text)) {
        errors.push(text);
      }
    }
  });

  await page.goto(url, { waitUntil: 'networkidle' });
  await page.waitForTimeout(1800);

  const canvas = page.locator('canvas');
  if ((await canvas.count()) < 1) {
    throw new Error('canvas not found');
  }

  await page.waitForFunction(
    () => typeof window !== 'undefined' && !!window.__flappyDebug && Number.isFinite(window.__flappyDebug.fps),
    { timeout: 8000 }
  );

  const readDebug = async () =>
    page.evaluate(() => ({
      aiControl: !!window.__flappyDebug.aiControl,
      policyReady: !!window.__flappyDebug.policyReady,
      gameState: window.__flappyDebug.gameState,
      score: window.__flappyDebug.score,
      manualFlapCount: window.__flappyDebug.manualFlapCount,
      birdY: window.__flappyDebug.birdY,
      fps: window.__flappyDebug.fps,
      canvasWidth: window.__flappyDebug.canvasWidth,
      canvasHeight: window.__flappyDebug.canvasHeight,
      canvasCssWidth: window.__flappyDebug.canvasCssWidth,
      canvasCssHeight: window.__flappyDebug.canvasCssHeight,
      audioState:
        typeof window !== 'undefined' &&
        window.miniaudio &&
        Array.isArray(window.miniaudio.devices) &&
        window.miniaudio.devices.length > 0 &&
        window.miniaudio.devices[0] &&
        window.miniaudio.devices[0].webaudio &&
        typeof window.miniaudio.devices[0].webaudio.state === 'string'
          ? window.miniaudio.devices[0].webaudio.state
          : '',
    }));

  const clickHudButton = async (buttonPrefix) => {
    const position = await page.evaluate((prefix) => {
      const dbg = window.__flappyDebug || {};
      const canvasEl = document.getElementById('canvas');
      if (!canvasEl) {
        return null;
      }
      const x = dbg[`${prefix}X`];
      const y = dbg[`${prefix}Y`];
      const w = dbg[`${prefix}W`];
      const h = dbg[`${prefix}H`];
      const cw = canvasEl.width;
      const ch = canvasEl.height;
      if (![x, y, w, h, cw, ch].every(Number.isFinite) || cw <= 0 || ch <= 0) {
        return null;
      }
      return {
        x: ((x + w * 0.5) / cw) * canvasEl.clientWidth,
        y: ((y + h * 0.5) / ch) * canvasEl.clientHeight,
      };
    }, buttonPrefix);
    if (!position) {
      throw new Error(`missing HUD button metrics for ${buttonPrefix}`);
    }
    await canvas.click({ position });
    await page.waitForTimeout(sampleWaitMs);
  };

  const pressHold = async (key) => {
    await page.keyboard.down(key);
    await page.waitForTimeout(sampleWaitMs);
    await page.keyboard.up(key);
    await page.waitForTimeout(120);
  };

  const before = await readDebug();
  await clickHudButton('flapButton');
  const afterStart = await readDebug();

  await clickHudButton('aiButton');
  const afterAiOn = await readDebug();

  await clickHudButton('aiButton');
  const afterAiOff = await readDebug();

  const preTapFlapCount = afterAiOff.manualFlapCount;
  await clickHudButton('flapButton');
  await page.waitForTimeout(80);
  const afterTapFlap = await readDebug();

  if (errors.length > 0) {
    throw new Error(`console/page errors: ${errors.join(' | ')}`);
  }

  if (!Number.isFinite(afterStart.fps) || afterStart.fps <= 0) {
    throw new Error(`invalid fps metric: ${afterStart.fps}`);
  }

  if (before.gameState === afterStart.gameState) {
    throw new Error(`game state did not advance after FLAP button: before=${before.gameState} after=${afterStart.gameState}`);
  }

  if (!afterAiOn.aiControl) {
    throw new Error('AI did not turn ON after AI TOGGLE button press');
  }

  if (afterAiOff.aiControl) {
    throw new Error('AI did not turn OFF after second AI TOGGLE button press');
  }

  if (!Number.isFinite(preTapFlapCount) || !Number.isFinite(afterTapFlap.manualFlapCount)) {
    throw new Error(
      `invalid manualFlapCount values for tap flap check: before=${preTapFlapCount} after=${afterTapFlap.manualFlapCount}`
    );
  }
  if (afterTapFlap.manualFlapCount <= preTapFlapCount) {
    throw new Error(
      `FLAP button tap did not trigger manual flap count: before=${preTapFlapCount} after=${afterTapFlap.manualFlapCount}`
    );
  }

  const internalAspect = afterStart.canvasWidth / afterStart.canvasHeight;
  const cssAspect = afterStart.canvasCssWidth / afterStart.canvasCssHeight;
  if (!Number.isFinite(internalAspect) || !Number.isFinite(cssAspect)) {
    throw new Error(
      `invalid canvas metrics internal=${afterStart.canvasWidth}x${afterStart.canvasHeight} css=${afterStart.canvasCssWidth}x${afterStart.canvasCssHeight}`
    );
  }
  if (Math.abs(cssAspect - internalAspect) > 0.03) {
    throw new Error(
      `canvas aspect mismatch internal=${internalAspect.toFixed(4)} css=${cssAspect.toFixed(4)}`
    );
  }

  if (afterAiOff.audioState === 'suspended') {
    throw new Error('audio context still suspended after user interaction');
  }

  console.log(
    `[METRIC] wasm_smoke fps=${afterStart.fps} policyReady=${afterStart.policyReady ? 1 : 0} state_before=${before.gameState} state_after=${afterStart.gameState}`
  );
  console.log(
    `[METRIC] wasm_ai_toggle on=${afterAiOn.aiControl ? 1 : 0} off=${afterAiOff.aiControl ? 1 : 0} birdY_start=${afterStart.birdY}`
  );
  console.log(
    `[METRIC] wasm_canvas internal=${afterStart.canvasWidth}x${afterStart.canvasHeight} css=${afterStart.canvasCssWidth.toFixed(2)}x${afterStart.canvasCssHeight.toFixed(2)} ratio_internal=${internalAspect.toFixed(4)} ratio_css=${cssAspect.toFixed(4)}`
  );
  console.log(
    `[METRIC] wasm_audio state_after_input=${afterAiOff.audioState || 'unknown'}`
  );
  console.log(
    `[METRIC] wasm_touch_flap count_before=${preTapFlapCount} count_after=${afterTapFlap.manualFlapCount}`
  );

  await browser.close();
})();
NODE

echo "[OK] wasm e2e smoke passed (canvas/runtime/start flow/AI ON-OFF toggle)."

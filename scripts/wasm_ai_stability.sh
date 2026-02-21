#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-${ROOT_DIR}/build-wasm}"
PORT="${PORT:-8090}"
HOST="${HOST:-127.0.0.1}"
DURATION_SEC="${DURATION_SEC:-3600}"
CPU_THROTTLE="${CPU_THROTTLE:-1}"
SAMPLE_MS="${SAMPLE_MS:-500}"
AUTO_RESTART="${AUTO_RESTART:-1}"
MIN_MAX_SCORE="${MIN_MAX_SCORE:-0}"
MAX_GAMEOVERS="${MAX_GAMEOVERS:--1}"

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
  echo "[ERROR] node is required for playwright run." >&2
  exit 1
fi

if ! command -v npx >/dev/null 2>&1; then
  echo "[ERROR] npx is required for playwright run." >&2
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

HOST="${HOST}" \
PORT="${PORT}" \
DURATION_SEC="${DURATION_SEC}" \
CPU_THROTTLE="${CPU_THROTTLE}" \
SAMPLE_MS="${SAMPLE_MS}" \
AUTO_RESTART="${AUTO_RESTART}" \
MIN_MAX_SCORE="${MIN_MAX_SCORE}" \
MAX_GAMEOVERS="${MAX_GAMEOVERS}" \
node <<'NODE'
const { chromium } = require('playwright');

(async () => {
  const host = process.env.HOST || '127.0.0.1';
  const port = process.env.PORT || '8090';
  const durationSec = Number.parseInt(process.env.DURATION_SEC || '3600', 10);
  const cpuThrottle = Number.parseFloat(process.env.CPU_THROTTLE || '1');
  const sampleMs = Number.parseInt(process.env.SAMPLE_MS || '500', 10);
  const autoRestart = (process.env.AUTO_RESTART || '1') !== '0';
  const minMaxScore = Number.parseInt(process.env.MIN_MAX_SCORE || '0', 10);
  const maxGameovers = Number.parseInt(process.env.MAX_GAMEOVERS || '-1', 10);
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
  const client = await page.context().newCDPSession(page);
  if (Number.isFinite(cpuThrottle) && cpuThrottle > 1) {
    await client.send('Emulation.setCPUThrottlingRate', { rate: cpuThrottle });
  }

  const errors = [];
  const isIgnorableConsoleError = (text) =>
    text.includes('cpuid_info.cc:95') && text.includes('Unknown CPU vendor');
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
  await page.waitForFunction(
    () => typeof window !== 'undefined' && !!window.__flappyDebug && Number.isFinite(window.__flappyDebug.fps),
    { timeout: 20000 }
  );
  await page.waitForFunction(
    () =>
      typeof window !== 'undefined' &&
      !!window.__flappyPolicyRuntime &&
      (window.__flappyPolicyRuntime.ready || window.__flappyPolicyRuntime.failed),
    { timeout: 60000 }
  );

  const canvas = page.locator('canvas');
  const clickHudButton = async (buttonPrefix, waitMs = 250) => {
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
    await page.waitForTimeout(waitMs);
  };

  await clickHudButton('flapButton');
  await clickHudButton('aiButton');

  const startedAt = Date.now();
  const endAt = startedAt + durationSec * 1000;
  let maxScore = 0;
  let gameovers = 0;
  let aiOnSamples = 0;
  let playingSamples = 0;

  while (Date.now() < endAt) {
    const debug = await page.evaluate(() => ({
      aiControl: !!window.__flappyDebug?.aiControl,
      gameState: window.__flappyDebug?.gameState,
      score: window.__flappyDebug?.score,
      fps: window.__flappyDebug?.fps,
      policyReady: !!window.__flappyDebug?.policyReady,
      runtimeFailed: !!window.__flappyPolicyRuntime?.failed,
    }));

    if (debug.aiControl) {
      aiOnSamples++;
    }
    if (debug.gameState === 1) {
      playingSamples++;
    }
    if (typeof debug.score === 'number' && debug.score > maxScore) {
      maxScore = debug.score;
    }

    if (debug.gameState === 2) {
      gameovers++;
      if (autoRestart) {
        await clickHudButton('flapButton', 80);
      }
    }

    await page.waitForTimeout(sampleMs);
  }

  if (errors.length > 0) {
    throw new Error(`console/page errors: ${errors.join(' | ')}`);
  }

  const elapsedSec = ((Date.now() - startedAt) / 1000).toFixed(1);
  console.log(
    `[STABILITY] duration_sec=${elapsedSec} cpu_throttle=${cpuThrottle} max_score=${maxScore} gameovers=${gameovers} ai_on_samples=${aiOnSamples} playing_samples=${playingSamples}`
  );

  if (maxScore < minMaxScore) {
    throw new Error(`max score below threshold: max_score=${maxScore} threshold=${minMaxScore}`);
  }
  if (maxGameovers >= 0 && gameovers > maxGameovers) {
    throw new Error(`gameover count exceeded threshold: gameovers=${gameovers} threshold=${maxGameovers}`);
  }

  await browser.close();
})();
NODE

echo "[OK] wasm AI stability run complete."

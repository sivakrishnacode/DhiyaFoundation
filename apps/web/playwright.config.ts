import { defineConfig, devices } from '@playwright/test';
const port = Number(process.env.E2E_PORT ?? 3100);
export default defineConfig({
  testDir: 'e2e', outputDir: `test-results/${port}`, fullyParallel: true, workers: Number(process.env.E2E_WORKERS ?? 1), timeout: 60_000, expect: { timeout: 15_000 },
  use: { baseURL: `http://localhost:${port}`, channel: 'chrome', trace: 'retain-on-failure', timezoneId: 'America/New_York' },
  projects: [{ name: 'desktop', use: { ...devices['Desktop Chrome'], channel: 'chrome' } }],
  webServer: { command: `npx next start -p ${port}`, url: `http://localhost:${port}/login`, reuseExistingServer: false },
});

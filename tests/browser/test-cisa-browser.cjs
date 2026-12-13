const assert = require('node:assert/strict')
const fs = require('node:fs')
const os = require('node:os')
const path = require('node:path')
const { pathToFileURL } = require('node:url')
const { webcrypto } = require('node:crypto')
const { chromium } = require('playwright-core')

const root = path.resolve(__dirname, '../..')
const htmlUrl = pathToFileURL(path.join(root, 'docs/cisa-domain-4-5-case-quiz.html')).href
const edge = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe'
const outputDir = fs.mkdtempSync(path.join(os.tmpdir(), 'cisa-browser-qa-'))

function decode(value) { return Buffer.from(value, 'base64url') }

async function unlockAndSelectTeam(page, password) {
  await page.locator('#round-password').fill(password)
  await page.locator('#unlock-form button').click()
  await page.locator('#team-panel').waitFor({ state: 'visible' })
  await page.locator('#class-select').selectOption('Audit-2')
  const members = page.locator('.member-select')
  await members.nth(0).selectOption({ index: 1 })
  await members.nth(1).selectOption({ index: 2 })
  await page.locator('#team-form button[type=submit]').click()
  assert.equal(await page.locator('.round.active .question textarea').count(), 16)
  assert.ok(!/\b(?:round|ronde)\s*[12]\b/i.test(await page.locator('body').innerText()))
}

async function inspectExport(page, expectedRound, filename) {
  page.once('dialog', dialog => dialog.accept())
  const pending = page.waitForEvent('download')
  await page.locator('#export-button').click()
  const download = await pending
  assert.ok(download.suggestedFilename().endsWith('.cisaenc'))
  const filePath = path.join(outputDir, filename)
  await download.saveAs(filePath)
  const envelope = JSON.parse(fs.readFileSync(filePath, 'utf8'))
  assert.equal(envelope.format, 'cisa-d4d5-encrypted/v1')
  const envLine = fs.readFileSync(path.join(root, '.env.cisa.local'), 'utf8').trim()
  const privateJwk = JSON.parse(envLine.slice(envLine.indexOf('=') + 1))
  const privateKey = await webcrypto.subtle.importKey('jwk', privateJwk, { name: 'RSA-OAEP', hash: 'SHA-256' }, false, ['decrypt'])
  const rawKey = await webcrypto.subtle.decrypt({ name: 'RSA-OAEP' }, privateKey, decode(envelope.wrapped_key))
  const aesKey = await webcrypto.subtle.importKey('raw', rawKey, 'AES-GCM', false, ['decrypt'])
  const plain = await webcrypto.subtle.decrypt({ name: 'AES-GCM', iv: decode(envelope.iv) }, aesKey, decode(envelope.ciphertext))
  const payload = JSON.parse(new TextDecoder().decode(plain))
  assert.equal(payload.round, expectedRound)
  assert.equal(payload.class, 'Audit-2')
  assert.equal(payload.members.length, 2)
  assert.equal(Object.keys(payload.answers).length, 16)
  assert.equal(payload.answers[`r${expectedRound}-d4-q01`], 'Jawaban uji yang tersimpan.')
}

async function main() {
  const browser = await chromium.launch({ executablePath: edge, headless: true })
  try {
    const page = await browser.newPage({ acceptDownloads: true, viewport: { width: 1280, height: 900 } })
    await page.goto(htmlUrl)
    await page.locator('#round-password').fill('salahsandi')
    await page.locator('#unlock-form button').click()
    await page.locator('#unlock-status').getByText('Kata sandi tidak cocok.').waitFor()
    assert.equal((await page.locator('#questions-container').innerHTML()).trim(), '')
    await unlockAndSelectTeam(page, 'cendrawasih')
    await page.locator('#show-rubric').click()
    assert.equal(await page.locator('#rubric-dialog').evaluate(node => node.open), true)
    assert.ok((await page.locator('#rubric-dialog').innerText()).includes('Penggunaan bukti'))
    await page.locator('#close-rubric').click()
    assert.equal(await page.locator('#rubric-dialog').evaluate(node => node.open), false)
    await page.locator('.round.active .question textarea').first().fill('Jawaban uji yang tersimpan.')
    await page.reload()
    await unlockAndSelectTeam(page, 'cendrawasih')
    assert.equal(await page.locator('.round.active .question textarea').first().inputValue(), 'Jawaban uji yang tersimpan.')
    await page.screenshot({ path: path.join(outputDir, 'worksheet.png') })
    await inspectExport(page, 1, 'package-1.cisaenc')

    await page.goto(htmlUrl)
    await unlockAndSelectTeam(page, 'perpustakaan')
    await page.locator('.round.active .question textarea').first().fill('Jawaban uji yang tersimpan.')
    await inspectExport(page, 2, 'package-2.cisaenc')
    await page.setViewportSize({ width: 390, height: 844 })
    await page.screenshot({ path: path.join(outputDir, 'mobile.png') })
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth + 1), true, 'Mobile layout has no horizontal overflow')
    console.log(`Browser workflow passed: both packages, rubric, autosave, encrypted exports, mobile width. QA files: ${outputDir}`)
  } finally { await browser.close() }
}

main().catch(error => { console.error(error); process.exitCode = 1 })

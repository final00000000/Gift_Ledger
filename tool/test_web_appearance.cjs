const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const { test } = require('node:test');

const source = fs.readFileSync(path.join(__dirname, '../web/appearance.js'), 'utf8');

function browser({ saved = null, dark = false, storageBlocked = false } = {}) {
  const properties = new Map();
  const meta = { content: '' };
  const style = { setProperty: (key, value) => properties.set(key, value) };
  let onChange;
  const media = {
    matches: dark,
    addEventListener: (_, listener) => { onChange = listener; },
  };
  const localStorage = {
    getItem: () => {
      if (storageBlocked) throw new Error('Storage denied');
      return saved;
    },
    setItem: (_, value) => {
      if (storageBlocked) throw new Error('Storage denied');
      saved = value;
    },
  };
  const window = { localStorage, matchMedia: () => media };
  const document = {
    documentElement: { style },
    querySelector: () => meta,
  };
  vm.runInNewContext(source, { window, document });
  return {
    style, meta, properties,
    saved: () => saved,
    sync: (mode, isDark) => window.giftLedgerAppearance.sync(mode, isDark),
    systemDark: (value) => { media.matches = value; onChange(); },
  };
}

test('首帧及系统变化同步浏览器主题色', () => {
  const page = browser({ dark: true });
  assert.equal(page.style.colorScheme, 'dark');
  assert.equal(page.meta.content, '#171412');
  page.systemDark(false);
  assert.equal(page.style.colorScheme, 'light');
  assert.equal(page.properties.get('--app-background'), '#FAF8F5');
});

test('保存的手动主题覆盖系统且不会被后续系统事件改写', () => {
  const page = browser({ saved: 'dark', dark: false });
  assert.equal(page.meta.content, '#171412');
  page.systemDark(false);
  assert.equal(page.meta.content, '#171412');
  page.sync('light', false);
  page.systemDark(true);
  assert.equal(page.meta.content, '#FAF8F5');
  assert.equal(page.saved(), 'light');
});

test('切回系统恢复后续动态跟随', () => {
  const page = browser({ saved: 'light', dark: true });
  page.sync('system', true);
  assert.equal(page.meta.content, '#171412');
  page.systemDark(false);
  assert.equal(page.meta.content, '#FAF8F5');
  assert.equal(page.saved(), 'system');
});

test('无效设置与存储受限不会阻断启动或切换', () => {
  assert.equal(browser({ saved: 'invalid', dark: true }).meta.content, '#171412');
  const page = browser({ storageBlocked: true, dark: true });
  page.sync('light', false);
  assert.equal(page.style.colorScheme, 'light');
});

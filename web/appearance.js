(() => {
  const key = 'gift_ledger.theme_mode';
  const media = window.matchMedia('(prefers-color-scheme: dark)');
  let mode = 'system';
  try {
    const saved = window.localStorage.getItem(key);
    if (['system', 'light', 'dark'].includes(saved)) mode = saved;
  } catch (_) {
    // 存储受限时仍可跟随系统，本次切换正常生效。
  }

  function apply(dark) {
    const color = dark ? '#171412' : '#FAF8F5';
    document.documentElement.style.colorScheme = dark ? 'dark' : 'light';
    document.documentElement.style.backgroundColor = color;
    document.documentElement.style.setProperty('--app-background', color);
    document.querySelector('meta[name="theme-color"]').content = color;
  }

  function followSystem() {
    apply(mode === 'dark' || (mode === 'system' && media.matches));
  }

  window.giftLedgerAppearance = {
    sync(nextMode, dark) {
      mode = ['system', 'light', 'dark'].includes(nextMode) ? nextMode : 'system';
      try { window.localStorage.setItem(key, mode); } catch (_) {}
      apply(dark);
    },
  };
  media.addEventListener('change', () => {
    if (mode === 'system') followSystem();
  });
  followSystem();
})();

// Only a viewer opened by the local app has a matching per-launch nonce.
export function installKoreanSwitch(stage, getCurrent, getHost) {
  const token = location.hash.slice(1);
  const windows = /^tr-win-[0-9a-f-]{36}$/i.test(token);
  if (!windows && !/^tr-ko-[0-9a-f-]{36}$/i.test(token)) return;
  const suffix = ' [' + token + ']';
  const connection = document.getElementById?.('connection');
  const panel = document.getElementById?.('panel');
  const active = () => document.hasFocus() && document.activeElement === stage
    && !document.hidden && (!connection || connection.hidden) && !panel?.open
    && (!windows || getHost?.()?.platform === 'macos')
    && getCurrent()?.koreanReady?.() === true;
  function refresh() {
    const marked = document.title.endsWith(suffix);
    if (active() && !marked) document.title += suffix;
    else if (!active() && marked) document.title = document.title.slice(0, -suffix.length);
  }
  window.addEventListener('focus', refresh, true);
  window.addEventListener('blur', refresh, true);
  setInterval(refresh, 250);
  if (windows) return active;
  function marker(event) {
    if (!active() || event.code !== 'F18' || !event.ctrlKey || !event.altKey ||
        !event.shiftKey || event.metaKey || !event.isTrusted) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    if (event.type === 'keydown' && !event.repeat) getCurrent().sendRaw('ko-switch-v1');
  }
  window.addEventListener('keydown', marker, true);
  window.addEventListener('keyup', marker, true);
}

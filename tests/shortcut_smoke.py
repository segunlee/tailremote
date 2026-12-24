"""Run with python3 tests/shortcut_smoke.py on a Mac with Playwright and Chrome."""
from pathlib import Path
from playwright.sync_api import sync_playwright

web = Path(__file__).resolve().parents[1] / "web"


def run():
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(channel="chrome")
        page = browser.new_page()
        page.route("http://localhost/**", lambda route: route.fulfill(
            path=web / route.request.url.split("/")[-1], content_type="text/javascript"
        ) if route.request.url.endswith(".js") else route.fulfill(
            content_type="text/html", body='<div id="stage" tabindex="0"></div><input id="local"><div id="connection" hidden></div>'
        ))
        page.goto("http://localhost/#tr-win-12345678-1234-1234-1234-123456789012")
        page.evaluate("""async () => {
          const {installInput} = await import('/input.js');
          const {installKoreanSwitch} = await import('/korean.js');
          window.sent = [];
          window.host = {platform:'macos'};
          const windowsViewerActive = installKoreanSwitch(stage, ()=>({koreanReady:()=>true}), ()=>host);
          installInput({stage, windowsViewerActive, zoom:{}, softKeyboard:local, getHost:()=>host,
            send:e=>sent.push(e)});
          stage.focus();
          stage.addEventListener('keydown', e=>e.stopImmediatePropagation());
        }""")
        cdp = page.context.new_cdp_session(page)

        def marker_event(code, down):
            cdp.send("Input.dispatchKeyEvent", {
                "type": "rawKeyDown" if down else "keyUp", "code": code, "key": code,
                "windowsVirtualKeyCode": 111 + int(code[1:])
            })

        for marker, meta in (("F23", "MetaLeft"), ("F24", "MetaRight")):
            marker_event(marker, True)
            page.keyboard.press("Shift+KeyE")
            marker_event(marker, False)
            events = page.evaluate("sent.splice(0)")
            assert [(e["code"], e["modifiers"]) for e in events] == [
                (meta, 8), ("ShiftLeft", 9), ("KeyE", 9), ("KeyE", 9), ("ShiftLeft", 8), (meta, 0)
            ], events
        page.evaluate("host.platform = 'windows'")
        marker_event("F23", True)
        marker_event("F23", False)
        assert page.evaluate("sent.splice(0).map(e=>e.code)") == ["F23", "F23"]
        page.evaluate("host.platform = 'macos'")
        for direction in ("Left", "Right", "Up", "Down"):
            page.keyboard.press("Control+Alt+Arrow" + direction)
            events = page.evaluate("sent.splice(0)")
            assert [(e["code"], e["modifiers"]) for e in events] == [
                ("ControlLeft", 2), ("AltLeft", 6), ("Arrow"+direction, 6),
                ("Arrow"+direction, 6), ("AltLeft", 2), ("ControlLeft", 0)
            ], events
        page.keyboard.down("Meta")
        page.evaluate("""stage.dispatchEvent(new KeyboardEvent('keydown',
          {code:'KeyW', bubbles:true, cancelable:true}))""")
        page.keyboard.up("Meta")
        assert page.evaluate("sent.splice(0).map(e=>e.modifiers)") == [8, 8, 8, 0]
        page.keyboard.down("Control")
        page.focus("#local")
        page.keyboard.up("Control")
        page.keyboard.press("Control+Alt+ArrowLeft")
        assert page.evaluate("sent.splice(0).map(e=>e.action)") == ["down", "up"]
        page.focus("#stage")
        page.evaluate("connection.hidden = false")
        page.keyboard.press("Control+Alt+ArrowLeft")
        assert page.evaluate("sent") == []
        browser.close()


if __name__ == "__main__":
    run()

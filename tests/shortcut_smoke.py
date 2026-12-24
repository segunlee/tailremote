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
        page.goto("http://localhost/")
        page.evaluate("""async () => {
          const {installInput} = await import('/input.js');
          window.sent = [];
          installInput({stage, zoom:{}, softKeyboard:local, getHost:()=>({platform:'macos'}),
            send:e=>sent.push(e)});
          stage.focus();
          stage.addEventListener('keydown', e=>e.stopImmediatePropagation());
        }""")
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

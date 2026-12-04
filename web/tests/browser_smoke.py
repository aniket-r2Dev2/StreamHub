"""Hosted browser checks for the static provider-directory increment."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import Thread
from playwright.sync_api import sync_playwright, expect

ROOT = Path(__file__).resolve().parents[2]
ARTIFACTS = ROOT / "web" / "test-results"
ARTIFACTS.mkdir(parents=True, exist_ok=True)

class Handler(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(ROOT / "web" / "dist")))
thread = Thread(target=server.serve_forever, daemon=True)
thread.start()
origin = f"http://127.0.0.1:{server.server_port}"

try:
    with sync_playwright() as playwright:
        for engine in ("chromium", "firefox", "webkit"):
            browser = getattr(playwright, engine).launch()
            for scheme in ("light", "dark"):
                context = browser.new_context(color_scheme=scheme, viewport={"width": 1440, "height": 900})
                page = context.new_page()
                errors, outside = [], []
                page.on("pageerror", lambda error: errors.append(str(error)))
                page.on("console", lambda message: errors.append(message.text) if message.type == "error" else None)
                def intercept(route):
                    if route.request.url.startswith(origin + "/"):
                        route.continue_()
                    else:
                        outside.append(route.request.url)
                        route.abort()
                context.route("**/*", intercept)
                page.goto(origin + "/")
                expect(page.locator(".platform-card")).to_have_count(9)
                expect(page.locator("nav a[aria-current=page]")).to_have_text("Home")
                expected_bg = "rgb(244, 243, 239)" if scheme == "light" else "rgb(24, 27, 29)"
                assert page.locator("html").evaluate("(el) => getComputedStyle(el).backgroundColor") == expected_bg
                for width in (320, 375, 768, 1024, 1440):
                    page.set_viewport_size({"width": width, "height": 900})
                    assert page.evaluate("document.documentElement.scrollWidth <= innerWidth"), (engine, scheme, width)
                    expect(page.get_by_role("searchbox")).to_be_visible()
                    assert page.get_by_role("button", name="Favorite Netflix").bounding_box()["height"] >= 44
                page.get_by_role("searchbox").fill("Netflix")
                expect(page.locator(".platform-card")).to_have_count(1)
                favorite = page.get_by_role("button", name="Favorite Netflix")
                expect(favorite).to_be_enabled()
                favorite.focus()
                page.keyboard.press("Space")
                expect(favorite).to_have_attribute("aria-pressed", "true")
                expect(favorite).to_be_focused()
                link = page.get_by_role("link", name="Open Netflix website in new tab")
                expect(link).to_have_attribute("href", "https://www.netflix.com/")
                expect(link).to_have_attribute("rel", "noopener noreferrer")
                page.get_by_role("link", name="Favorites", exact=True).click()
                expect(page.locator(".platform-card")).to_have_count(1)
                page.reload()
                expect(page.get_by_role("button", name="Favorite Netflix")).to_have_attribute("aria-pressed", "true")
                page.get_by_role("button", name="Favorite Netflix").click()
                expect(page.locator(".platform-card")).to_have_count(0)
                expect(page.locator("#empty")).to_contain_text("No favorites")
                page.get_by_role("link", name="Home", exact=True).click()
                page.get_by_label("Category").select_option("Sports")
                expect(page.locator(".platform-card")).to_have_count(2)
                page.get_by_label("Region").select_option("IN")
                expect(page.locator(".platform-card")).to_have_count(2)
                page.get_by_role("searchbox").fill("no such platform")
                expect(page.locator(".platform-card")).to_have_count(0)
                expect(page.locator("#empty")).to_be_visible()
                page.get_by_role("link", name="Privacy", exact=True).click()
                expect(page.get_by_role("heading", name="Your data, your device.")).to_be_visible()
                assert not errors, errors
                assert not outside, outside
                # The functional page has strict CSP and unfiltered console/page error assertions.
                # WebKit's screenshot implementation injects a temporary inline "body {}"
                # stylesheet to synchronize animation state. Keep that tool operation
                # separate from application validation without bypassing production CSP.
                capture = context.new_page()
                capture_errors, capture_console = [], []
                capture.on("pageerror", lambda error: capture_errors.append(str(error)))
                capture.on("console", lambda message: capture_console.append(message.text) if message.type == "error" else None)
                capture.goto(origin + "/")
                expect(capture.locator(".platform-card")).to_have_count(9)
                assert not capture_errors and not capture_console, (capture_errors, capture_console)
                for width in (375, 1440):
                    capture.set_viewport_size({"width": width, "height": 900})
                    assert capture.evaluate("document.documentElement.scrollWidth <= innerWidth"), (engine, scheme, width)
                    capture.screenshot(path=str(ARTIFACTS / f"{engine}-{scheme}-{width}.png"), full_page=True, caret="initial")
                # Allow only the known WebKit screenshot-tool message, only on the
                # separate capture page. No application errors or requests are ignored.
                known = "Refused to apply a stylesheet because its hash, its nonce, or 'unsafe-inline' does not appear in the style-src directive of the Content Security Policy."
                assert not capture_errors, capture_errors
                assert all(engine == "webkit" and message == known for message in capture_console), capture_console
                assert not outside, outside
                capture.close()
                context.close()
                print(f"{engine} {scheme}: responsive, navigation, filtering, persistence, privacy passed")
            # Explicit catalogue and storage failures must not look like successful empty states.
            context = browser.new_context()
            page = context.new_page()
            page.route("**/catalogue.json", lambda route: route.fulfill(status=503, body="unavailable"))
            page.goto(origin + "/")
            expect(page.locator("#catalogue-error")).to_be_visible()
            expect(page.locator("#count")).to_have_text("Catalogue unavailable")
            context.close()
            context = browser.new_context()
            page = context.new_page()
            page.add_init_script("Object.defineProperty(window, 'indexedDB', { get: () => undefined })")
            page.goto(origin + "/")
            expect(page.locator(".platform-card")).to_have_count(9)
            expect(page.locator("#storage-status")).to_be_visible()
            expect(page.get_by_role("button", name="Favorite Netflix")).to_be_disabled()
            context.close()
            browser.close()
finally:
    server.shutdown()
    server.server_close()

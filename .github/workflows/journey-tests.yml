#!/usr/bin/env python3
"""
Automated journey tests — NEXTMOVE free tool.
Runs the 3 free journeys end-to-end, the premium CTAs, the demo widget,
and page-health checks. Any uncaught JS error fails the run.

BEFORE EVERY DEPLOY:   ./predeploy-check.sh        (tests the local file)
AFTER EVERY DEPLOY:    python3 tests/journey_tests.py   (tests the live site)

Exit code 0 = all passed. Any failure = do not ship.
"""
import re
import sys

from playwright.sync_api import sync_playwright

BASE = sys.argv[1] if len(sys.argv) > 1 else "https://app.lanterncrumbstudio.com/"
JOURNEYS = [
    ("missing_delivery", r"deliver", "Missing delivery"),
    ("refund_request", r"refund", "Refund"),
    ("subscription_cancel", r"cancel|subscription", "Subscription"),
]
fails = []
js_errors = []


def check(name, cond, detail=""):
    print(("  PASS  " if cond else "  FAIL  ") + name + (f"  —  {detail}" if detail and not cond else ""))
    if not cond:
        fails.append(name)


with sync_playwright() as p:
    browser = p.chromium.launch()
    page = browser.new_page(viewport={"width": 390, "height": 844})  # iPhone-class viewport
    page.on("pageerror", lambda e: js_errors.append(str(e)))

    for jid, kw, label in JOURNEYS:
        print(f"\n═══ journey: {jid} ═══")
        page.goto(BASE, wait_until="load")
        page.wait_for_timeout(400)
        app_text = page.locator("#app").inner_text()
        check(f"{jid}: tool renders with situation selector", "Pick a situation" in app_text)

        btn = page.locator(f'[data-action="start"][data-id="{jid}"]')
        check(f"{jid}: start button present ({label})", btn.count() > 0)
        if btn.count() == 0:
            continue
        btn.first.click()
        page.wait_for_timeout(250)

        # answer through the wizard (options may auto-advance via data-next)
        for _ in range(15):
            if page.locator(".plan-wrap").count() and page.locator(".plan-wrap").first.is_visible():
                break
            opt = page.locator('[data-action="select-option"]:visible').first
            if opt.count() == 0:
                break
            opt.click()
            page.wait_for_timeout(150)
            nxt = page.locator('[data-action="next"]:visible').first
            if nxt.count():
                nxt.click()
                page.wait_for_timeout(150)

        check(f"{jid}: plan renders", page.locator(".plan-wrap").count() and page.locator(".plan-wrap").first.is_visible())

        goto_l = page.locator('[data-action="goto-letters"]:visible')
        if goto_l.count():
            goto_l.first.click()
            page.wait_for_timeout(250)

        ltr = page.locator(".ltr-body").first
        has_ltr = ltr.count() > 0 and ltr.is_visible()
        check(f"{jid}: letter draft renders", has_ltr)
        if has_ltr:
            check(f"{jid}: letter text matches situation", re.search(kw, ltr.inner_text(), re.I) is not None, ltr.inner_text()[:90])

        tone = page.locator('[data-action="pick-tone"]:visible')
        check(f"{jid}: 3 tone options present", tone.count() >= 3)
        if tone.count() >= 3:
            tone.nth(2).click()
            page.wait_for_timeout(200)
            check(f"{jid}: tone switch keeps letter visible", page.locator(".ltr-body").first.is_visible())

        check(f"{jid}: copy-letter button present", page.locator('[data-action="copy-letter"]:visible').count() > 0)

        home = page.locator('[data-action="home"]:visible')
        if home.count():
            home.first.click()
            page.wait_for_timeout(250)

    print("\n═══ premium CTAs (regression: demo button crash) ═══")
    page.goto(BASE, wait_until="load")
    page.wait_for_timeout(400)
    btns = page.locator('button:has-text("See NEXTMOVE+")')
    check('two "See NEXTMOVE+" CTAs present', btns.count() == 2, str(btns.count()))
    for i in range(min(btns.count(), 2)):
        page.keyboard.press("Escape")
        page.wait_for_timeout(120)
        btns.nth(i).scroll_into_view_if_needed()
        btns.nth(i).click()
        page.wait_for_timeout(400)
        modal = page.locator(".modal:visible")
        ok = modal.count() > 0 and "Unlock the harder situations" in modal.first.inner_text()
        check(f'"See NEXTMOVE+" #{i+1} opens the NEXTMOVE+ modal', ok)
        if modal.count():
            page.locator("[data-action='modal-close']").first.click()
            page.wait_for_timeout(150)
    page.locator("#navPremiumBtn").click()
    page.wait_for_timeout(400)
    check('nav "Get NEXTMOVE+" opens the NEXTMOVE+ modal',
          page.locator(".modal:visible").count() > 0 and "Unlock" in page.locator(".modal:visible").first.inner_text())
    page.keyboard.press("Escape")
    page.wait_for_timeout(150)

    print("\n═══ demo widget ═══")
    d0 = page.locator("#demoPath").inner_text()
    dc = page.locator(".demo-choice").first
    dc.scroll_into_view_if_needed()
    dc.click()
    page.wait_for_timeout(400)
    d1 = page.locator("#demoPath").inner_text()
    check("demo quiz advances on answer click", d1 != d0, f"{d0!r} -> {d1!r}")
    check("demo answer does not open a modal", page.locator(".modal:visible").count() == 0)

    print("\n═══ page health ═══")
    page.set_viewport_size({"width": 390, "height": 844})
    page.goto(BASE, wait_until="load")
    page.wait_for_timeout(500)
    box = page.locator("#situations").first.bounding_box()
    check("mobile: situation selector within first screen", bool(box) and box["y"] < 844, f"y={box and round(box['y'])}")

    bad = page.evaluate(
        """() => {
        const hs=[...document.querySelectorAll('h1,h2,h3,h4,h5,h6')].filter(e=>e.offsetParent!==null);
        const out=[]; let prev=0;
        for(const h of hs){const lvl=+h.tagName[1]; if(prev&&lvl>prev+1) out.push(h.tagName+': '+h.textContent.trim().slice(0,40)); prev=lvl;}
        return out; }"""
    )
    check("heading order: no skipped levels", bad == [], str(bad))
    check("title is descriptive NEXTMOVE title", "NEXTMOVE" in page.title() and "Clear plans" in page.title(), page.title())
    check("no uncaught JS errors during the whole run", js_errors == [], str(js_errors[:2]))

    browser.close()

print()
if fails:
    print(f"JOURNEY TESTS FAILED ({len(fails)}): {fails}")
    sys.exit(1)
print("ALL JOURNEY TESTS PASSED ✅")

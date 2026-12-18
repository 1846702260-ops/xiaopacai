from playwright.sync_api import sync_playwright

with sync_playwright() as p:
    b = p.chromium.launch(executable_path="/usr/bin/chromium", args=["--no-sandbox"])
    t = b.new_page(viewport=dict(width=393, height=770))
    t.set_default_timeout(2500)
    t.on("pageerror", lambda e: print("error", e))
    t.add_init_script(
        "window.calls=[];window.webkit={messageHandlers:{pocket:{postMessage(x){calls.push(x)}}}}"
    )
    t.goto("http://127.0.0.1:8033/")
    t.wait_for_timeout(450)
    t.screenshot(path="build/Home.png")
    for w, h in [(320, 568), (375, 667), (430, 850), (390, 760)]:
        t.set_viewport_size(dict(width=w, height=h))
        t.wait_for_timeout(100)
        assert t.evaluate(
            "feed.scrollWidth===feed.clientWidth && feed.scrollHeight===feed.clientHeight"
        )
    t.click('[data-idea="1"]')
    t.wait_for_selector("[data-retry]")
    t.click("#fresh")
    t.click("#menu")
    t.click("[data-pin]")
    t.fill("#query", "创意")
    t.click("[data-open]")
    t.click("#prefs")
    t.fill("#key", "dummy")
    t.click("#save")
    t.evaluate("receive('saved',true);receive('config',{model:'test'})")
    t.fill("#input", "test")
    t.click("#send")
    assert (
        t.evaluate("calls.filter(x=>x.action=='chat').at(-1).messages.at(-1).content")
        == "test"
    )
    t.evaluate("receive('answer','**ok** <img src=x>')")
    t.click("[data-retry]")
    t.click("#send")
    t.click("[data-retry]")
    t.evaluate("receive('answer','test2')")
    t.click("#menu")
    t.click("[data-del]")
    t.click("#yes")
    assert t.locator("[data-open]").count() == 0
    print("PASS")
    t.click("#close")
    t.click("#brand")
    t.click("#talk")
    t.evaluate("receive('dictation','你好呀')")
    assert t.inner_text("#transcript") == "你好呀"
    t.click("#talk")
    assert (
        t.evaluate("calls.filter(x=>x.action=='chat').at(-1).messages.at(-1).content")
        == "你好呀"
    )
    t.evaluate("receive('delta','你');receive('delta','好')")
    assert t.inner_text("#live") == "你好"
    t.evaluate("receive('answer','你好呀，我在听。')")
    assert t.evaluate("calls.some(x=>x.action=='speak'&&x.text=='你好呀，我在听。')")
    t.wait_for_timeout(2700)
    t.screenshot(path="build/Voice.png")
    t.evaluate("receive('spoken','')")
    t.click("#hang")
    t.click("#plus")
    t.set_input_files("#photo", "Icon60@3x.png")
    t.wait_for_selector("#preview img")
    t.click("#send")
    assert (
        t.evaluate(
            "calls.filter(x=>x.action=='chat').at(-1).messages.at(-1).content[1].type"
        )
        == "image_url"
    )
    t.evaluate("receive('answer','这是一颗戴着金色耳机的小绿芽。')")
    t.wait_for_timeout(450)
    t.screenshot(path="build/Chat.png")
    t.reload()
    t.click("#menu")
    t.click("[data-open]")
    assert "小绿芽" in t.inner_text("#feed")
    print("Voice, streaming, images, storage PASS")
    t.click("#kit")
    t.click("#digest")
    t.wait_for_selector(".recap")
    assert "你好呀" in t.inner_text(".recap")
    print("Offline recap PASS")

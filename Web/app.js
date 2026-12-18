const $ = (id) => document.getElementById(id);
const paths = {
  phone: "M2 15q10-11 20 0l-3 4-5-3v-3h-4v3l-5 3z",
  headset:
    "M3 14v-2a9 9 0 0 1 18 0v2M3 13h4v7H5q-2 0-2-2zM21 13h-4v7h2q2 0 2-2z",
  menu: "M3 7h18M3 16h12",
  new: "M12 4H6a3 3 0 0 0-3 3v11a3 3 0 0 0 3 3h11a3 3 0 0 0 3-3v-6M10 14l1-4 8-8 3 3-8 8z",
  plus: "M12 4v16M4 12h16",
  x: "M6 6l12 12M6 18L18 6",
  send: "M12 20V4m-7 7 7-7 7 7",
  mic: "M9 5a3 3 0 0 1 6 0v7a3 3 0 0 1-6 0zM5 11a7 7 0 0 0 14 0M12 18v4",
  wave: "M3 10v4m4-8v12m5-15v18m5-14v10m4-7v4",
  stop: "M6 6h12v12H6z",
  chat: "M21 11.5a9 9 0 1 0-16.7 4.7L3 21l5-1.4A9 9 0 0 0 21 11.5ZM8 11h.1m3.9 0h.1m3.9 0h.1",
  grid: "M3 4h7v7H3zM14 14h7v7h-7zM3 14h7v7H3zM17.5 2v9M13 6.5h9",
  settings:
    "M9 3h6l1 2 2 1 2 .1 2 5-2 2v2l.4 2.5-4 3-2-1H10l-2 1-4-3 .4-2.5v-2l-2-2 2-5L6 6l2-1zM16 12a4 4 0 1 1-8 0 4 4 0 1 1 8 0",
  heart: "M12 21 3 12C-2 5 7 0 12 7c5-7 14-2 9 5z",
  star: "M10 4q1 8 8 9-7 1-8 9-1-8-8-9 7-1 8-9ZM19 2v6m-3-3h6",
  moon: "M20 15A9 9 0 0 1 9 3a9 9 0 1 0 11 12ZM18 3v6m-3-3h6",
  plan: "M5 4h14q2 0 2 2v13q0 2-2 2H5q-2 0-2-2V6q0-2 2-2M8 2v4m8-4v4M3 9h18M9 15l2 2 4-4",
  refresh:
    "M3 10a9 9 0 0 1 16-4l2 3m0-6v6h-6M21 14a9 9 0 0 1-16 4l-2-3m0 6v-6h6",
  copy: "M9 8h12v13H9zM5 16H3V3h12v2",
  sound: "M3 9h4l5-5v16l-5-5H3zM16 8q4 4 0 8m3-11q6 7 0 14",
  photo: "M3 4h18v16H3zM3 17l6-6 5 5 3-3 4 4M16 8h.1",
  pin: "M9 3h10l-2 7 3 4H5l3-4zM12 14v8",
  trash: "M3 6h18M6 6l1 15h10l1-15M9 3h6M10 10v7m4-7v7",
};
const icon = (k) =>
  '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="' +
  paths[k] +
  '"/></svg>';
const esc = (s) =>
  String(s)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;");
document
  .querySelectorAll("[data-i]")
  .forEach((b) => b.insertAdjacentHTML("afterbegin", icon(b.dataset.i)));
const bridge = window.webkit?.messageHandlers?.pocket;
function native(action, data = {}) {
  bridge?.postMessage({ action, ...data });
}
let voice = false,
  voiceDraft = "",
  toastTimer;
function tip(msg) {
  $("toast").textContent = msg;
  $("toast").hidden = false;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => ($("toast").hidden = true), 2600);
}
const read = (k, d) => JSON.parse(localStorage.getItem(k) || "null") ?? d;
let chats = read("chats", []),
  config = {},
  page = 0,
  busy = false,
  recording = false,
  prefix = "",
  attachment = "",
  timer,
  speaking = -1;
const blank = () => ({ id: Date.now(), items: [] });
let chat = blank();
const feed = $("feed"),
  input = $("input"),
  panel = $("panel");
const ideas = [
  [
    "heart",
    "心情树洞",
    "聊聊今天的心事",
    "#ff99b2",
    "今天心里有点乱，陪我理一理吧。",
    "先把肩膀放松一点。今天有没有一个瞬间，你很希望有人站在你这边？从那一刻讲起就好。",
  ],
  [
    "star",
    "灵感盲盒",
    "拆开一个新点子",
    "#c4f954",
    "给我一个今天就能完成的创意挑战。",
    "打开相册，挑出三张毫不相关的照片。把它们当作电影的开头、转折和结局，给这部电影起个名字。",
  ],
  [
    "plan",
    "今日计划",
    "把目标拆成小步",
    "#8acaff",
    "帮我用三个问题梳理今天的计划。",
    "① 今天只做成一件事，你希望是什么？\n② 哪个动作五分钟内就能完成？\n③ 打算几点开始？\n\n先把第二个答案写进提醒事项吧。",
  ],
  [
    "moon",
    "睡前电台",
    "听一个温柔故事",
    "#c8acff",
    "讲一个关于月亮和小岛的睡前故事。",
    "月亮下班时，总在小岛的灯塔边停一会儿。\n\n今晚，守塔的小猫递给它一杯热牛奶。“海浪数到哪儿了？”月亮问。\n\n“数到你闭上眼睛。”小猫把灯调暗了一格。于是整片海都轻了下来。",
  ],
  [
    "new",
    "文字润色",
    "让表达更自然",
    "#fbd26a",
    "帮我润色一段文字，请先问我使用场景。",
    "试试先写出你最想让对方记住的一句话，把它放到开头，再删掉“其实”“可能”“就是说”。",
  ],
  [
    "chat",
    "破冰话题",
    "告别尴尬冷场",
    "#7fdfcc",
    "给我三个有趣的破冰问题。",
    "如果能瞬间学会一门手艺，你选什么？\n最近一次笑出声是因为什么？\n如果明天放假，你想在哪儿醒来？",
  ],
  [
    "wave",
    "呼吸片刻",
    "留一分钟给自己",
    "#a5bfef",
    "带我做一次简短的放松练习。",
    "双脚踩实地面。自然吸气，慢慢数到四，再轻轻呼气数到六。按舒服的节奏重复五轮，留意脚下的支撑。",
  ],
  [
    "star",
    "周末漫游",
    "发现身边的小确幸",
    "#ffa578",
    "设计一次不用花钱的城市探险。",
    "出门后只沿着有树荫的路走，拍下一扇特别的窗、一处倒影和一种没见过的花。回家给三张照片写一张城市明信片。",
  ],
];
function cards(start, end) {
  return ideas
    .slice(start, end)
    .map(
      ([i, t, d, c], n) =>
        '<button class="card" style="--c:' +
        c +
        '" data-idea="' +
        (n + start) +
        '">' +
        icon(i) +
        "<b>" +
        t +
        "</b><small>" +
        d +
        "</small></button>",
    )
    .join("");
}
function welcome() {
  const hour = new Date().getHours();
  const hello =
    hour < 5
      ? "夜深了"
      : hour < 11
        ? "早上好"
        : hour < 14
          ? "中午好"
          : hour < 18
            ? "下午好"
            : "晚上好";
  feed.innerHTML =
    '<div id="welcome"><div class="sky">' +
    [
      [9, 55],
      [19, 20],
      [80, 11],
      [92, 49],
      [75, 81],
      [21, 85],
      [64, 4],
      [6, 34],
      [87, 72],
    ]
      .map(
        ([x, y], i) =>
          '<i style="--x:' +
          x +
          "%;--y:" +
          y +
          "%;--delay:-" +
          i * 0.4 +
          "s;font-size:" +
          (i % 3 ? 10 : 20) +
          'px">' +
          (i % 3 ? "·" : "✦") +
          "</i>",
      )
      .join("") +
    '<button id="bean"><img src="bean.svg" alt="小趴菜"></button></div><h1>' +
    hello +
    '，我是<em>小趴菜</em></h1><div class="sub">今天想聊点什么？我在听。</div><div class="row">从这里开始<button id="shuffle">' +
    icon("refresh") +
    '换一批</button></div><div class="cards">' +
    cards(page, page + 4) +
    "</div></div>";
  $("shuffle").onclick = () => {
    page = 4 - page;
    document.querySelector(".cards").innerHTML = cards(page, page + 4);
    document
      .querySelector(".cards")
      .animate(
        [{ opacity: 0, transform: "translateY(8px)" }, { opacity: 1 }],
        260,
      );
  };
  $("bean").onclick = () => {
    $("bean").animate(
      [
        { transform: "scale(1)" },
        { transform: "scale(.88,1.12) rotate(-12deg)" },
        { transform: "scale(1.12,.88)" },
        { transform: "scale(1)" },
      ],
      520,
    );
    tip(
      ["耳机戴好了，开聊吧！", "摸摸头，烦恼溜走～", "今天也要好好吃饭呀"][
        Math.floor(Math.random() * 3)
      ],
    );
  };
}
function persist() {
  if (chat.items.length)
    chats = [chat, ...chats.filter((c) => c.id !== chat.id)];
  try {
    localStorage.setItem("chats", JSON.stringify(chats));
  } catch {
    tip("本地空间不足，请清理历史会话");
  }
}
function format(s) {
  return s
    .split("```")
    .map((part, i) =>
      i % 2
        ? "<pre>" + esc(part) + "</pre>"
        : esc(part)
            .replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>")
            .replace(/^#{1,5} (.+)$/gm, "<b>$1</b>"),
    )
    .join("");
}
const digestPrompt =
  "请生成本次对话的“小趴菜晚报”。用简短中文分成「聊了什么」「已经决定」「下一步」三段。仅根据上文，不要虚构，未确认的事明确标注。";
function responseBody(item) {
  if (!item.digest)
    return '<div class="bubble">' + format(item.content) + "</div>";
  const long = item.content.length > 155 || item.content.split("\n").length > 6;
  return (
    '<article class="recap"><div class="row">小趴菜晚报 · ' +
    esc(item.digest) +
    icon("moon") +
    '</div><div class="bubble ' +
    (long ? "short" : "") +
    '">' +
    format(item.content) +
    "</div>" +
    (long ? "<button data-expand>显示更多 ↓</button>" : "") +
    "</article>"
  );
}
function render() {
  $("status").textContent = recording
    ? "正在聆听…"
    : busy
      ? "思考中…"
      : config.model
        ? "已配置 · " + config.model.slice(0, 20)
        : "离线体验";
  if (!chat.items.length) welcome();
  else {
    feed.innerHTML =
      chat.items
        .map(({ role, content, image }, n) =>
          role === "user"
            ? '<div class="message me"><div class="bubble">' +
              (image ? '<img src="' + image + '">' : "") +
              esc(content === digestPrompt ? "生成本次对话的晚报" : content) +
              "</div></div>"
            : '<div class="message"><div class="meta"><img src="bean.svg">小趴菜</div>' +
              responseBody(chat.items[n]) +
              '<div class="actions"><button aria-label="复制" data-copy="' +
              n +
              '">' +
              icon("copy") +
              '</button><button aria-label="朗读" data-speak="' +
              n +
              '">' +
              icon(speaking === n ? "stop" : "sound") +
              "</button>" +
              (n === chat.items.length - 1
                ? '<button aria-label="重试" data-retry>' +
                  icon("refresh") +
                  "</button>"
                : "") +
              "</div></div>",
        )
        .join("") +
      (busy
        ? '<div class="meta busy"><img src="bean.svg">正在想呀…</div>'
        : chat.items.at(-1).role === "user"
          ? '<button class="line" data-retry>' +
            icon("refresh") +
            "重新发送</button>"
          : "");
    const last = feed.lastElementChild;
    feed.scrollTop =
      last && last.offsetHeight > feed.clientHeight
        ? last.offsetTop - feed.offsetTop - 10
        : feed.scrollHeight;
  }
  resize();
}
function resize() {
  input.style.height = "auto";
  input.style.height = input.scrollHeight + "px";
  $("send").innerHTML = icon(
    busy || recording
      ? "stop"
      : input.value.trim() || attachment
        ? "send"
        : "wave",
  );
  $("mic").hidden = busy || recording;
  input.placeholder = recording ? "正在听，点方块结束…" : "和小趴菜说点什么…";
}
input.oninput = resize;
function stopMic() {
  if (recording) {
    native("stopMic");
    recording = false;
    render();
  }
}
function stopVoice() {
  native("speak", { text: "" });
  speaking = -1;
}
function cancel() {
  busy = false;
  native("cancel");
  clearTimeout(timer);
  render();
}
function reply() {
  stopVoice();
  busy = true;
  render();
  if (!config.model) {
    const q = chat.items.at(-1).content;
    const answer =
      q === digestPrompt
        ? "本地回顾 · 最近的话题\n\n" +
          chat.items
            .slice(0, -1)
            .filter((m) => m.role === "user" && m.content !== digestPrompt)
            .slice(-5)
            .map((m) => "• " + m.content.slice(0, 80))
            .join("\n") +
          "\n\n离线模式仅列出原文摘录，配置模型后可整理决定和下一步。"
        : ideas.find((a) => a[4] === q)?.[5] ||
          (/你好|嗨|hello/i.test(q)
            ? "你好呀！我是小趴菜。点开「灵感」可以试试我的离线小故事和放松练习。"
            : "我现在是离线模式，只能展示预设内容。点下方「设置」接入模型，就可以自由聊天了。");
    timer = setTimeout(() => receive("answer", answer), 560);
    return;
  }
  let messages = chat.items.slice(-16).map(({ role, content, image }) => ({
    role,
    content: image
      ? [
          { type: "text", text: content },
          { type: "image_url", image_url: { url: image } },
        ]
      : content,
  }));
  messages.unshift({
    role: "system",
    content:
      localStorage.persona ||
      "你是小趴菜，一位温暖、机智又务实的中文助手。用自然简洁的语言回应用户。",
  });
  native("chat", { messages, stream: localStorage.stream !== "0" });
}
function send(text) {
  if (busy) return cancel();
  if (recording) return stopMic();
  if (!text && !attachment) return openVoice();
  if (attachment && !config.model) return settings();
  chat.items.push({
    role: "user",
    content: text || "请描述这张图片",
    image: attachment,
  });
  input.value = "";
  removePhoto();
  persist();
  reply();
}
$("send").onclick = () => send(input.value.trim());
input.onkeydown = (e) => {
  if (e.key === "Enter" && !e.isComposing && !e.shiftKey) {
    e.preventDefault();
    if (!busy && !recording && input.value.trim()) send(input.value.trim());
  }
};
function mic() {
  if (busy) return;
  if (!bridge) return tip("语音功能请在 iPhone 内使用");
  stopVoice();
  prefix = input.value;
  recording = true;
  native("mic");
  render();
}
$("mic").onclick = mic;
function removePhoto() {
  attachment = "";
  $("preview").hidden = true;
  $("preview").innerHTML = "";
  resize();
}
$("plus").onclick = () => {
  if (!config.model) {
    settings();
    return tip("图片需要支持视觉的模型");
  }
  $("photo").click();
};
$("photo").onchange = async (e) => {
  const f = e.target.files[0];
  if (!f) return;
  const img = new Image(),
    url = URL.createObjectURL(f);
  try {
    img.src = url;
    await img.decode();
    const scale = Math.min(1, 960 / Math.max(img.width, img.height)),
      c = document.createElement("canvas");
    c.width = img.width * scale;
    c.height = img.height * scale;
    c.getContext("2d").drawImage(img, 0, 0, c.width, c.height);
    attachment = c.toDataURL("image/jpeg", 0.72);
    $("preview").innerHTML =
      '<img src="' +
      attachment +
      '"><button id="remove">' +
      icon("x") +
      "</button>";
    $("preview").hidden = false;
    $("remove").onclick = removePhoto;
    resize();
  } catch {
    tip("无法读取图片");
  } finally {
    URL.revokeObjectURL(url);
    e.target.value = "";
  }
};
function closePanel() {
  panel.hidden = $("shade").hidden = true;
  panel.innerHTML = "";
}
function sheet(title, html, drawer = false) {
  stopMic();
  input.blur();
  panel.className = drawer ? "drawer" : "";
  panel.innerHTML =
    '<div class="title">' +
    title +
    '<button id="close">' +
    icon("x") +
    "</button></div>" +
    html;
  panel.hidden = $("shade").hidden = false;
  panel.scrollTop = 0;
  $("close").onclick = closePanel;
}
$("shade").onclick = closePanel;
function openChat(c) {
  stopMic();
  stopVoice();
  if (busy) cancel();
  chat = c;
  input.value = "";
  removePhoto();
  closePanel();
  render();
}
$("fresh").onclick = () => openChat(blank());
$("home").onclick = () => {
  closePanel();
  feed.scrollTop = feed.scrollHeight;
};
$("kit").onclick = () =>
  sheet(
    "灵感口袋",
    '<button id="digest" class="digest"><span class="row">小趴菜晚报' +
      icon("moon") +
      "</span><small>" +
      (config.model
        ? "整理本对话最近 15 条消息，含图片 · 点击发送"
        : "摘录本对话的最近话题 · 本地生成") +
      '</small></button><div class="cards">' +
      cards(0, 8) +
      "</div><p>轻点卡片，直接发送话题。</p>",
  );
function historyPanel() {
  sheet(
    "我的对话",
    '<button class="primary" id="create">' +
      icon("new") +
      '新对话</button><p></p><input placeholder="搜索聊天内容" id="query"><div id="results"></div><button class="line" id="config">' +
      icon("settings") +
      "设置</button>",
    true,
  );
  $("create").onclick = $("fresh").onclick;
  $("config").onclick = settings;
  function filter() {
    const list = chats.filter((c) =>
      c.items.some((m) =>
        m.content.toLowerCase().includes($("query").value.toLowerCase()),
      ),
    );
    $("results").innerHTML =
      [true, false]
        .map((pin) => {
          const group = list.filter((c) => !!c.pin === pin);
          return group.length
            ? "<p>" +
                (pin ? "置顶" : "最近聊天") +
                "</p>" +
                group
                  .map(
                    (c) =>
                      '<div class="row"><button style="width:72%" class="line" data-open="' +
                      c.id +
                      '">' +
                      icon("chat") +
                      "<span>" +
                      esc(c.items[0].content) +
                      '</span></button><button aria-label="置顶" style="color:' +
                      (pin ? "var(--a)" : "") +
                      '" data-pin="' +
                      c.id +
                      '">' +
                      icon("pin") +
                      '</button><button aria-label="删除" data-del="' +
                      c.id +
                      '">' +
                      icon("trash") +
                      "</button></div>",
                  )
                  .join("")
            : "";
        })
        .join("") || "<p>没有找到对话</p>";
  }
  $("query").oninput = filter;
  filter();
}
$("menu").onclick = historyPanel;
function confirmAction(title, fn) {
  sheet(
    title,
    '<p>此操作无法撤销。</p><button class="primary" id="yes">确认删除</button>',
  );
  $("yes").onclick = () => {
    closePanel();
    fn();
  };
}
function settings() {
  if (busy) return tip("请先等回复完成或停止生成");
  sheet(
    "设置",
    '<p id="state"></p><label>接口地址 · 支持 OpenAI Chat Completions</label><input id="url" type="url" autocapitalize="off" spellcheck="false"><label>模型名称</label><input id="model" autocapitalize="off" spellcheck="false"><label>API Key · 保存在系统钥匙串</label><input type="password" autocomplete="off" id="key" placeholder="填写密钥以保存连接"><p>发送时，最近 16 条消息（含图片）会交给所填服务商。请只使用可信地址，费用由服务商收取。建议切换服务后新建对话。</p><button id="save" class="primary">保存连接</button>' +
      (config.model
        ? '<button class="line danger" id="disconnect">移除密钥，回到离线体验</button>'
        : "") +
      '<label>自定义小趴菜</label><textarea id="persona" rows="3" placeholder="例如：多用短句，叫我小菜"></textarea><button class="line" id="personal">保存个性设定</button><button class="line" id="stream"></button><button class="line" id="auto"></button><button class="line danger" id="wipe">清空本机聊天记录</button><p>小趴菜 1.0 · 独立客户端</p>',
  );
  $("state").textContent = config.model
    ? "当前模型 · " + config.model
    : "离线体验 · 使用预设回复";
  $("url").value = config.url || "https://api.openai.com/v1/chat/completions";
  $("model").value = config.model || "gpt-4o-mini";
  $("persona").value = localStorage.persona || "";
  $("personal").onclick = () => {
    localStorage.persona = $("persona").value.trim();
    tip("已保存，模型对话时生效");
  };
  const stream = () =>
    ($("stream").textContent =
      "流式输出　" + (localStorage.stream === "0" ? "关闭" : "开启"));
  stream();
  $("stream").onclick = () => {
    localStorage.stream = localStorage.stream === "0" ? "1" : "0";
    stream();
  };
  const auto = () =>
    ($("auto").textContent =
      "自动朗读回复　" + (localStorage.auto === "1" ? "开启" : "关闭"));
  auto();
  $("auto").onclick = () => {
    localStorage.auto = localStorage.auto === "1" ? "0" : "1";
    auto();
  };
  $("save").onclick = () => {
    let url = $("url").value.trim().replace(/\/+$/, ""),
      model = $("model").value.trim(),
      key = $("key").value.trim();
    if (/\/v1$/.test(url)) url += "/chat/completions";
    try {
      const u = new URL(url);
      if (
        u.protocol !== "https:" ||
        u.username ||
        u.password ||
        u.search ||
        u.hash
      )
        throw 0;
    } catch {
      return tip("请填写完整 HTTPS 地址，不含查询参数");
    }
    if (!model || !key || /\s/.test(key)) return tip("请填写模型和有效密钥");
    if (!bridge) return tip("请在 iPhone 中保存");
    native("save", { url, model, key });
    $("key").value = "";
  };
  if ($("disconnect"))
    $("disconnect").onclick = () =>
      confirmAction("移除密钥？", () => {
        native("clear");
        openChat(blank());
      });
  $("wipe").onclick = () =>
    confirmAction("清空所有对话？", () => {
      chats = [];
      localStorage.removeItem("chats");
      openChat(blank());
    });
}
$("prefs").onclick = settings;
function speak(n) {
  const off = speaking === n;
  stopMic();
  stopVoice();
  if (!off) {
    speaking = n;
    native("speak", { text: chat.items[n].content });
  }
  document
    .querySelectorAll("[data-speak]")
    .forEach(
      (b) =>
        (b.innerHTML = icon(+b.dataset.speak === speaking ? "stop" : "sound")),
    );
}
document.addEventListener("click", (e) => {
  const b = e.target.closest("button");
  if (!b) return;
  native("tap");
  const d = b.dataset;
  if (d.expand !== undefined) {
    const short = b.previousElementSibling.classList.toggle("short");
    b.textContent = short ? "显示更多 ↓" : "收起 ↑";
  }
  if (b.id === "digest") {
    if (busy || recording || attachment || input.value.trim())
      return tip("请先完成本次输入或回复");
    if (!chat.items.length) return tip("先聊几句，再来生成晚报吧");
    closePanel();
    send(digestPrompt);
  }
  if (d.idea !== undefined) {
    if (attachment || input.value.trim()) return tip("请先发送或清空输入框");
    if (busy) return tip("请等本次回复完成");
    closePanel();
    stopMic();
    send(ideas[d.idea][4]);
  }
  if (d.open) openChat(chats.find((c) => c.id === +d.open));
  if (d.pin) {
    let c = chats.find((c) => c.id === +d.pin);
    c.pin = !c.pin;
    persist();
    historyPanel();
  }
  if (d.del)
    confirmAction("删除这段对话？", () => {
      chats = chats.filter((c) => c.id !== +d.del);
      if (chat.id === +d.del) openChat(blank());
      persist();
      historyPanel();
    });
  if (d.copy) {
    native("copy", { text: chat.items[d.copy].content });
    tip("已复制");
  }
  if (d.speak !== undefined && !busy && !recording) speak(+d.speak);
  if (d.retry !== undefined && !busy && !recording) {
    if (chat.items.at(-1).role === "assistant") chat.items.pop();
    reply();
  }
});
window.receive = (kind, value) => {
  if (voice) voiceEvent(kind, value);
  switch (kind) {
    case "config":
      config = value;
      render();
      break;
    case "saved":
      if (value) {
        closePanel();
        native("load");
        tip("已保存连接");
      } else tip("钥匙串写入失败，请检查自签权限");
      break;
    case "spoken":
      speaking = -1;
      document
        .querySelectorAll("[data-speak]")
        .forEach((b) => (b.innerHTML = icon("sound")));
      break;
    case "delta": {
      if (!busy) return;
      const follow =
        feed.scrollHeight - feed.scrollTop - feed.clientHeight < 90;
      if (!$("live"))
        feed.querySelector(".busy").outerHTML =
          '<div class="meta"><img src="bean.svg">小趴菜</div><div id="live"></div>';
      $("live").append(value);
      if (follow) feed.scrollTop = feed.scrollHeight;
      break;
    }
    case "answer":
      if (!busy) return;
      busy = false;
      chat.items.push({
        role: "assistant",
        content: value,
        digest:
          chat.items.at(-1).content === digestPrompt
            ? new Date().toLocaleDateString("zh-CN", {
                month: "long",
                day: "numeric",
              })
            : null,
      });
      persist();
      render();
      if (voice || localStorage.auto === "1") speak(chat.items.length - 1);
      break;
    case "error":
      busy = false;
      render();
      tip(value);
      break;
    case "dictation":
      if (recording && !voice) {
        input.value = prefix + value;
        resize();
      }
      break;
    case "micError":
      tip(value);
    case "micEnd":
      recording = false;
      render();
      break;
  }
};
document.addEventListener("visibilitychange", () => {
  if (document.hidden) {
    if (voice) leaveVoice();
    else stopMic();
  }
});
function fit() {
  const v = visualViewport;
  $("app").style.height = v.height + "px";
  $("app").style.top = v.offsetTop + "px";
  document.querySelector("nav").hidden = v.height < innerHeight * 0.78;
  if (!panel.hidden && panel.contains(document.activeElement))
    document.activeElement.scrollIntoView({ block: "nearest" });
  else if (document.activeElement === input) feed.scrollTop = feed.scrollHeight;
}
visualViewport.onresize = visualViewport.onscroll = fit;
fit();
render();
native("load");

$("brand").insertAdjacentHTML("beforeend", icon("headset"));
$("brand").onclick = openVoice;
$("bars").innerHTML = Array.from(
  { length: 15 },
  (_, i) => '<i style="--d:-' + ((i * 7) % 11) / 10 + 's"></i>',
).join("");
function voiceUI(state, text, button, active = false) {
  $("dial").classList.toggle("on", active);
  $("voiceState").textContent = state;
  $("transcript").textContent = text;
  $("talk").innerHTML = icon(button);
}
function openVoice() {
  if (busy || recording) return tip("请先结束当前输入或回复");
  if (input.value.trim() || attachment) return tip("请先发送或清空输入框");
  if (!config.model) {
    settings();
    return tip("语音对话需要先配置模型");
  }
  input.blur();
  stopVoice();
  voice = true;
  voiceDraft = "";
  $("dial").hidden = false;
  voiceUI("点麦克风说话，再点箭头发送", "我在听，想聊什么？", "mic");
}
function resetVoice() {
  if (busy) cancel();
  stopMic();
  stopVoice();
  voiceDraft = "";
  voiceUI("点麦克风说话，再点箭头发送", "准备好了", "mic");
}
function leaveVoice() {
  resetVoice();
  voice = false;
  $("dial").hidden = true;
  render();
}
$("hang").onclick = leaveVoice;
$("discard").onclick = resetVoice;
$("talk").onclick = () => {
  if (busy || speaking >= 0) return resetVoice();
  if (recording || voiceDraft) {
    stopMic();
    if (!voiceDraft.trim()) return resetVoice();
    const q = voiceDraft;
    voiceDraft = "";
    voiceUI("小趴菜正在想…", q, "stop", true);
    send(q);
  } else {
    mic();
    voiceUI("识别后点箭头发送", "请说话…", "send", true);
  }
};
function voiceEvent(kind, value) {
  if (kind === "dictation" && recording) {
    voiceDraft = value;
    $("transcript").textContent = value;
    $("transcript").scrollTop = $("transcript").scrollHeight;
  }
  if (kind === "micEnd" || kind === "micError")
    voiceUI(
      voiceDraft ? "点箭头发送，左侧重录" : "点麦克风重新开始",
      voiceDraft || "没有听清，再试一次吧",
      voiceDraft ? "send" : "mic",
    );
  if (kind === "answer" && busy)
    voiceUI("正在朗读 · 轻点停止", value, "stop", true);
  if (kind === "spoken" || kind === "error")
    voiceUI(
      "点麦克风继续",
      kind === "error" ? value : $("transcript").textContent,
      "mic",
    );
}

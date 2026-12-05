"""Generate the README images (architecture + before/after). Run on Windows with Pillow."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).parent
REG = "C:/Windows/Fonts/msyh.ttc"
BOLD = "C:/Windows/Fonts/msyhbd.ttc"


def f(size, bold=False):
    return ImageFont.truetype(BOLD if bold else REG, size)


def box(d, xy, fill, outline, r=16, w=2):
    d.rounded_rectangle(xy, radius=r, fill=fill, outline=outline, width=w)


def center(d, xy, text, font, fill="#0f172a", spacing=8):
    x0, y0, x1, y1 = xy
    tw = d.multiline_textbbox((0, 0), text, font=font, spacing=spacing)
    w = tw[2] - tw[0]
    h = tw[3] - tw[1]
    d.multiline_text(((x0 + x1 - w) / 2, (y0 + y1 - h) / 2), text, font=font, fill=fill, spacing=spacing)


def arrow(d, p0, p1, color="#475569", width=3, head=12):
    d.line([p0, p1], fill=color, width=width)
    import math

    ang = math.atan2(p1[1] - p0[1], p1[0] - p0[0])
    a1 = ang + math.pi * 0.82
    a2 = ang - math.pi * 0.82
    d.polygon(
        [p1,
         (p1[0] + head * math.cos(a1), p1[1] + head * math.sin(a1)),
         (p1[0] + head * math.cos(a2), p1[1] + head * math.sin(a2))],
        fill=color,
    )


def architecture():
    im = Image.new("RGB", (1600, 940), "#ffffff")
    d = ImageDraw.Draw(im)
    d.text((60, 36), "agent-s-vm 架构：agent 操作虚拟屏幕，不碰真实桌面", font=f(40, True), fill="#0f172a")

    # Windows desktop
    box(d, (60, 130, 1540, 250), "#f8fafc", "#cbd5e1")
    d.text((90, 150), "Windows 真实桌面 · 你的鼠标键盘", font=f(30, True), fill="#0f172a")
    d.text((90, 196), "agent 不在这里运行。所有点击、输入都落在下面的虚拟屏幕里， Windows 输入队列不受影响。",
           font=f(22), fill="#475569")

    # WSL container
    box(d, (60, 290, 1180, 830), "#eff6ff", "#93c5fd", r=20, w=3)
    d.text((90, 310), "WSL2 · Ubuntu（隔离层）", font=f(26, True), fill="#1d4ed8")

    # Xvfb
    box(d, (100, 370, 860, 780), "#ffffff", "#3b82f6", r=14, w=3)
    d.text((126, 388), "Xvfb :97 · 1920x1080 无头 X 屏幕", font=f(24, True), fill="#1d4ed8")
    # mini screen
    d.rounded_rectangle((130, 440, 830, 740), radius=10, fill="#0b1220")
    # xterm window
    d.rectangle((160, 480, 560, 700), fill="#ffffff")
    d.rectangle((160, 480, 560, 508), fill="#e2e8f0")
    d.text((176, 484), "xterm", font=f(16), fill="#334155")
    d.text((176, 524), "root@vm:~# hello from Agent-S", font=f(17), fill="#0f172a")
    d.text((176, 556), "█", font=f(17), fill="#0f172a")
    d.text((610, 620), "虚拟鼠标 / 键盘\n事件只到这里", font=f(20), fill="#e2e8f0", spacing=6)

    # Agent box
    box(d, (890, 430, 1150, 690), "#ecfdf5", "#10b981", r=14, w=3)
    d.text((910, 448), "Agent-S S3", font=f(24, True), fill="#047857")
    center(d, (890, 480, 1150, 660), "看截图\n↓\n规划下一步\n↓\n生成动作代码", f(21), fill="#065f46")

    # arrows between agent and screen
    arrow(d, (890, 530), (852, 530), "#10b981")
    d.text((866, 500), "截图", font=f(18), fill="#047857")
    arrow(d, (852, 635), (890, 635), "#10b981")
    d.text((862, 650), "键鼠", font=f(18), fill="#047857")

    # API box
    box(d, (1250, 430, 1540, 690), "#fff7ed", "#f97316", r=14, w=3)
    d.text((1272, 448), "模型 API", font=f(24, True), fill="#c2410c")
    d.multiline_text((1272, 492), "百炼 DashScope\n\n主模型\nqwen3.5-omni-plus\n\n定位模型\nqwen3-vl-plus", font=f(19), fill="#9a3412", spacing=2)
    arrow(d, (1150, 560), (1250, 560), "#f97316")
    d.text((1172, 528), "HTTPS", font=f(18), fill="#c2410c")
    d.text((1186, 576), "出网", font=f(16), fill="#c2410c")

    d.text((60, 860), "脚本结束 = 虚拟电脑关机；真实桌面不残留输入，也不残留进程。", font=f(22), fill="#475569")
    im.save(HERE / "architecture.png")


def before_after():
    before = Image.open(HERE / "screen_before.png").convert("RGB").crop((60, 60, 790, 600))
    after = Image.open(HERE / "screen_after.png").convert("RGB").crop((60, 60, 790, 600))
    W, H = 1560, 720
    im = Image.new("RGB", (W, H), "#ffffff")
    d = ImageDraw.Draw(im)
    d.text((40, 22), "运行前 / 运行后（agent 在虚拟桌面里输入）", font=f(32, True), fill="#0f172a")
    im.paste(before, (40, 120))
    im.paste(after, (790, 120))
    d.rounded_rectangle((40, 120, 770, 660), radius=6, outline="#cbd5e1", width=2)
    d.rounded_rectangle((790, 120, 1520, 660), radius=6, outline="#10b981", width=3)
    d.text((40, 82), "运行前", font=f(24, True), fill="#475569")
    d.text((790, 82), "运行后", font=f(24, True), fill="#047857")
    d.text((40, 672), "Windows 鼠标坐标：运行前 (1009, 1051) → 运行后 (1009, 1051)，没动。", font=f(20), fill="#475569")
    im.save(HERE / "before-after.png")


if __name__ == "__main__":
    architecture()
    before_after()
    print("wrote architecture.png, before-after.png")
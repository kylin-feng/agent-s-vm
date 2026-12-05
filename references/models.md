# 模型与坐标

## 两个模型各干什么

Agent-S S3 是「规划 + 定位」两段式：

| 角色 | 干什么 | 要求 |
|---|---|---|
| 主模型（`--model`） | 看截图、反思、生成下一步的 Python 动作代码 | 必须支持图像输入，且能稳定输出代码 |
| 定位模型（`--ground-model`） | 把「登录按钮」这种描述变成 (x, y) | 必须支持图像输入，输出里要带数字坐标 |

主模型决定「做什么」，定位模型决定「点哪里」。任何一个换弱了，任务都会看起来「在动但做不成」。

## 默认组合

- 主模型：`qwen3.5-omni-plus`
- 定位模型：`qwen3-vl-plus`
- 端点：`https://dashscope.aliyuncs.com/compatible-mode/v1`
- key：`/root/.dashscope_key`，脚本导出为 `QWEN_API_KEY` 和 `OPENAI_API_KEY`

实测对比（同一台机器、同一个虚拟桌面）：

| 组合 | 结果 |
|---|---|
| 主 qwen3.8-max / 定位 qwen3-vl-plus | 能跑，规划更啰嗦，任务栏识别偶有幻觉 |
| 主 qwen3.5-omni-plus / 定位 qwen3-vl-plus | 最简单任务 2 步完成，推荐 |
| 主 qwen3-vl-plus / 定位 qwen3-vl-plus | 会跑，但指令遵循较弱，容易重复动作 |

## 换提供方

CLI 的 `--provider` 直接对应 Agent-S 的 engine_type：

| engine_type | 读的环境变量 | 备注 |
|---|---|---|
| `qwen` | `QWEN_API_KEY` | 默认值指向 DashScope 兼容端点 |
| `openai` | `OPENAI_API_KEY` | 需要用 `--model-url` 指向兼容端点 |
| `vllm` | `VLLM_ENDPOINT_URL` | 本地/自建，可跑 UI-TARS |
| `open_router` | `OPENROUTER_API_KEY` | 需要 OpenRouter key |
| `deepseek` | `DEEPSEEK_API_KEY` | 文本模型，不能看截图，别用于 GUI 任务 |
| `ollama` | 无（`base_url` 必填） | 本地模型，需支持 tool calling |

换端点时把主模型和定位模型都换掉，并保证两者都能看图。

## 坐标约定

定位模型返回的是「它看到的那张图」的像素坐标。`run.sh` 把 `grounding_width/height` 设成虚拟屏幕分辨率（默认 1920x1080），Agent-S 再按比例映射到屏幕坐标。

- 通用 VLM（qwen3-vl-plus 等）：`--size` 多少，grounding 就传多少。默认脚本就是这么做的。
- UI-TARS-1.5-7B：模型内部归一化到 1920x1080，传 1920/1080。
- UI-TARS-72B：传 1000/1000。

坐标偏得厉害时，先确认这两组数字和模型匹配。

## 成本

每一步通常 2–4 次视觉调用（worker + reflection + 定位）。CLI 上限 15 步。简单任务 2–5 步，单次成本很低；长任务会线性增长，用 `--timeout` 兜底。

## 温度

DashScope 的兼容端点拒绝 `temperature: null`。脚本固定传 `--model_temperature 0.0`。如果你换成 OpenAI 推理模型（o 系列/GPT-6 之类），Agent-S 的 `accepts_temperature()` 会自动跳过这个参数。
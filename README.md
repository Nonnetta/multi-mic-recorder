# Multi-Mic Recorder——多路麦克风录音工具

> 一款纯前端、零依赖的浏览器工具，支持同时录制多个 USB 麦克风，并分别导出为独立的 WAV 文件。

---

## ✨ 核心功能

| 功能 | 说明 |
|---|---|
| **多路同时录音** | 同时录制任意多个已连接的麦克风（USB 麦克风、专业声卡输入等） |
| **实时音量表** | 每个麦克风卡片显示实时音量条，便于确认设备正常工作 |
| **独立 WAV 导出** | 每个麦克风录制完成后可单独下载对应的 WAV 文件 |
| **设备过滤屏蔽** | 通过 `blocked-mics.txt` 按关键词屏蔽不需要的麦克风 |
| **设备别名映射** | 通过 `mic-name-map.txt` 将混乱的设备标识映射为友好的自定义名称 |
| **自定义文件名模板** | 支持自定义字段、设备名称、日期等占位符 |
| **零部署启动** | 附带 PowerShell HTTP 服务器脚本，双击 `.cmd` 即可运行 |

---

## 🚀 快速开始

### 环境要求

- **操作系统**: Windows（脚本基于 PowerShell）
- **浏览器**: Chrome / Edge / Firefox（推荐 Chrome，需授予麦克风权限）
- **硬件**: 至少一个外接麦克风

### 运行步骤

1. **解压或克隆** 本项目到本地文件夹
2. **双击** `start-multi-mic-recorder.cmd`
3. 脚本会自动扫描 **8765-8799** 端口的可用端口，启动 HTTP 服务器
4. 浏览器自动打开 `http://localhost:<端口>/multi-mic-recorder.html`
5. 浏览器会弹出**麦克风权限请求**，点击「允许」
6. 选择要录制的麦克风 → 点击「开始录音」→ 点击「停止录音」→ 点击「下载 WAV」

> ⚠️ **重要**: 必须通过 `localhost` 访问，否则浏览器安全策略会拒绝麦克风授权。不支持 `127.0.0.1`。

### 启动脚本备选

| 文件 | 方式 |
|---|---|
| `start-multi-mic-recorder.cmd` | 双击运行（推荐） |
| `start-multi-mic-recorder.ps1` | 右键「使用 PowerShell 运行」，或在终端中执行 |

---

## 📁 项目文件结构

```
├── multi-mic-recorder.html      ← 核心应用（HTML / CSS / JavaScript，全部在一个文件）
├── start-multi-mic-recorder.cmd ← Windows 入口脚本（双击启动）
├── start-multi-mic-recorder.ps1 ← PowerShell HTTP 服务器
├── blocked-mics.txt             ← 麦克风屏蔽规则
├── mic-name-map.txt             ← 设备别名映射配置
├── filename-settings.txt        ← 文件名模板配置
└── README.md                    ← 本文件
```

---

## ⚙️ 配置文件说明

### 1. `blocked-mics.txt` — 屏蔽不需要的设备

按关键词屏蔽麦克风，匹配到关键词的设备不会出现在录制列表中。

```
# 按关键词屏蔽，大小写不敏感
Voicemeeter
tranScreen
```

**匹配范围**: 设备标签（label）、设备 ID（deviceId）、分组 ID（groupId）包含关键词即屏蔽。

**默认屏蔽**: `default` 和 `communications` 这两个浏览器虚拟设备始终被过滤。

---

### 2. `mic-name-map.txt` — 设备别名映射

将混乱的硬件标识映射为易懂的名称，在录制界面显示别名。

```
# 格式: 关键词=别名
EDIFIER=耳机
Speaker 800=维度科技
AIMIC-M12=05思必驰
M702=06维海
```

**匹配规则**:
- 大小写不敏感
- 匹配到第一个规则即停止
- 匹配范围: 设备标签、deviceId、groupId 三者之一包含关键词即生效

---

### 3. `filename-settings.txt` — 文件名模板

自定义下载 WAV 文件时的命名规则。

```
customField=L1
filenameTemplate=<自定义字段>_<映射设备识别名>_<YYYYMMDD>
```

**可用占位符**:

| 占位符 | 含义 | 示例 |
|---|---|---|
| `<自定义字段>` | 配置文件中的 `customField` 值 | `L1` |
| `<映射设备识别名>` | `mic-name-map.txt` 中映射的别名 | `耳机` |
| `<YYYYMMDD>` | 录音日期 | `20250617` |

**示例输出**: `L1_耳机_20250617.wav`

> 文件名模板可通过网页界面中的「文件名设置」面板直接编辑并保存。

---

## 🧠 技术原理

- **纯前端实现**: 全部代码运行在浏览器中，无需后端服务
- **Web Audio API**: 通过 `AudioContext` + `ScriptProcessorNode` 处理音频流
- **MediaDevices API**: 通过 `navigator.mediaDevices.enumerateDevices()` 发现设备
- **WAV 编码**: 纯 JavaScript 实现 16-bit PCM WAV 编码，各通道分别保存
- **实时音量可视化**: 通过 `AnalyserNode` 每 90ms 计算 RMS 值并渲染
- **HTTP 服务器**: PowerShell `.NET TcpListener` 实现的极简静态文件服务，仅做文件托管和配置保存

### 数据流

```
麦克风 1 ─┐
           ├── AudioContext ── ScriptProcessorNode ── Float32Array 缓存 ── WAV 编码 ── 下载
麦克风 2 ─┘
```

> ⚠️ 录音数据以 `Float32Array` 分块缓存于内存中，停止录音后一次性编码为 WAV。**长时间录音（超过 30 分钟）可能产生较大的内存占用**。

---

## 🔧 常见问题

### Q: 浏览器没有弹出麦克风权限？
请确保通过 `localhost` 访问，而不是 `127.0.0.1` 或局域网 IP。浏览器要求页面通过 HTTPS 或 localhost 才能使用麦克风。

### Q: 某些麦克风没有显示在列表中？
检查 `blocked-mics.txt` 是否包含相关关键词。也可在浏览器控制台中查看 `navigator.mediaDevices.enumerateDevices()` 的输出。

### Q: 录音时出现噪音或杂音？
请检查麦克风硬件连接，或在系统中将不使用的麦克风设为禁用。部分 USB 麦克风可能受电磁干扰。

### Q: 端口被占用？
启动脚本会自动扫描 8765-8799 端口，找到可用端口后启动。如果所有端口都被占用，请关闭占用端口的程序后重试。

---

## 📜 许可证

本项目供个人及学习使用。如需商用，请自行评估合规性。

---

*Made with ❤️ for multi-microphone recording*

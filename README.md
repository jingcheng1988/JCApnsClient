# JC APNs Client

macOS 原生 APNs 推送调试工具，专为 iOS / macOS 开发者设计。

支持 **证书（.p12）** 和 **JWT（.p8）** 两种认证方式，覆盖普通推送与 Live Activity 两种模式。

<img width="1727" height="994" alt="截屏2026-06-18 11 31 06" src="https://github.com/user-attachments/assets/89d77c5c-2ac0-415c-99ed-59a42bd86c4f" />

---

## 功能特性

- **双认证模式** — 证书 (P12) / JWT (P8) 一键切换
- **Live Activity** — 支持 start / update / end 事件推送
- **JSON 语法高亮** — 内置 Payload 编辑器，实时高亮 key / string / number
- **推送模板** — 6 种标准模板 + 3 种 Live Activity 模板，一键填充
- **预设管理** — 保存常用配置，快速切换不同项目
- **推送记录** — 完整展示请求/响应详情，支持搜索与复制
- **证书智能联动** — 自动识别 Dev / Prod / Universal 证书类型，联动 Environment 选项

---

## 系统要求

- macOS 14.0 (Sonoma) 或更高版本
- Apple Silicon / Intel 均支持

---

## 安装

### 方式一：下载安装包（推荐）

前往 [Releases](https://github.com/jingcheng1988/JCApnsClient/releases) 下载最新 `.pkg` 安装包，双击安装即可。

### 方式二：从源码构建

```bash
git clone git@github.com:jingcheng1988/JCApnsClient.git
cd JCApnsClient
bash build.sh
```

构建完成后会自动打开应用。Release 构建：

```bash
bash build.sh --release
```

---

## 使用说明

### 证书模式（P12）

1. 选择「证书认证」
2. 点击「选择证书」，从 Keychain 中选取 APNs 推送证书
3. 填入 Device Token 和 Topic（Bundle ID）
4. 编辑 Payload，点击发送（⌘↩）

### JWT 模式（P8）

1. 选择「JWT 认证」
2. 填入 Key ID、Team ID、`.p8` 私钥文件路径
3. 填入 Device Token 和 Topic
4. 编辑 Payload，点击发送（⌘↩）

### Live Activity

1. 切换至「Live Activity」模式
2. 选择事件类型（Start / Update / End）
3. Topic 会自动追加 `.push-type.liveactivity` 后缀
4. 使用内置模板或自定义 Payload

---

## 分发说明

如果直接分发 `.app` 给他人，对方通过网络接收后 macOS 会标记隔离属性，首次打开前需执行：

```bash
xattr -cr /path/to/JC\ APNs\ Client.app
```

推荐使用 `.pkg` 安装包分发，安装后无需额外操作。

---

## 项目结构

```
JCApnsClient/
├── Package.swift              ← SPM 构建配置
├── build.sh                   ← 打包脚本（.app + .pkg）
├── Sources/JCApnsClient/
│   ├── JCApnsClientApp.swift  ← 应用入口
│   ├── Models/                ← 数据模型
│   ├── Services/              ← 推送、证书、JWT、存储
│   ├── ViewModels/            ← 业务逻辑
│   └── Views/                 ← SwiftUI 视图
└── Tests/JCApnsClientTests/   ← 单元测试
```

## 架构

```
Views ──→ PushViewModel ──→ APNSPusher ──→ APNs HTTP/2 API
           │                │
           │                ├── SessionDelegate (证书 TLS)
           │                └── JWTProvider (ES256 签名)
           │
           ├── CertificateManager (Keychain)
           ├── UserSettings (UserDefaults)
           └── PresetStore (JSON 持久化)
```

---

## License

MIT

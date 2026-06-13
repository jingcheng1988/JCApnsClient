# JCApnsClient 项目文档

macOS 14+ 的 APNs 推送调试工具，支持证书（.p12）和 JWT（.p8）两种认证方式，以及普通推送和 Live Activity 两种模式。

---

## 项目结构说明

本项目使用 **Swift Package Manager（SPM）** 构建，与标准 Xcode 项目结构有所不同：

### 本项目（SPM 结构）
```
JCApnsClient/
├── Package.swift                  ← 构建配置，等同于 .xcodeproj
├── build.sh                       ← 打包脚本，输出 build/JCApnsClient.app
├── build/
│   └── JCApnsClient.app           ← 打包产物（含 Bundle ID，不提交 git）
├── Sources/
│   └── JCApnsClient/              ← SPM 强制要求 Sources/<TargetName>/ 层级
│       ├── JCApnsClientApp.swift
│       ├── Models/
│       ├── Services/
│       ├── ViewModels/
│       └── Views/
└── Tests/
    └── JCApnsClientTests/
```

### 标准 Xcode 创建的 SwiftUI 项目结构
```
JCApnsClient/
├── JCApnsClient.xcodeproj/        ← Xcode 项目文件
├── JCApnsClient/                  ← 源码直接在这一层，无 Sources/ 层级
│   ├── JCApnsClientApp.swift
│   ├── Views/
│   ├── Models/
│   └── ...
└── JCApnsClientTests/
```

> SPM 强制要求 `Sources/<TargetName>/` 这层结构，所以才有 `Sources/JCApnsClient/` 这一层，两者都是标准结构，只是构建系统不同。

**上传 git 使用根目录 `JCApnsClient/`，不要使用 `Sources/JCApnsClient/`。**

---

## 架构概览

```
Views ──→ PushViewModel ──→ APNSPusher ──→ APNs HTTP/2 API
           │                │
           │                ├── SessionDelegate (证书 TLS 握手)
           │                └── JWTProvider (JWT 签名)
           │
           ├── CertificateManager (Keychain 证书读取)
           ├── UserSettings (UserDefaults 持久化)
           └── PresetStore (预设 JSON 持久化)
```

---

## 文件说明

### 入口
| 文件 | 说明 |
|------|------|
| `JCApnsClientApp.swift` | `@main` App，单窗口，默认尺寸 800×600，最小 780×620 |
| `Package.swift` | SPM 配置，目标平台 macOS 14 |
| `build.sh` | `swift build` + 打包成 `.app`（Bundle ID: `com.jc.JCApnsClient`），含 ad-hoc 签名 |

### Models
| 文件 | 说明 |
|------|------|
| `APNSTypes.swift` | `PushMode`、`LiveActivityEvent`、`APNSPriority`、`APNSPushType`、`APNSEnvironment`、`APNSInterruptionLevel` |
| `AuthMethod.swift` | `AuthMode`（证书/JWT）、`JWTConfig` |
| `CertificateInfo.swift` | `CertificateInfo`（含可选 identity）、`CertificateDisplayInfo`（可 Codable，用于启动恢复 UI 状态） |
| `PushConfiguration.swift` | 完整推送配置，含 `effectiveTopic`、`effectivePushType`、`payloadMaxSize`、`payloadSize` 计算属性，以及 `interruptionLevel`、`threadID`、`relevanceScore` 等高级字段 |
| `PushResult.swift` | 推送结果模型，含展示/复制格式化 |
| `PayloadTemplate.swift` | 6 种 APNs 模板 + 3 种 Live Activity 模板 |

### Services
| 文件 | 说明 |
|------|------|
| `APNSPusher.swift` | 核心推送类，`URLSession` HTTP/2，支持证书和 JWT，NSLock 线程安全 |
| `CertificateManager.swift` | 从 Keychain 读取 APNs identity，解析 WWDR OID 判断证书类型（Dev/Prod/Universal） |
| `JWTProvider.swift` | ES256 JWT 生成，50 分钟缓存，NSLock 保护，DER→Raw 签名转换 |
| `PresetStore.swift` | 预设持久化，JSON 写入 Application Support |
| `UserSettings.swift` | `PushConfiguration`（含 JWT 配置）和证书显示信息统一存 UserDefaults |

### ViewModels
| 文件 | 说明 |
|------|------|
| `PushViewModel.swift` | `@MainActor @Observable`，协调所有业务逻辑；证书模式下 pusher 懒加载（发送时才触发 Keychain 弹窗） |

### Views
| 文件 | 说明 |
|------|------|
| `ContentView.swift` | 左右双栏布局，左：配置+Payload，右：推送记录 |
| `AuthSectionView.swift` | 证书选择（`SFChooseIdentityPanel`）/ JWT 配置输入 |
| `ConfigSectionView.swift` | Token、Topic、PushType、Priority、Environment、CollapseID、高级选项（提示文字采用 `.caption2` + `.quaternary` 弱化处理） |
| `PayloadEditorView.swift` | `NSTextView` 封装，含 JSON 语法高亮（key/string/number/keyword），正则预编译为 static |
| `ActionBarView.swift` | 预设菜单 + 发送按钮（⌘↩） |
| `ResponseView.swift` | 推送记录列表，支持搜索、右键复制 |
| `TokenHelpView.swift` | Token 获取方式帮助弹窗 |

---

## 关键设计决策

### 1. 存储架构：全部使用 UserDefaults
所有配置（推送参数、Device Token、JWT 配置、证书显示信息）统一存入 UserDefaults，不使用 Keychain。原因：
- Device Token 是推送地址，不是密钥，无需加密存储
- JWT 配置只含 keyID、teamID 和 .p8 文件路径，不含密钥内容
- Ad-hoc 签名的应用每次重新编译后 Keychain ACL 会失效，导致重复弹窗

证书模式下，`CertificateDisplayInfo`（name/type/topics）存入 UserDefaults 用于启动恢复 UI 状态，首次点击"发送推送"时才通过 `CertificateManager` 懒加载 identity，触发一次系统 Keychain 弹窗。

`build.sh` 在打包后执行 `codesign --force --sign -` 进行 ad-hoc 签名，确保 macOS 能识别 App 身份的一致性，证书 Keychain 授权一次后不再重复弹窗。

### 2. 证书类型与 Environment 联动
- Development 证书 → 强制 Sandbox
- Production 证书 → 强制 Production
- Universal 证书 → 可自由切换，恢复上次选择

### 3. JWT 线程安全
`JWTProvider` 使用 `NSLock` 保护 `cachedToken`/`cachedAt`，读缓存和写缓存分两次加锁，中间的签名计算不持锁。写入时 double-check 避免并发竞态重复写入。

### 4. APNSPusher 锁顺序
`lock.withLock({ _jwtProvider })` 取出 provider 后锁已释放，再调 `getSession()`（内部也加锁），避免 NSLock 不可重入导致死锁。

### 5. 推送记录纯内存
历史记录不持久化，关闭应用即清空，保持简单。

---

## 构建与运行

```bash
# 构建并打包为 .app（推荐，含 ad-hoc 签名，Keychain 授权不重复弹窗）
bash build.sh

# Release 构建
bash build.sh --release

# 仅构建（调试用，无签名）
swift build
open .build/debug/JCApnsClient
```

### 分发给团队成员

推荐使用 `.pkg` 安装包分发（`bash build.sh --release` 自动生成）。`.pkg` 由系统 Installer 服务安装，安装后的文件不会被标记隔离属性，对方双击安装即可直接使用，无需任何额外操作。

如果直接分发 `.app`，对方通过网络接收后 macOS 会标记隔离属性，首次打开前需执行：

```bash
xattr -cr /path/to/JC\ APNs\ Client.app
```

> `xattr -cr` 会递归清除 macOS 的 `com.apple.quarantine` 隔离标记。该标记由系统自动附加到通过浏览器、钉钉、微信等渠道下载的文件上，Gatekeeper 据此拦截未经签名认证的应用。清除后即可正常打开。

### 构建产物与缓存

| 目录 | 说明 | 可安全删除 |
|------|------|-----------|
| `build/` | `.app` 打包产物（~4 MB） | 是，重新 `build.sh` 即可 |
| `.build/` | SPM 编译缓存（~325 MB） | 是，删除后首次编译较慢 |

```bash
# 清理全部编译缓存
rm -rf .build/
```

---

## 注意事项

- 目标平台 macOS 14+，使用 `@Observable`（Swift 5.9）
- `.p8` 文件路径支持 `~` 展开
- Token 输入会自动过滤空格/换行，转小写，校验必须为 64 位十六进制
- Live Activity topic 自动追加 `.push-type.liveactivity` 后缀（已有则不重复）
- VoIP 推送 payload 上限 5120 字节，其他类型 4096 字节

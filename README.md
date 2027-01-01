# 丑象派（ChouXiangPai）

**丑象派** 是面向 iOS 越狱环境的桌面独立应用，用于管理 GitHub 上的 Sileo 软件源，使用 GitHub REST API，不需要在设备上执行 Git clone。

> 当前源码版本为 0.8.1。已改为桌面 App；上一版 0.8.0 的 Rootless / RootHide 两种 DEB 均已通过 GitHub Actions 构建及包结构验证，本版本以最新 Actions 结果为准。目标设备安装、启动和网页上传流程仍需持续实测。

## 应用功能

- GitHub Fine-grained PAT 保存于设备 Keychain，并可测试仓库连接。
- 上传单个 DEB：由丑象派通过 GitHub API 上传，可选择当前版本目录 `pool/main/` 或历史版本目录 `pool/old/插件名称/`。
- 归档当前版本中的旧 DEB：文件浏览器提供「移动到历史版本」，直接移动到 `pool/old/` 根目录，不需要输入插件目录名。
- 上传多个 DEB：在丑象派内部打开 GitHub 官方网页，由 GitHub 网页选择并提交多个文件；支持 `pool/main/` 和 `pool/old/插件名称/`。
- 上传多个图标：使用 GitHub 网页上传；单张图标仍由丑象派 API 上传。
- 将 `pool/main/` 中的旧版 DEB 移动到 `pool/old/`，通过 Git Trees API 一次提交完成，不重新上传二进制；同名目标文件不会覆盖。
- 上传 PNG、JPG、JPEG、WEBP 图标到 `assets/icons/`。
- 上传前检查目标路径；若文件已存在则拒绝，避免误覆盖现有 DEB 或图标。
- 浏览 `metadata/packages/`，创建 Metadata JSON、编辑常用字段，或使用完整 JSON 编辑器；常用字段沿用软件源现有键名：`软件包标识`、`插件名称`、`当前版本`、`插件介绍`、`支持的系统`、`插件图标`。
- 编辑已有 Metadata 时携带读取到的 Git Blob SHA，通过 GitHub Contents API 更新；并发修改会由 GitHub API 冲突机制拒绝。
- 查询最近一次 GitHub Actions 运行状态。
- 使用分层目录列表浏览软件源仓库，目录优先显示，文件显示大小，支持下拉刷新与空目录提示。
- Metadata 管理使用独立 JSON 文件列表，支持下拉刷新、空列表提示、点击编辑及右上角新建入口。
- Metadata 常用字段使用独立可滚动编辑页面；插件介绍支持多行输入，未编辑的其他 JSON 字段保留；支持直接进入高级 JSON 编辑器。
- GitHub API 路径按单个路径段进行安全编码；根目录浏览使用标准 `/contents` 请求路径。
- API 错误提示区分 Token 失效、权限不足 / 速率限制、资源不存在、并发冲突和参数错误，并附带排查建议；网络错误和响应 JSON 解析错误也会单独提示。
- Token 输入框留空不会覆盖现有凭据；清除 Token 需要单独执行并二次确认。
- 文件选择器使用 Objective-C 版 Uniform Type Identifiers API，避免误用 Swift 初始化器语法。
- 支持从系统「文件」App 的共享菜单接收文件；iCloud 文件无法直接读取时，提示使用「共享 → 丑象派」或先保存到「我的 iPhone」。
- 文件操作跟随当前浏览器页面展示；替换或删除后自动刷新目录，Metadata 保存后刷新列表。高级 JSON 保存成功后返回 Metadata 列表。
- 预览小型图片文件；替换现有文件需明确确认，并使用原文件 SHA。
- 删除文件前二次确认，使用 GitHub Contents API 生成删除提交。

## 默认关联软件源

`oliixwxiilo/oliixwxiilo.github.io`，分支 `main`。

本插件只提交源文件，不生成或覆盖 Packages 索引、Packages.gz、Packages.xz、Release 或详情页生成物；这些工作继续由软件源仓库已有的 Actions 负责。

## 构建

需要 RootHide 兼容版 Theos、iOS SDK 和 ldid。CI 分别构建两种 DEB：

- Rootless：`THEOS_PACKAGE_SCHEME=rootless`，架构 `iphoneos-arm64`。
- RootHide：`THEOS_PACKAGE_SCHEME=roothide`，架构 `iphoneos-arm64e`。

两种安装包均安装桌面应用 `/Applications/ChouXiangPai.app`，最低系统版本为 iOS 15.0。RootHide 构建使用 RootHide Theos 和应用 Entitlements，不需要 RootHidePatcher 转换。

## Token 权限

建议使用仅授权上述软件源仓库的 Fine-grained PAT：

- Contents: Read and write
- Actions: Read-only

Token 只保存在设备 Keychain。不要将 Token 提交到仓库或分享给他人。

## 尚待实现 / 验证

- 0.8.1 桌面 App 的 Rootless / RootHide CI 构建与 DEB 包结构验证以本版本最新 Actions 结果为准；目标设备安装、启动和功能回归测试仍待完成。

- `更新日志` 等嵌套数组结构保留在高级 JSON 编辑器中维护；保存时会保留未在常用表单中编辑的其他字段。
- 网页多文件上传的实机回归测试，以及 GitHub 网页端的单文件大小限制处理。
- Actions 详细日志与部署结果检查。
- 图片预览依赖 GitHub Contents API 返回内联内容；大于 API 内联限制的文件无法直接预览。
- 超大 DEB 的专用上传方案（Git LFS 或 GitHub Release 资产）；当前网页上传不应视为大文件通道。
- RootHide 兼容性、文件访问权限及网页上传流程的目标设备回归测试。
- Theos 编译、安装和实机测试。

## 许可证

MIT License，见 `LICENSE`。

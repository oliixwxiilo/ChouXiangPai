# 抽象派（ChouXiangPai）

**抽象派** 是面向 iOS 越狱环境的 Sileo 软件源管理 PreferenceLoader 插件，使用 GitHub REST API，不需要在设备上执行 Git clone。

> 当前源码版本为 0.6.5 开发版。尚未完成 Theos 编译和目标设备实测，不是已验证可安装的稳定版。

## 当前源码功能

- GitHub Fine-grained PAT 保存于设备 Keychain，并可测试仓库连接。
- 上传单个 DEB，可选择当前版本目录 `pool/main/` 或历史版本目录 `pool/old/插件名称/`。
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
- 文件操作跟随当前浏览器页面展示；替换或删除后自动刷新目录，Metadata 保存后刷新列表。高级 JSON 保存成功后返回 Metadata 列表。
- 预览小型图片文件；替换现有文件需明确确认，并使用原文件 SHA。
- 删除文件前二次确认，使用 GitHub Contents API 生成删除提交。

## 默认关联软件源

`oliixwxiilo/oliixwxiilo.github.io`，分支 `main`。

本插件只提交源文件，不生成或覆盖 Packages 索引、Packages.gz、Packages.xz、Release 或详情页生成物；这些工作继续由软件源仓库已有的 Actions 负责。

## 构建

需要 Theos、iOS SDK 和 ldid：

    make package FINALPACKAGE=1

产物位于 `.theos/packages/`。当前 Makefile 配置 rootless，目标架构为 arm64 和 arm64e，最低系统版本为 iOS 15.0（rootless 越狱环境要求 iOS 15+）。

## Token 权限

建议使用仅授权上述软件源仓库的 Fine-grained PAT：

- Contents: Read and write
- Actions: Read-only

Token 只保存在设备 Keychain。不要将 Token 提交到仓库或分享给他人。

## 尚待实现 / 验证

- `更新日志` 等嵌套数组结构保留在高级 JSON 编辑器中维护；保存时会保留未在常用表单中编辑的其他字段。
- 批量上传与批量管理。
- Actions 详细日志与部署结果检查。
- 图片预览依赖 GitHub Contents API 返回内联内容；大于 API 内联限制的文件无法直接预览。
- 超大 DEB 的 Git LFS 或 Release 资产方案。
- RootHide 兼容性、rootless 文件访问权限与目标设备回归测试。
- Theos 编译、安装和实机测试。

## 许可证

MIT License，见 `LICENSE`。

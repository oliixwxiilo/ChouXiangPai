# 更新日志

## 0.7.0

- 从 PreferenceLoader 设置面板改为桌面独立 UIKit 应用，安装后可从主屏幕启动。
- 保留 GitHub Token、DEB / 图标上传、仓库文件管理、Metadata 编辑及 Actions 状态查询功能。
- 增加桌面应用图标，并配置 Rootless 与原生 RootHide 双构建。
- RootHide 版使用 RootHide Theos 和专用 Entitlements，不再依赖 RootHidePatcher 转换。
- 本版本仍需等待 CI 构建及真机安装验证。


## 0.6.5

- 修正文件选择器的 Uniform Type Identifiers 调用，改用 Objective-C 类方法和系统类型常量，避免 Swift 风格语法导致 Objective-C 编译失败。
- rootless 构建最低目标版本调整为 iOS 15.0，并同步软件包最低固件依赖；rootless 环境不支持 iOS 14。


## 0.6.4

- GitHub API 错误增加 HTTP 状态码、错误详情和分类排查建议，覆盖 Token、权限、速率限制、资源不存在、并发冲突及参数错误。
- 网络失败、无效 HTTP 响应、JSON 编码或响应解析失败提供独立错误信息。
- GitHub 请求增加合理超时和 User-Agent。
- Token 输入留空时不再覆盖已保存凭据；新增单独的清除 Token 操作及二次确认。


## 0.6.3

- 修正 GitHub API 路径编码，避免文件名中的特殊字符干扰 URL 路径或查询参数。
- 根目录浏览改用标准 `/contents?ref=main` 请求，避免空路径产生多余斜杠。


## 0.6.2

- Metadata 常用字段改为独立可滚动编辑页面，避免长文本输入被弹窗遮挡。
- 插件介绍改为多行文本编辑，补充字段说明和高级 JSON 编辑入口。
- 简易表单保存时保留未展示的其他 JSON 字段。
- 校验软件包标识与 Metadata 文件名一致，避免修改 Package 后写入错误文件。


## 0.6.1

- 文件操作回调携带当前目录页面，修正独立导航容器中的弹窗与预览跳转。
- 文件替换、删除成功后自动刷新当前目录。
- Metadata 保存成功后刷新列表；高级 JSON 保存成功后返回列表。


## 0.6.0

- Metadata 管理改为独立的 JSON 文件列表页面。
- 增加 Metadata 列表下拉刷新、空目录提示及右上角新建入口。
- 修正仓库文件操作菜单的展示控制器，改由当前导航页面弹出。


## 0.5.0

- 将仓库浏览从弹出式菜单改为分层目录列表。
- 文件行显示文件大小与类型图标，目录优先排列。
- 增加下拉刷新、空目录提示及目录层级导航。


## 0.4.0

- Metadata 常用字段改为与软件源现有 JSON 样本一致的中文键名。
- 移除软件源样本中不存在的“上传日期”表单字段。
- 保留更新日志等嵌套结构，继续通过高级 JSON 编辑器维护。


## 0.3.0

- 增加软件源仓库目录浏览。
- 增加小型图片文件在线预览。
- 增加已有文件替换，替换前二次确认并携带原文件 SHA。
- 增加文件删除，删除前二次确认并提交 Git 记录。

## 0.2.0

- 增加 Metadata JSON 新建、常用字段编辑和高级 JSON 编辑器。
- 增加 DEB 当前版本 / 历史版本目录选择。
- 增加上传路径存在性检查，避免误覆盖现有文件。
- Metadata 更新改用 GitHub Contents API 并携带文件 SHA。
- 增加连接测试与更明确的上传说明。

## 0.1.0

- 初始 PreferenceLoader 插件结构。
- GitHub Token Keychain 保存。
- GitHub 文件上传与 Actions 状态查询。

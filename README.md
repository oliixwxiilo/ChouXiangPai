# 抽象派（ChouXiangPai）

**抽象派** 是面向 iOS 越狱环境的 Sileo 软件源管理 PreferenceLoader 插件，使用 GitHub REST API，不需要在设备上执行 Git clone。

> 当前为 0.1.0 早期开发源码。尚未完成 Theos 编译和目标设备实测，不是已验证可安装的稳定版。

## 当前源码包含

- GitHub Fine-grained PAT 的 Keychain 保存与读取。
- 向默认软件源仓库上传单个文件：DEB 默认目录 pool/main/，图标默认目录 assets/icons/。
- 浏览 metadata/packages/ 下的 JSON 文件列表。
- 查询最近一次 GitHub Actions 运行摘要。
- 使用 Git Database API 创建二进制 Blob、Tree、Commit 并更新 main 分支。

## 默认关联软件源

oliixwxiilo/oliixwxiilo.github.io，分支 main。

本插件只提交源文件，不生成或覆盖 Packages 索引、Release 或详情页；这些工作继续由软件源仓库已有的 Actions 负责。

## 构建

需要 Theos、iOS SDK 和 ldid：

    make package FINALPACKAGE=1

产物位于 .theos/packages/。当前 Makefile 配置 rootless，目标架构为 arm64 和 arm64e。

## Token 权限

建议使用仅授权上述软件源仓库的 Fine-grained PAT：

- Contents: Read and write
- Actions: Read-only

Token 只保存在设备 Keychain。不要将 Token 提交到仓库或分享给他人。

## 尚待实现 / 验证

- Metadata JSON 的创建、字段编辑和高级 JSON 编辑器。
- 旧版本移动、文件删除、覆盖前冲突检查及批量上传。
- 图片预览、替换和删除。
- Actions 详细日志与部署结果检查。
- 对超大 DEB 增加 Git LFS 或 Release 资产方案。
- 在实际越狱设备上验证 rootless / RootHide 兼容性、文件访问权限和 GitHub API 上传流程。
- Theos 编译、安装与实机回归测试。

## 许可证

MIT License，见 LICENSE。

# 抽象派（ChouXiangPai）

**抽象派** 是一个面向 iOS 越狱环境的 Sileo 软件源管理 PreferenceLoader 插件。它通过 GitHub REST API 管理软件源文件，不依赖在设备上执行 Git clone。

> 当前仓库为早期开发版本。源码尚未完成 Theos 编译与目标设备实测，请勿将其视为可直接安装的稳定版。

## 目标功能

- 使用 GitHub Fine-grained Personal Access Token 访问指定软件源；Token 存储在 iOS Keychain。
- 上传单个 DEB 到 pool/main/，并支持选择归档目录 pool/old/。
- 上传和维护软件包图标（assets/icons/）。
- 浏览、创建和编辑 metadata/packages/ 中的软件包 JSON，提供高级 JSON 编辑以保留扩展字段。
- 查询 GitHub Actions 最近运行状态；由软件源仓库已有工作流负责生成 Packages 索引和部署。

## 关联软件源

默认目标仓库：oliixwxiilo/oliixwxiilo.github.io，分支 main。

插件不会自行覆盖 Packages、Packages.gz、Packages.xz、Release 或详情页生成物，而是将变更提交到软件源仓库，让现有 Actions 工作流处理。

## 构建环境

需要 Theos、iOS SDK 和 ldid：

    make package FINALPACKAGE=1

产物位于 .theos/packages/。当前 Makefile 默认使用 rootless 打包方案，并包含 arm64 / arm64e 架构。

## GitHub Token 权限

建议创建仅授权目标软件源仓库的 Fine-grained PAT：

- Contents: Read and write
- Actions: Read-only

不要将 Token 写入源码、提交到仓库或分享给他人。

## 当前已知限制

- 目前上传流程按文件逐个提交，批量原子提交尚未实现。
- 文件覆盖、删除前的冲突确认及更完整的历史版本管理仍需完善。
- Metadata 的更新日志、旧版本下载等扩展字段可通过高级 JSON 编辑维护。
- Actions 页面目前读取最近一次运行摘要，尚未提供完整步骤日志。
- GitHub Git Database API 对单个 blob 有大小限制；超大 DEB 需要后续评估 Git LFS 或 Release 资产方案。
- 必须在目标越狱环境中完成编译、安装和实机验证后，才能发布可安装版本。

## 许可证

本项目采用 MIT License，详见 LICENSE。

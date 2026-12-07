# 第三方组件与许可范围

简体中文 | [English](THIRD_PARTY_NOTICES.en.md)

TTScc 的 [MIT 许可证](LICENSE) 适用于本项目自行编写的客户端、任务脚本、适配脚本及相关文档，不授予任何第三方软件、模型、商标、文稿或参考音频的权利。

本项目只发布源码，不提供预编译 App 下载。源码仓库和本地构建流程不附带 IndexTTS 源码、Python 环境或模型权重；语音生成调用使用者另行安装的 IndexTTS。该分离方式不免除使用者遵守上游许可的义务。

## IndexTTS 2.5

- 项目：[IndexTeam / Bilibili 的 IndexTTS](https://github.com/index-tts/index-tts)。本项目为独立客户端，不代表上游官方产品或背书。
- 本轮验证的源码版本：`ee40fa7d6c6b8a2c7f06105f9f1e65775b74868c`。
- 该版本使用 bilibili 模型使用许可协议，定义范围包含模型权重、最终代码等组件。原文：[中文](https://github.com/index-tts/index-tts/blob/ee40fa7d6c6b8a2c7f06105f9f1e65775b74868c/LICENSE_ZH.txt)、[英文](https://github.com/index-tts/index-tts/blob/ee40fa7d6c6b8a2c7f06105f9f1e65775b74868c/LICENSE)。不能将它视为 MIT 或无限制商用许可。
- 模型：[IndexTeam/IndexTTS-2.5](https://huggingface.co/IndexTeam/IndexTTS-2.5/tree/c39ce5ba981572cb187443877ff559dfb246ce63)，本轮验证的快照为 `c39ce5ba981572cb187443877ff559dfb246ce63`；其模型卡标注 `bilibili-model-license`，使用时应阅读该快照随附的许可。

需要特别注意：上述源码版本的中文第 2.2 条规定，使用者或关联方上一自然月产品或服务的月活用户超过 **1 亿**，或上一自然年年收入超过 **1 亿元人民币**，需要另行取得上游商业许可；英文的收入门槛写为 10 亿元，英文第 9 条明确冲突时以中文为准。因此不能仅根据英文收入门槛判断是否需要授权。

协议还涉及保留许可及版权声明、分发模型或衍生品时的下游义务、模型训练用途及输出使用限制。以上仅为关键提示，完整条件以所使用版本的上游协议为准；TTScc 的 MIT 许可不覆盖或替代这些条件。

## 其他运行依赖与输入内容

IndexTTS 安装的 Python 依赖及下载的辅助模型分别受其自身许可约束，不因 TTScc 使用 MIT 而改变。文稿、参考音频及声音使用授权由使用者另行取得；本项目的许可不授予这些内容的使用权。

# 作者与资源来源

## Subnook

- 上游为 [sdkdsd/Subnook](https://github.com/sdkdsd/Subnook)，移植自 [main 提交 4e2255b8ed3f6addf7450823c299f425395a6e03](https://github.com/sdkdsd/Subnook/commit/4e2255b8ed3f6addf7450823c299f425395a6e03)，该提交的作者为 capllen。
- 原始声明为 **Copyright (c) 2026 Subnook contributors**。原版 [LICENSE](https://github.com/sdkdsd/Subnook/blob/4e2255b8ed3f6addf7450823c299f425395a6e03/LICENSE) 的完整文本保存在 [工程根目录](../LICENSE)、[应用资源](../entry/src/main/resources/rawfile/LICENSE.txt) 和应用「设置 → 关于 Subnook」内。
- 此版本使用 ArkTS 重写界面、数据层、后台调度与卡片，保留原作计费语义与 JSON 字段。服务目录、品牌色、币种符号、内置汇率、周期和付款方式由原版源码生成。应用图标按原版矢量资源移植。

## 预设图标与设计图案

[原项目声明](https://github.com/sdkdsd/Subnook/blob/4e2255b8ed3f6addf7450823c299f425395a6e03/README.md)说明各品牌图标和服务名称用于帮助识别订阅，所有权归各自权利人。工程包含 231 份来自该提交的原始预设图像，未为其另行主张版权或商标授权。本项目与所列品牌没有隶属或背书关系。

66 个内置图案来自 Google [Material Icons Rounded](https://github.com/google/material-design-icons)，采用 [Apache License 2.0](../entry/src/main/resources/rawfile/MaterialIcons-LICENSE.txt)。取自 [@material-design-icons/svg 0.14.15](https://www.npmjs.com/package/@material-design-icons/svg/v/0.14.15) 的 round 目录。SVG 文件内容未改，文件名使用原版 Android 图标键，运行时按主题着色。工程记录了 [来源声明](../entry/src/main/resources/rawfile/NOTICE.txt)。

## 外部服务和工具

可选汇率源为 [ExchangeRate-API](https://www.exchangerate-api.com/)。内置离线值沿用 Android 工程，未宣称实时。JVM 交叉校验只在开发阶段按锁定清单引用 Kotlin 及其依赖。最终应用不携带 Kotlin、Android 运行时、HarmonyOS SDK、预览器或签名材料。

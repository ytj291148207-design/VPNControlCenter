# 可选地球主体 PNG：不影响外环 / 彗星 / 涟漪

默认不提供启用的 `CustomGlyph.png`，因此仍用 `Sources/BCVTileView.m` 里的 CAShapeLayer 地球，原有动画保留。原源码 `Resources/Icon*.png`、`SettingsIcon*.png`、`IconSquare.png` 是模块列表 / 设置 / 软件源素材，不是运行时地球主体。

## 方法 A：随源码一起构建（推荐）

将自己的透明底 PNG 放在：

```text
VPNControlCenter/Resources/CustomGlyph.png
```

重新构建并安装 deb。Theos 将它放在 `BetterCCVPN.bundle/CustomGlyph.png`；Rootless 和 RootHide 都从 `NSBundle bundleForClass:` 查找，不依赖写死的 /var/jb 或隐藏越狱根路径。

- 文件名大小写必须一致。
- 建议 512×512 或 1024×1024，RGBA 透明底，地球主体居中，尽量减少无效透明留白。
- 只放主体，不要把外环、彗星或整块磁贴背景烘焙到图片里，否则它们会与矢量外环重复。
- PNG 等比完整显示、不裁剪，原色 / alpha 保留，不自动染蓝；连接状态仍由外环、彗星和涟漪表现。
- `Artwork/CustomGlyph-example.png` 是透明主体示例；仅作示例，不会自动启用。复制到上述路径并改名后才会启用。
- 删除或改名 CustomGlyph.png 再重新打包，即恢复默认矢量。

## 方法 B：安装后更换，不重新打包

把 PNG 放在 SpringBoard 用户 Library 对应目录：

```text
/var/mobile/Library/Preferences/com.brkr1.tweaks.betterccvpn/CustomGlyph.png
```

实现以 `NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, YES)` 取得当前宿主的用户 Library，因此 rootless / RootHide 环境若对用户目录进行映射，应使用该环境可见的同一用户目录，而不是写入随机的 .jbroot。

外部 PNG 优先于 bundle 内的 PNG。将文件和目录设为 SpringBoard 用户可读，替换后关闭再打开控制中心：模块可见时会检查文件路径、修改时间、大小和 inode；只有变化时解码，不会每帧读取磁盘。也可 respring 后重新加载。

若外部文件损坏，会尝试 bundle PNG；都缺失或损坏时自动回退默认矢量。建议用完整 PNG 原子替换，不要在控制中心打开时分段覆写文件。

## 保留与变化

只隐藏 `_globe` / `_globeFill`，用 `_customGlobeLayer` 显示 PNG；`_orbitTrack` / `_cometLayer` / `_pulseRing` 不替换。忙碌旋转、连接成功涟漪、失败红色轨道和抖动、按压缩放 / 回弹、Reduce Motion 行为继续使用原有动画逻辑。

2.0.1-test1 的图标放大定义为：常驻外圈含描边的可见外径比旧版增加 4pt，保持居中；不是只把内部容器加 4pt 后导致实际外圈只增长约 2pt。

本说明和实现经过静态编译 / 包结构校验；实际材质与动效仍须在设备上测试。

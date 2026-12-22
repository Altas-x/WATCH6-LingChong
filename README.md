# 腕上灵宠 1.0.0

[下载 WATCH 6 未签名 HAP](https://github.com/Altas-x/WATCH6-LingChong/releases/download/v1.0.0/WATCH6-LingChong-1.0.0-unsigned.hap) · [发布说明与源码包](https://github.com/Altas-x/WATCH6-LingChong/releases/tag/v1.0.0)

真机安装前请先为自己的设备配置调试签名。

为华为 WATCH 6 制作的独立圆屏应用，包名为 `com.wristpet.lingchong`。基于 HarmonyOS 7 / API 26 和 ArkTS。灵宠在应用前台活动，返回表盘或切换到后台会停止播放。应用不创建桌面悬浮窗，不需要联网。已在 466 × 466 的鸿蒙 7 穿戴模拟器上检查。

![九位灵宠的模拟器截图](九位灵宠.png)

## 操作

| 操作 | 效果 |
| --- | --- |
| 隔空划一划 | 切到下一位灵宠，最后一位之后回到第一位 |
| 隔空敲一敲或轻触 | 播放互动动作、声音和轻震。再次互动会换一个动作，播放完自动回到待机 |
| 横滑、上下滑或转表冠 | 双向切换角色 |
| 长按屏幕中央约半秒 | 关闭或开启声音，记住选择 |
| 长按屏幕顶部约半秒 | 打开系统手势接收计数页，长按重试监听，轻点退出 |

应用记住最后选中的灵宠。更换角色会停止当前动作和声音。待机不发声。声音遵循手表的媒体音量和输出设备。首次在真机试用时，请确认手表系统已开启智能手势。如果没有反应，可先看顶部手势检测页是否收到意图。模拟器上的触摸与模拟手势测试不能代替真机隔空识别和听感测试。

## 动作与声音

直接双击 [灵宠图鉴.html](灵宠图鉴.html) 可在电脑浏览器本地预览。请先完整解压，保留同目录的 entry 文件夹。下拉框可以直接选择每个动作。图鉴与手表共用同一批媒体资源，图鉴的操作不会写入手表。

| 角色 | 动作条目（含待机） |
| --- | ---: |
| 蓝毛小女仆 | 108 |
| 橙毛大小姐 | 21 |
| 黄毛该溜子 | 14 |
| 白毛小龙娘 | 14 |
| 黑毛小狐狸 | 10 |
| 奶茶千金 | 12 |
| 北美大豆包 | 12 |
| 豆小妹 | 10 |
| 中二少女 | 13 |

[动作与声音.csv](动作与声音.csv) 记录 214 个条目，包括 9 个静音待机、205 个互动条目。207 个条目为多帧 WebP，7 个短暂的「边缘探头」动作转码后为单帧展示。36 个互动使用对应 WebM 的原声音轨片段，最长 4.25 秒。其他互动按角色轮换 27 段合成提示音，每个角色三种。未合成真人对白。

## 工程与复验

在 DevEco Studio 中打开本目录，选择 entry 模块并同步。测试环境为 DevEco Studio 26.0.1.450、SDK 26.0.1.130 和 Hvigor 6.26.22。配置 DevEco 命令行工具后可运行下列命令，模拟测试需要 Node.js 24。

```powershell
node tests/check.cjs
node tests/preview.cjs
ohpm install
hvigorw --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap
```

第一项测试故意模拟手势控制器第一次初始化失败以测试重试逻辑，最终 PASS 表示通过。构建产物位于 `entry/build/default/outputs/default/`。工程不含个人调试配置。安装到真表前请在 DevEco Studio 的 Signing Configs 中为目标手表配置自己的签名。升级时沿用原应用包名和签名身份，以保留设置。

- `entry/src/main/ets/pages/Index.ets` 实现圆屏布局、手势、触摸、表冠和动作轮换。
- `Friends.ets` 保存角色、动作顺序、动画时长和配音映射。每个角色的第一项是待机。
- `Voice.ets` 按需加载和卸载单段音频，快速翻页时丢弃过期的播放请求。
- `entry/src/main/resources/rawfile/` 包含全部手表运行所需资源，构建时无需重新提取视频。

## 素材出处

使用提供的「小小桌宠」源码包 xiaoxiao2-v1.1.1 内的角色、图标与音轨，并从[同项目小小桌宠 2 发布页](https://github.com/yshuang722-spec/xiaoxiao-zhuochong/releases/tag/xiaoxiao2-v1.1.0)的 xiaoxiao2-android-v0.4.8-source.zip 补齐九角色的动画索引和素材。原包 167 个角色动作名均已对应收录。动画按透明遮罩还原、裁去空白、按手表尺寸缩放，封装为 WebP。仅使用角色媒体与动作清单，未接入原项目的联网聊天、桌面控制和更新服务。

上游 dsh-pet 的 MIT 许可见 [THIRD-PARTY-LICENSE.txt](THIRD-PARTY-LICENSE.txt)，HAP 内也保留了许可文本。

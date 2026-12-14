# SKYBOUND TOWN · 云端童话镇

从柳树机场起飞，追着一封旧信穿过小镇、远海和初雪峰。四个主线章节可连续游玩，也可从主页分别进入。跳伞和风笺岛属于自由探索。

[下载 Windows 版与完整工程](https://github.com/Ra1nveil-911/skybound-town/releases/latest) · [操作与攻略](SkyRelay/试玩说明.txt) · [工程说明](工程说明.md) · [验收清单](验收清单.csv)

![云端童话镇主菜单](launch-title.png)

## 开始游玩

在 Releases 下载带有 `Complete-Win64` 的压缩包，完整解压后运行 `SkyboundTown.exe`。同目录有离线图文手册，影片目录收录宣传片和含剧透的结局。

- 主页按 **1 至 4** 选章，按 **E** 确认。回车可直接开始探索。
- **WASD** 移动，**Shift** 奔跑或加速，**E** 互动，**F** 登机或下机。
- 站稳后按 **M**、**2**、**X** 空降到喷泉广场。
- 终章完成后，主页按 **4** 再按 **2** 重温四章回顾与一分钟烟花。空格跳至烟花，**E** 或 **Esc** 结束放映。烟花含连续亮光。

## 开发

用 Git LFS 克隆后，在 Godot 4.7.2 中导入 `SkyRelay/project.godot`。仓库包含游戏代码、运行时模型、测试与部分 Blender 工作文件。需要配套编辑器、Windows 导出模板和完整模型时，选用 Release 中带有 `Breeze-Source` 的工程压缩包。

```sh
git lfs install
git clone https://github.com/Ra1nveil-911/skybound-town.git
cd skybound-town
git lfs pull
```

## 飞行更新

加载时预绘制灯塔扫过回信灯的光照，白天关闭零亮度光束。结局按真实时间放映，逐帧录制仍采用固定时间步。更新与风笺版共用进度，请避免两个实例同时写入存档。

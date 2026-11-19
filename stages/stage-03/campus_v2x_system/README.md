# 校园车联网联合仿真系统

本目录保存阶段三的自制场景工程、控制与运行脚本、精选数值证据和报告图件。

## 环境要求

- Windows；PreScan **8.5.0**；MATLAB/Simulink **R2025a**。
- 本机验证使用 **MinGW 8.1**、Normal 模式和 legacy federate。
- Python 证据检查脚本只使用标准库，无需安装第三方包。
- 请把整个工程放在 **纯 ASCII 路径**下再 Build/Regenerate 和运行，不要直接带中文路径进行联合仿真。

其他 PreScan/MATLAB 版本不能直接视为已验证兼容。

## 目录

```text
campus_v2x_system/
├── experiments/
│   ├── CampusFaultScenario/          # 前车故障
│   ├── CampusSchoolScenario/         # 学校限速
│   ├── CampusObstructionScenario/    # 有建筑遮挡
│   └── CampusObstructionClear/       # 无建筑对照
├── evidence/
│   ├── fault/                        # 7 组最终故障工况 CSV
│   ├── school/                       # 6 组学校工况 CSV
│   └── obstruction/                  # 3 组遮挡/对照工况 CSV
├── figures/                          # 链路图 SVG/PNG、场景截图、结果图
├── tools/                            # 故障证据检查脚本
├── Start-PreScan-R2025a.local-example.cmd
└── 项目总结与演示指南.md
```

每个实验的 `Demo_V2XPhysics_RoadWorks/` 中保存自制 `.pex`、`.slx`、最终 MATLAB Function 代码、安装/运行/验证脚本和轨迹定义。

## 第三方依赖恢复

与阶段一不并入 FreeRTOS 第三方源码的做法一致，本仓库**不上传 PreScan 安装文件、示例自带 Models/Resources、原厂插件、生成的 MEX、`slprj` 缓存和错误报告**。这些文件需要从本机 PreScan 示例恢复，不属于本项目自制成果。

1. 在本机 PreScan 实验仓库中找到原始 `Demo_V2XPhysics_RoadWorks`，为上述四个场景各复制一份，并保持本目录的场景文件夹名。
2. 将原示例中的 `Models/`、`Resources/`、`cameras/` 及所需插件目录复制到对应实验；本仓库中的 `.pex`、`.slx`、`.m` 和 `Trajectories/` 覆盖或补充自制部分。
3. 缺省的 `Models/world.osgb`、`world.ps3d` 等可视化构建产物由 PreScan 根据实验重新生成；它们不是数值控制结果。
4. 修改 PEX 或 Compilation Sheet 后，按 PreScan 8.5 流程重新 **Build / Regenerate**，再运行 Simulink。

## 启动联合环境

复制 `Start-PreScan-R2025a.local-example.cmd`，按本机安装位置设置：

- `PRESCAN_ROOT`
- `MATLABHOME`
- `MW_MINGW64_LOC`

脚本会把 `EXPREPOS` 指向本目录的 `experiments/`。若 PreScan Process Manager 已运行，应先关闭再由该脚本启动，使其继承 MinGW 环境变量。

## 运行代表工况

以下命令均在对应实验的 `Demo_V2XPhysics_RoadWorks/` 目录、完成 Build/Regenerate 后执行。

### 1. 前车故障

```matlab
run_fault_case(0,0,40);  % 正常消息 + 正常测距
run_fault_case(1,0,40);  % 消息全丢 + 正常测距
```

运行脚本将原始 CSV 写入本实验的 `results_fault_scenario/`。仓库中的精选副本位于 `evidence/fault/`，不会把后续本地运行覆盖到证据目录。

### 2. 学校限速

```matlab
run_school_case('s0_base',0,0,16,4.5,40);
verify_school_results();
```

`run_school_batch.m` 可运行全部六组工况。验证脚本要求对应结果已经生成，未运行的工况不会被伪造补齐。

### 3. 建筑遮挡与无建筑对照

保持 `CampusObstructionScenario` 和 `CampusObstructionClear` 位于同一个 `experiments/` 根目录，在遮挡实验目录执行：

```matlab
run_obstruction_batch();
```

批处理脚本从脚本位置自动定位两个实验，依次运行：

- `o1_relay_blocked`：有建筑，见证车转发；
- `o3_direct`：有建筑，直连路侧信标；
- `o2_relay_clear`：无建筑，见证车转发。

结果分别写入各实验的 `results_obstruction_scenario/`；三组精选副本统一位于 `evidence/obstruction/`。

## 检查已保存证据

无需启动 PreScan，可直接检查仓库内故障 CSV：

```bash
python tools/verify_fault_six_cases.py
python tools/analyze_fault_results.py
```

`verify_fault_six_cases.py` 检查六个指定最终工况的采样点数、时间步长、净距、消息接收和规划模式；`link0_radar1` 也作为补充证据保留。学校与遮挡的 MATLAB 验证脚本可读取各自重新运行产生的结果。

## 证据与结论边界

- 数值结论来自 PreScan SELF 反馈与 Simulink 接口日志形成的 CSV，采样周期主要为 **0.01 s**。
- 故障消息、前向测距代理和遮挡通信信道是自建模型，不命名为原厂 TIS/VNF 测量。
- `SchoolBeacon.firstRxT → mapOK → SchoolPlanner → STATE` 是任务三的关键闭环接线。
- 遮挡转发工况存在 **8.57 s 区内超速**，这是信息迟到影响车辆控制的真实结果，不作为全部工况安全通过的证明。
- PreScan/VisViewer 三维画面用于展示场景和动画，不能替代数值验收；默认 deployment、CameraFederate 与全部插件不在本项目的已验证范围内。

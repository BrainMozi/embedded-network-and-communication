# 基于 Simulink 的 LoRa 通信系统仿真

《嵌入式网络与通信》第四讲实践。在 MATLAB/Simulink 中从零搭建一条简化的 LoRa 基带链路，计算平均误码率，并比较不同信噪比下的结果。

## 环境

| 组件 | 版本 | 用途 |
|---|---|---|
| MATLAB | R2025a (25.1) | 主环境 |
| Simulink | 25.1 | 建模与仿真 |
| Communications Toolbox | 25.1 | AWGN Channel、biterr |
| DSP System Toolbox | 25.1 | Buffer |

## 文件

| 文件 | 说明 |
|---|---|
| `SetupScript.m` | 统一数据准备脚本：定义参数、生成 `txBits`、以局部函数实现调制、构造复数 `timeseries` 变量 `txSig` |
| `LoRaSystem.slx` | Simulink 主模型 |
| `loraDemod.m` | 解调函数，被 MATLAB Function 模块调用 |
| `avgBER.m` | 平均误码率计算，逐帧 `biterr` 后取算术平均 |
| `results/BER_vs_SNR.png` | 平均误码率随信噪比变化曲线 |
| `results/snr_sweep.csv` | 逐点仿真数据（SNR、比特数、错误数、BER） |

## 运行

```matlab
SetupScript                 % 参数与 txSig 进入基础工作区
open_system('LoRaSystem')   % 打开模型并运行
% To Workspace 会把多帧接收比特写入工作区变量 rxBits
avgBER(txBits, rxBits(2:end,:))
```

模型依赖基础工作区变量（`txSig`、`fs`、`Ai`、`f_interf`、`snrDb`、`tStop`），必须先运行 `SetupScript` 再打开模型。参数只在一处定义、模型只引用变量名，这是「统一数据准备脚本」这一要求的结果。

改变信噪比：修改工作区变量 `snrDb` 后重新运行；AWGN Channel 的 SNR 参数绑定在这个变量上。

## 关键参数

| 参数 | 取值 | 来源 |
|---|---|---|
| `sf` | 7 | PPT 正文 |
| `payloadLen` | 10 字节 | PPT 正文 |
| `fs` | 125 kHz | 截图采样时间 `1/fs` = `8e-06` |
| `bw` | 125 kHz | 由 `fs` 反推，取 `fs = bw` |
| `f_interf` | 10 kHz | 截图频率 `2*pi*f_interf` = `62832` |
| `Ai` | 0.31623 | 截图振幅栏 |
| `snrDb` | 20 dB | 截图 SNR |
| `preambleLen` | 8 符号 | 推导值，见下 |
| `numFrames` | 200 | 工程设定，用于多帧平均 |

### 前导符号数的推导

1. 每符号采样点 = `fs / (bw/2^sf)` = 128
2. Buffer 输出 2560 点 ÷ 128 = 20 个符号
3. 负载 80 bit ÷ 7 = 11.43 → 零填充到 84 bit → 12 个数据符号
4. 前导符号数 = 20 − 12 = 8

一帧 = 8 前导 + 12 数据 = 20 符号 × 128 点 = **2560 点 = 一个 Buffer 输出**，逐帧对齐是精确的。8 也正好是 LoRa 物理层标准的前导长度。

## 两个实现细节

**Buffer 的第一个输出是初始条件帧。** Buffer 输出为帧格式，帧起点对齐到 `t = 0`，第一个输出周期没有真实样本，就用「初始条件 = 0」填满一帧。发送 200 帧会记录到 201 帧，统计时必须剔除，否则 SNR = 20 dB 下平均误码率会显示 0.467（剔除后是 0）。

**To Workspace 存的是「帧数 × 80」矩阵，每行一帧。** 不能直接对矩阵做 `(:)` 展开，MATLAB 是列优先的，会把帧序打乱。

## 结果

每点 200 帧共 16000 bit。误码率瀑布区在 −7 dB 到 −15 dB。

| SNR (dB) | 平均 BER |
|---:|---:|
| 20 / 10 / 0 / −5 / −6 | 0（未观察到错误） |
| −7 | 1.25e−4 |
| −8 | 8.13e−4 |
| −10 | 1.95e−2 |
| −12 | 1.00e−1 |
| −14 | 2.38e−1 |
| −16 | 3.53e−1 |
| −20 | 4.66e−1 |

表中的「0」是「16000 bit 内未观察到错误」，不等于误码率严格为零。曲线能在负信噪比下工作，靠的是 128 点 FFT 相干积累带来的约 21 dB 扩频增益。

10 kHz、幅度 0.31623 的窄带干扰在本组参数下对 BER 几乎没有影响（功率仅 0.05 W，去啁啾后摊到 128 个频点，每点约 3.9e-4）。这个结论只在上述参数下成立，不能推广成「LoRa 对窄带干扰免疫」。

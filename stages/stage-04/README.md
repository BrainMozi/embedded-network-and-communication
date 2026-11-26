# 阶段四：无线通信

本阶段基于 **MATLAB/Simulink R2025a**，从零搭建一条简化的 LoRa 基带通信链路：随机比特经 LoRa/CSS 调制成为复基带波形，通过 AWGN 信道并叠加一路窄带正弦干扰，由 Buffer 切成定长帧，再送入 MATLAB Function 完成去啁啾、FFT 与峰值检测，最后逐帧计算平均误码率，并比较不同信噪比下的结果。

## 材料

- [第四讲课件](第四讲-实战.pptx)
- [第四讲实践报告](嵌入式网络基础实践报告-LoRa仿真.docx)
- [项目源码与运行说明](lora_simulink/README.md)

## 链路结构

```
From Workspace(txSig) ─► AWGN Channel ─► Sum(+,+) ─► Buffer(2560) ─► MATLAB Function ─► To Workspace
                                            ▲                          (loraDemod.m)        (rxBits)
                                       Sine Wave(Ai, 10 kHz)
```

三个关键模块均为工具箱原装块：Communications Toolbox 的 `AWGN Channel` 与 `biterr`、DSP System Toolbox 的 `Buffer`，没有用功能相近的块替代。

## 参数体系

PPT 正文只给了参数名，数值来自模块参数截图；截图未给出的量由已给量推出。

| 参数 | 取值 | 来源 |
|---|---|---|
| `sf` | 7 | PPT 正文 |
| `payloadLen` | 10 字节 | PPT 正文 |
| `fs` / `bw` | 125 kHz | 截图 `1/fs = 8e-06`，取 `fs = bw` |
| `f_interf` | 10 kHz | 截图 `2*pi*f_interf = 62832` |
| `Ai` | 0.31623 | 截图振幅栏 |
| `snrDb` | 20 dB | 截图 SNR |
| `preambleLen` | 8 符号 | 推导 |

前导符号数是推导出来的：每符号 128 点，Buffer 的 2560 点等于 20 个符号；负载 80 bit 除以 7 得 12 个数据符号；前导 = 20 − 12 = 8。**一帧正好等于一个 Buffer 输出**，逐帧对齐不需要人工调整。8 也正好是 LoRa 标准的前导长度。

## 结果

每个信噪比点发送 200 帧共 16000 bit，逐帧 `biterr` 后取算术平均。SNR ≥ −6 dB 时未观察到错误；误码率瀑布区在 −7 dB 至 −15 dB；−20 dB 时 BER 为 0.466，逼近无编码随机判决的极限。曲线能在负信噪比下工作，靠的是 128 点 FFT 相干积累带来的约 21 dB 扩频增益。

表中的「0」是「16000 bit 内未观察到错误」，不等于误码率严格为零。

## 边界说明

本阶段是物理层关键功能的教学仿真，不涉及 LoRaWAN 协议栈、入网流程、信道编码与重传，也不等同于硬件收发实测。10 kHz、幅度 0.31623 的窄带干扰在本次参数下对误码率几乎没有影响（功率仅 0.05 W，去啁啾后摊到 128 个频点），该结论只在上述参数下成立，不推广为「LoRa 对窄带干扰免疫」。尚未验证的部分包括多径、频偏、定时同步误差，以及仿真结果与理论闭式解的定量对照。

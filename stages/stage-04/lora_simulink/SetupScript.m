%% SetupScript.m
% 基于 Simulink 的 LoRa 通信系统仿真 —— 统一数据准备脚本
%
% 依据：《第四讲-实战》第 2 页第 2 节
% 本脚本按 PPT 要求在同一 M 文件中顺序完成：
%   2.1 定义全部仿真参数
%   2.2 生成原始比特序列 txBits（列向量）
%   2.3 以局部函数形式实现 LoRa 基带调制
%   2.4 调用调制函数得到 txWaveform 与 fs
%   2.5 构造时间向量 t
%   2.6 生成复数 timeseries 对象 txSig
%
% 运行本脚本后，MATLAB 基础工作区中将留下 Simulink 模型所需的全部变量。
% 之后直接打开 LoRaSystem.slx 并运行仿真。

clear; clc;

%% 2.1 定义全部仿真参数
% ---------- PPT 截图直接给出的参数 ----------
bw          = 125e3;      % 带宽 (Hz)          —— 由 1/fs = 8e-06 反推 fs = 125 kHz
preambleLen = 8;          % 前导符号数          —— 推导，见下
payloadLen  = 10;         % 负载长度 (字节)     —— PPT 3.5.2「负载 = 10 字节」
f_interf    = 10e3;       % 窄带干扰频率 (Hz)   —— 截图 2*pi*f_interf = 62832 rad/s
Ai          = 0.31623;    % 干扰幅度            —— 截图「振幅 Ai」旁显示 0.31623

sf          = 7;          % 扩频因子            —— PPT 3.5.2「固定 SF = 7」
fs          = bw;         % 采样率 (Hz)         —— 截图采样时间 1/fs = 8e-06 → fs = 125 kHz

% ---------- 用于信噪比对比与多帧统计的工程设定 ----------
numFrames   = 200;        % 仿真发送的帧数（多帧平均 BER 需要多帧接收数据）
                          % 200 帧 = 16000 bit，保证低信噪比处的误码率统计有意义
snrDb       = 20;         % AWGN 信噪比 (dB)    —— 截图「SNR (dB)」= 20
                          % 该变量直接绑定到 AWGN Channel 模块的 SNR 参数，
                          % 第 3.8 步只需修改此值（或 sweep_snr.m 批量修改）即可对比。

% preambleLen 的推导依据（PPT 未给出数值，故在此显式记录，不当作 PPT 原文）：
%   1) 每符号采样点数 = fs / (bw / 2^sf) = 2^sf = 128
%   2) Buffer 输出缓冲 2560 点 ÷ 128 = 20 个符号（一帧正好等于一个 Buffer）
%   3) 负载 80 bit ÷ 7 bit/符号 = 11.43 → 向上取整 12 个符号（零填充至 84 bit）
%   4) 前导符号数 = 20 - 12 = 8，与 LoRa 物理层标准的 8 符号前导一致

%% 2.2 生成原始比特序列（列向量）
rng(67);                                  % 固定随机种子，保证结果可复现
txBits = randi([0 1], payloadLen*8, 1);   % 10 字节 = 80 bit 列向量

%% 2.3 / 2.4 调用局部调制函数，得到调制波形与采样率
[oneFrameWaveform, fs] = loraModulate(txBits, sf, bw, preambleLen);

% 一帧波形长度校验：必须等于 Buffer 输出缓冲大小，保证逐帧严格对齐
samplesPerSymbol = fs / (bw / 2^sf);
frameLen         = numel(oneFrameWaveform);
assert(samplesPerSymbol == 2^sf, '每符号采样点数与 2^sf 不一致');
assert(frameLen == 2560, '单帧波形长度 %d 与 Buffer 输出大小 2560 不一致', frameLen);

% 发送 numFrames 个相同帧：每帧经历独立的 AWGN 噪声实现，
% 因此可以按帧统计误码率再取平均，符合 avgBER 函数「单帧 txBits / 多帧 rxBits」的契约。
% oneFrameWaveform 保留在工作区，便于按需重建不同帧数的 txSig。
txWaveform = repmat(oneFrameWaveform, numFrames, 1);

%% 2.5 计算对应的时间向量 t
t = (0:numel(txWaveform)-1).' / fs;

%% 2.6 生成复数 timeseries 对象（From Workspace 要求复数 timeseries）
txSig = timeseries(txWaveform, t);
txSig.Name = 'txSig';

% 仿真终止时间：正好等于 numFrames 个 Buffer 输出周期
Tsym      = 2^sf / bw;          % 符号时长 (s)
Tframe    = frameLen / fs;      % 帧时长 (s)
tStop     = numFrames * Tframe; % 仿真终止时间 (s)

fprintf('--- LoRa 仿真参数 ---\n');
fprintf('sf = %d, bw = %.0f Hz, fs = %.0f Hz\n', sf, bw, fs);
fprintf('每符号采样点 = %d, 每帧符号数 = %d (前导 %d + 数据 %d)\n', ...
    samplesPerSymbol, frameLen/samplesPerSymbol, preambleLen, frameLen/samplesPerSymbol - preambleLen);
fprintf('单帧长度 = %d 点, 符号时长 = %.6f s, 帧时长 = %.6f s\n', frameLen, Tsym, Tframe);
fprintf('发送帧数 = %d, 仿真终止时间 = %.6f s\n', numFrames, tStop);
fprintf('负载 %d 字节 = %d bit, 零填充 %d bit\n', payloadLen, payloadLen*8, ...
    mod(-payloadLen*8, sf) + (mod(-payloadLen*8, sf)==0)*sf);
fprintf('SNR = %g dB, 干扰频率 = %.0f Hz, 干扰幅度 = %g\n', snrDb, f_interf, Ai);
fprintf('txSig 为复数 timeseries：%d\n', ~isreal(txSig.Data));

%% ======================================================================
%  局部调制函数（PPT 2.3：脚本末尾以局部函数形式实现 ）
%  ======================================================================
function [txWaveform, fs] = loraModulate(txBits, sf, bw, preambleLen)
%LORAMODULATE LoRa/CSS 基带调制
%   输入：
%     txBits      - 原始比特序列（列向量）
%     sf          - 扩频因子
%     bw          - 带宽 (Hz)
%     preambleLen - 前导符号数
%   输出：
%     txWaveform  - 复基带调制波形（列向量），[前导符号; 数据符号]
%     fs          - 采样率 (Hz)，取 fs = bw（过采样率 1，每符号 2^sf 点）

    fs = bw;
    N  = 2^sf;                        % 每符号采样点数（同时也是 FFT 点数）

    %% 零填充：把比特数补齐到 sf 的整数倍
    bits = txBits(:);
    pad  = mod(-numel(bits), sf);
    bits = [bits; zeros(pad, 1)];
    nSym = numel(bits) / sf;

    %% 比特到符号的转换（每 sf 个比特构成一个符号，高位在前）
    k = zeros(nSym, 1);
    for i = 1:sf
        k = k + bits(i:sf:end) * 2^(sf-i);
    end

    %% 上啁啾：基带 chirp，瞬时频率从 -bw/2 线性扫到 +bw/2
    n       = (0:N-1).';
    upChirp = exp(1j*2*pi*( n.^2/(2*N) - n/2 ));

    %% 上啁啾与频移因子相乘，得到承载符号值 k 的啁啾
    %  频移因子 exp(j*2*pi*k*n/N) 把上啁啾整体搬移 k*bw/N 赫兹，
    %  等价于在频域上对基带啁啾做 k 个位置的循环移位。
    dataSyms = zeros(N, nSym);
    for m = 1:nSym
        shiftFactor  = exp(1j*2*pi*k(m)*n/N);
        dataSyms(:,m) = upChirp .* shiftFactor;
    end

    %% 前导：preambleLen 个 k = 0 的上啁啾
    preamble = repmat(upChirp, preambleLen, 1);

    %% 拼接成完整帧波形（列向量）
    txWaveform = [preamble; dataSyms(:)];
end

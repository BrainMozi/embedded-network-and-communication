function rxBits = loraDemod(rxWaveform)
%LORADEMOD LoRa 基带解调（被 Simulink 的 MATLAB Function 模块调用）
%
% 依据：《第四讲-实战》3.5.2 —— 固定的 LoRa 物理层参数（SF = 7，负载 = 10 字节）
% 处理流程：去啁啾（与下啁啾相乘）→ FFT 变换 → 峰值检测 → 符号值转比特流
%
% 输入：
%   rxWaveform - Buffer 输出的单帧接收波形（复基带，长度应为 2560）
% 输出：
%   rxBits     - 有效比特（80×1 列向量），与发送端 txBits 逐位对应

    %% 固定的物理层参数（PPT 3.5.2 指定）
    SF            = 7;        % 扩频因子
    PAYLOAD_BYTES = 10;       % 负载字节数
    PREAMBLE_LEN  = 8;        % 前导符号数（与 SetupScript 推导一致）
    N_BITS        = PAYLOAD_BYTES * 8;

    N = 2^SF;                 % 每符号采样点数 / FFT 点数

    %% 输入整理：取整帧，丢弃不足一个符号的尾部残点
    x     = rxWaveform(:);
    nSym  = floor(numel(x)/N);
    if nSym <= PREAMBLE_LEN
        rxBits = zeros(N_BITS, 1);
        return;
    end
    x = x(1:nSym*N);

    %% 基带上啁啾与其共轭（下啁啾）
    n         = (0:N-1).';
    upChirp   = exp(1j*2*pi*( n.^2/(2*N) - n/2 ));
    downChirp = conj(upChirp);

    %% 去啁啾：每个符号乘以相同的下啁啾
    %  接收到的 k 符号 = upChirp .* exp(j*2*pi*k*n/N)
    %  去啁啾后      = exp(j*2*pi*k*n/N)，即一个纯单音
    X = reshape(x, N, nSym);
    Y = X .* downChirp;

    %% FFT 变换
    F = fft(Y, N, 1);

    %% 峰值检测：取幅度最大的频点，其位置即符号值 k
    [~, idx] = max(abs(F), [], 1);
    symVals  = (idx - 1).';            % 0 ... 2^SF-1，nSym×1

    %% 跳过一个完整前导，只保留数据符号
    dataSyms = symVals(PREAMBLE_LEN+1 : end);

    %% 符号值转比特流（每符号 SF 个比特，高位在前，与调制端一致）
    nData   = numel(dataSyms);
    bitCol  = zeros(nData*SF, 1);
    for i = 1:SF
        bitCol(i:SF:end) = bitget(dataSyms, SF-i+1);
    end

    %% 只输出有效比特数
    if numel(bitCol) >= N_BITS
        rxBits = bitCol(1:N_BITS);
    else
        rxBits = [bitCol; zeros(N_BITS-numel(bitCol), 1)];
    end
end

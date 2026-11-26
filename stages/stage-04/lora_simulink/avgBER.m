function avgBER = avgBER(txBits, rxBits)
%AVGBER 平均误码率计算（PPT 3.7）
%
% 函数契约：
%   输入 txBits - 单帧发送比特（真值参考，长度 L）
%        rxBits - 多帧接收比特，支持两种组织方式：
%                 (1) numFrames×L 矩阵（每行一帧，To Workspace 的默认输出形式）
%                 (2) 按帧首尾相接的列/行向量
%   输出 avgBER - 各完整帧误码率的算术平均值
%
% 计算步骤（PPT 3.7.2）：
%   1) 确定接收到的完整帧数
%   2) 逐帧调用 biterr 计算该帧误码率
%   3) 对单帧误码率取算术平均

    tx = txBits(:);
    L  = numel(tx);

    %% 1) 把接收数据组织成「每行一帧」的矩阵，确定完整帧数
    if ismatrix(rxBits) && ~isvector(rxBits)
        if size(rxBits, 2) == L
            frames = rxBits;                       % 行 = 帧
        elseif size(rxBits, 1) == L
            frames = rxBits.';                     % 列 = 帧
        else
            error('rxBits 尺寸 %s 与单帧比特数 %d 不匹配。', mat2str(size(rxBits)), L);
        end
    else
        rx = rxBits(:);
        nF = floor(numel(rx) / L);
        if nF < 1
            avgBER = NaN;
            warning('rxBits 长度不足一帧，无法计算 BER。');
            return;
        end
        frames = reshape(rx(1:nF*L), L, nF).';     % 每 L 个比特构成一帧
    end

    nFrames = size(frames, 1);
    if nFrames < 1
        avgBER = NaN;
        warning('没有完整帧，无法计算 BER。');
        return;
    end

    %% 2) 逐帧 biterr
    berPerFrame = zeros(nFrames, 1);
    for f = 1:nFrames
        [~, berPerFrame(f)] = biterr(tx, frames(f, :).');
    end

    %% 3) 算术平均
    avgBER = mean(berPerFrame);
end

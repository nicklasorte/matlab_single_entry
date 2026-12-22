function [fdr_dB, fdr_freq_mhz] = p2p_channel_fdr_rev1(app, tx_off_mhz, tx_att_db, rx_if_norm, rx_loss_db, rx_bw_mhz, freq_all_mhz, tx_center_mhz, opts)
%P2P_CHANNEL_FDR_REV1 FDR of each receiver over every frequency it receives.
%   [fdr_dB, fdr_freq_mhz] = P2P_CHANNEL_FDR_REV1(app, tx_off_mhz,
%   tx_att_db, rx_if_norm, rx_loss_db, rx_bw_mhz, freq_all_mhz,
%   tx_center_mhz) computes the FDR (dB) at every assigned frequency and
%   returns the lowest for each receiver, with the frequency that set it. A
%   receiver's channels share one antenna, bandwidth, and noise level, so
%   the lowest FDR is its worst case.
%
%   freq_all_mhz  one row per receiver, one column per assigned frequency
%                 (MHz), NaN where there is none. The first finite value of
%                 a row is kept unless another is lower by more than 0.01 dB,
%                 so near ties in the band don't pick a frequency at random.
%   The other inputs, and the options tx_slope_db_dec and rx_slope_db_dec,
%   are those of fdr_receivers_rev1.
%
%   Errors: p2p:ChannelFdr (a receiver with no frequency), and those of
%   fdr_receivers_rev1.
%
%   Built-ins: min with "omitnan". fdr_receivers_rev1 takes only finite
%   separations, so blanks are left out of the call.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    tx_off_mhz (1, :) double
    tx_att_db (1, :) double
    rx_if_norm (1, :) double
    rx_loss_db (1, :) double
    rx_bw_mhz (:, 1) double
    freq_all_mhz (:, :) double
    tx_center_mhz (1, 1) double
    opts.tx_slope_db_dec double {mustBeScalarOrEmpty} = []
    opts.rx_slope_db_dec double {mustBeScalarOrEmpty} = []
end
n = height(freq_all_mhz);
has = isfinite(freq_all_mhz);
if any(~any(has, 2))
    error("p2p:ChannelFdr", "Receiver %d has no receive frequency.", find(~any(has, 2), 1));
end
fdr_all = NaN(size(freq_all_mhz));
for c = find(any(has, 1))        % one call per column (at most 4), so Original Freq1's values are exactly those
    k = has(:, c);               % of a run without the later frequencies (the integration grid depends on the call)
    fdr_all(k, c) = fdr_receivers_rev1(app, tx_off_mhz, tx_att_db, rx_if_norm, rx_loss_db, rx_bw_mhz(k), ...
        abs(tx_center_mhz - freq_all_mhz(k, c)), tx_slope_db_dec=opts.tx_slope_db_dec, rx_slope_db_dec=opts.rx_slope_db_dec);
end

[lowest, col] = min(fdr_all, [], 2, "omitnan");
[~, first] = max(has, [], 2);                      % the first finite column
fdr_first = fdr_all(sub2ind(size(fdr_all), (1:n).', first));
keep = fdr_first - lowest <= 0.01;
col(keep) = first(keep);
k = sub2ind(size(fdr_all), (1:n).', col);
fdr_dB = fdr_all(k);
fdr_freq_mhz = freq_all_mhz(k);
end

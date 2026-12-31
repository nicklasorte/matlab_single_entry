function fdr_db = fdr_receivers_rev1(app, tx_off_mhz, tx_att_db, rx_if_norm, rx_loss_db, rx_bw_mhz, delta_f_mhz, opts)
%FDR_RECEIVERS_REV1 FDR (Rec. ITU-R SM.337) for many receivers against one transmit mask.
%   fdr_db = FDR_RECEIVERS_REV1(app, tx_off_mhz, tx_att_db, rx_if_norm,
%       rx_loss_db, rx_bw_mhz, delta_f_mhz)
%   returns the frequency dependent rejection (dB) of each receiver
%   against one transmitter, with fdr_sm337_vec_rev1 from FDR_itu_337.
%
%   tx_off_mhz, tx_att_db  transmit curve in the FDR_itu_337 convention:
%                          one-sided offsets descending to 0 and attenuation
%                          (dB, positive) ending at 0. From an absolute PSD
%                          mask, use fdr_mask_from_psd_rev1 first.
%   rx_if_norm, rx_loss_db receiver selectivity normalized to bandwidth:
%                          one-sided offsets per MHz of receiver bandwidth,
%                          descending to 0, and attenuation (dB) ending at
%                          0. Receiver k's curve is rx_if_norm * rx_bw_mhz(k).
%   rx_bw_mhz              receiver bandwidth (MHz), one per receiver
%   delta_f_mhz            tuned-frequency separation (MHz), one per
%                          receiver, abs(tx center - rx center)
%
%   One fdr_sm337_vec_rev1 call per distinct bandwidth takes every
%   separation of that bandwidth at once (FDR_itu_337 CLAUDE.md: don't loop
%   over separations), and returns FDR at the exact separation (no
%   nearest-point lookup on a grid).
%
%   Name-value options:
%     tx_slope_db_dec  transmit outer slope (dB/decade); [] (default) uses
%                      fdr_sm337_vec_rev1's default
%     rx_slope_db_dec  receive outer slope (dB/decade); [] as above
%
%   Output: fdr_db, a column, one value per receiver, in input order.
%
%   Errors: single_entry:FDR (sizes differ, or a result is not finite),
%   plus the fdr337: errors of FDR_itu_337.
%
%   Built-ins: unique. Library: fdr_sm337_vec_rev1 (FDR_itu_337).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    tx_off_mhz (1, :) double
    tx_att_db (1, :) double
    rx_if_norm (1, :) double
    rx_loss_db (1, :) double
    rx_bw_mhz (:, 1) double {mustBePositive, mustBeFinite}
    delta_f_mhz (:, 1) double {mustBeFinite}
    opts.tx_slope_db_dec double {mustBeScalarOrEmpty} = []
    opts.rx_slope_db_dec double {mustBeScalarOrEmpty} = []
end

if numel(rx_bw_mhz) ~= numel(delta_f_mhz)
    error("single_entry:FDR", "rx_bw_mhz and delta_f_mhz need one value per receiver (%d and %d).", ...
        numel(rx_bw_mhz), numel(delta_f_mhz));
end
fdr_db = NaN(numel(rx_bw_mhz), 1);
for bw = unique(rx_bw_mhz).'
    k = rx_bw_mhz == bw;
    % The selectivity offsets are multiples of the bandwidth, so rx_if_norm * bw is in MHz
    o = struct("delta_f_mhz", delta_f_mhz(k), "tx_slope_db_dec", opts.tx_slope_db_dec, ...
        "rx_slope_db_dec", opts.rx_slope_db_dec);
    fdr_db(k) = fdr_sm337_vec_rev1(tx_off_mhz, tx_att_db, rx_if_norm * bw, rx_loss_db, o);
end
if any(~isfinite(fdr_db))
    error("single_entry:FDR", "FDR is not finite for receiver %d.", find(~isfinite(fdr_db), 1));
end
end

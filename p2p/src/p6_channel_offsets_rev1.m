function r = p6_channel_offsets_rev1(app, R, edges_mhz, limits, o, opts)
%P6_CHANNEL_OFFSETS_REV1 How much less a base station on one channel puts into each receiver than the run's.
%   r = P6_CHANNEL_OFFSETS_REV1(app, R, edges_mhz, limits, o)
%     R          table, one row per receiver: rx_if_bw_mhz, fdr_dB,
%                bs_eirp_reductions, and freq_all (n by F, NaN where blank)
%     edges_mhz, limits  as in p6_channel_fdr_rev1
%     o          p6_run_options_rev1
%     down_dB, band_mhz  name-value, as in p6_channel_fdr_rev1
%   Fields of r, each n by channels
%     offset_dB  (run's EIRP - channel's EIRP) + FDR(channel) - FDR(run). Used as a
%                mitigation, it turns the run's margins into the channel's
%     fdr_dB     the lowest FDR over the receiver's frequencies
%     overlaps   the channel overlaps the receiver's bandwidth
%   The EIRP per MHz is the run's (Nick, 2026-12-25), so an offset is never under
%   0 and the run's points cover every channel's zone.
%
%   Errors: p2p:Part6Inputs, when the options don't give back the run's EIRP and
%   FDR (within 0.001 dB), a receiver has no frequency, or an offset is under
%   -0.01 dB. Smaller negative values are rounding and become 0.
%
%   Built-ins: min with "omitnan", implicit expansion.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    R table
    edges_mhz (:, 2) double
    limits (:, 3) double
    o (1, 1) struct
    opts.down_dB double = []
    opts.band_mhz (1, 2) double = [7125 7400]
end
freq = R.freq_all;
if o.freq_rule == "first"                                     % the run used the first frequency only
    [~, first] = max(isfinite(freq), [], 2);
    freq = freq(sub2ind(size(freq), (1:height(R)).', first));
end
if any(all(isnan(freq), 2))
    error("p2p:Part6Inputs", "%d receiver(s) have no receive frequency.", nnz(all(isnan(freq), 2)));
end

% The run's own numbers, from the options: a wrong option stops here
eirp = o.tx_eirp_dbm_mhz + 10*log10(o.tx_bw_mhz);
[x, psd] = oobe_eirp_mask_rev1(app, o.tx_bw_mhz, o.tx_center_mhz, o.cond_pwr_dbm, o.oobe_seg);
[off, att] = fdr_mask_from_psd_rev1(x, psd);
again = p2p_channel_fdr_rev1(app, off, att, o.rx_if_norm, o.rx_loss_db, R.rx_if_bw_mhz, freq, o.tx_center_mhz, ...
    tx_slope_db_dec=o.tx_slope_db_dec, rx_slope_db_dec=o.rx_slope_db_dec);
bad = abs(again - R.fdr_dB) > 1e-3 | abs(R.bs_eirp_reductions - eirp) > 1e-3;
if any(bad)
    error("p2p:Part6Inputs", "The run's options don't give its FDR or EIRP for %d of %d receivers (largest FDR difference %.3g dB).", ...
        nnz(bad), height(R), max(abs(again - R.fdr_dB)));
end

each = p6_channel_fdr_rev1(app, edges_mhz, limits, R.rx_if_bw_mhz, freq, o, down_dB=opts.down_dB, band_mhz=opts.band_mhz);
C = size(edges_mhz, 1);
% ASSUMPTION: the lowest FDR over the assigned frequencies is the worst case for the receiver
r.fdr_dB = reshape(min(each, [], 2, "omitnan"), [], C);
width = diff(edges_mhz, 1, 2).';
% EQ: offset (dB) = run EIRP - channel EIRP + channel FDR - run FDR. It lowers the margins of the
% run to those of the channel
offset = eirp - (o.tx_eirp_dbm_mhz + 10*log10(width)) + r.fdr_dB - R.fdr_dB;
if any(offset < -0.01, "all")
    k = find(any(offset < -0.01, 2));
    error("p2p:Part6Inputs", "%d receiver(s) have a channel offset under 0 dB (lowest %.2f; the first hears %s MHz). The limits let more power through there than the run's mask, so its zone would pass the run's points.", ...
        numel(k), min(offset, [], "all"), strjoin(compose("%g", freq(k(1), isfinite(freq(k(1), :)))), " "));
end
% ASSUMPTION: an offset from -0.01 to 0 dB is rounding, and counts as 0 dB
r.offset_dB = max(offset, 0);
half = R.rx_if_bw_mhz/2;
lo = reshape(edges_mhz(:, 1), 1, 1, []);
hi = reshape(edges_mhz(:, 2), 1, 1, []);
r.overlaps = reshape(any(freq + half > lo & freq - half < hi, 2), [], C);
end
